// Plan ownership + AI plan generation (docs ADR-006, 04 §4.3.4).
import { PlanAssignment } from "../models/PlanAssignment.js";
import { Exercise } from "../models/Exercise.js";
import { User } from "../models/User.js";
import { AppError } from "../middlewares/errorHandler.js";
import { fetchWorkoutPlan, fetchNutritionPlan } from "./aiClient.js";
import { buildWorkout, computeNutrition } from "./planGenerator.js";

/**
 * The single source of truth for the active plan (ADR-006): deactivates every other
 * plan for the user, activates `planId`, and points `User.activePlanId` at it.
 */
export async function setActivePlan(userId, planId) {
  await PlanAssignment.updateMany(
    { userId, active: true, _id: { $ne: planId } },
    { $set: { active: false } }
  );
  await PlanAssignment.findByIdAndUpdate(planId, { $set: { active: true } });
  await User.findByIdAndUpdate(userId, { $set: { activePlanId: planId } });
}

function isValidWorkout(w) {
  return w && Array.isArray(w.weeklySchedule);
}

const NUM = (v) => (Number.isFinite(Number(v)) ? Number(v) : 0);

/**
 * The AI service returns nutrition as { daily_target, weekly_plan }, where
 * weekly_plan maps a weekday -> [meals] with exact-grams recipes and per-meal
 * macros. Map that into the stored nutrition shape (rich meals tagged by day so
 * the app can show "today"). Also accepts the legacy { dailyCalories,
 * mealStructure } shape. Returns the normalized object, or null when neither
 * shape is usable (caller then falls back to the deterministic generator).
 */
function normalizeAiNutrition(n, profile) {
  if (!n || typeof n !== "object") return null;

  // New shape: daily_target + weekly_plan
  if (n.daily_target && n.weekly_plan && typeof n.weekly_plan === "object") {
    const dt = n.daily_target;
    const meals = [];
    for (const [day, list] of Object.entries(n.weekly_plan)) {
      if (!Array.isArray(list)) continue;
      for (const m of list) {
        if (!m || typeof m !== "object") continue;
        meals.push({
          meal: String(m.name_en ?? m.name ?? "").trim(),
          nameAr: String(m.name_ar ?? "").trim(),
          mealType: String(m.meal_type ?? "").trim(),
          day,
          recipeDetails: String(m.recipe_details ?? "").trim(),
          portion: String(m.portion ?? "").trim(),
          guidance: "",
          approxCalories: NUM(m.calories),
          protein: NUM(m.protein),
          carbs: NUM(m.carbs),
          fat: NUM(m.fat),
          healthNote: String(m.health_note ?? "").trim(),
        });
      }
    }
    const calories = NUM(dt.calories);
    if (meals.length === 0 || calories <= 0) return null;
    return {
      dailyCalories: calories,
      protein_g: NUM(dt.protein_g),
      carbs_g: NUM(dt.carbs_g),
      fat_g: NUM(dt.fat_g),
      hydrationLiters: profile?.weightKg
        ? Number((profile.weightKg * 0.033).toFixed(1))
        : 0,
      mealStructure: meals,
      notes: String(n.notes ?? "").trim(),
    };
  }

  // Legacy shape already matching the stored structure.
  if (typeof n.dailyCalories === "number" && n.dailyCalories > 0) {
    return n;
  }
  return null;
}

// Loads active exercises keyed by trackedKey — used to resolve plan items.
export async function getExerciseTrackedKeyMap() {
  const exercises = await Exercise.find({ isActive: true }).lean();
  return new Map(exercises.filter((e) => e.trackedKey).map((e) => [e.trackedKey, e]));
}

// AI/coach plans reference exercises by trackedKey; resolve to exerciseId + snapshot name.
export function resolveWorkout(workout, byTrackedKey) {
  return {
    notes: workout.notes ?? "",
    weeklySchedule: (workout.weeklySchedule || []).map((day) => ({
      dayOfWeek: day.dayOfWeek,
      focus: day.focus,
      rest: Boolean(day.rest),
      items: (day.items || []).map((it) => {
        const ex = it.trackedKey ? byTrackedKey.get(it.trackedKey) : null;
        return {
          exerciseId: ex?._id ?? null,
          exerciseName: ex?.name ?? it.exerciseName ?? it.trackedKey ?? "",
          trackedKey: it.trackedKey ?? ex?.trackedKey ?? null,
          sets: it.sets,
          reps: it.reps,
          restSeconds: it.restSeconds,
          intensity: it.intensity,
          notes: it.notes ?? "",
        };
      }),
    })),
  };
}

/**
 * Generates an AI plan (LLM service if configured + valid, else deterministic
 * fallback), persists it, and makes it the user's active plan.
 */
export async function generateAndActivateAiPlan(userId) {
  const user = await User.findById(userId);
  if (!user) {
    throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
  }
  const p = user.profile ?? {};
  if (!p.age || !p.heightCm || !p.weightKg || !p.gender || !p.goal) {
    throw new AppError("Complete your profile before generating a plan", {
      code: "VALIDATION_ERROR",
    });
  }

  const exercises = await Exercise.find({ isActive: true }).lean();
  const byTrackedKey = new Map(
    exercises.filter((e) => e.trackedKey).map((e) => [e.trackedKey, e])
  );
  // The AI service requires a non-null trackedKey, so only send tracked exercises.
  // Guided exercises (no trackedKey) are excluded from AI-generated workouts.
  const catalog = exercises
    .filter((e) => e.trackedKey)
    .map((e) => ({
      trackedKey: e.trackedKey,
      name: e.name,
      type: e.type,
      muscleGroups: e.muscleGroups,
    }));

  // The hosted AI service doesn't have a bloodWork field in its schema — it
  // silently drops unknown keys. So we translate the lab results into plain
  // language and inject them into healthConditions, which the LLM reads as
  // free-text context and naturally adjusts meal selection.
  const bw = user.bloodWork ?? {};
  const bwRaw = bw.toJSON ? bw.toJSON() : bw;
  const findings = [];
  const g = p.gender;
  if (bwRaw.hemoglobin != null && ((g === "Male" && bwRaw.hemoglobin < 13.5) || (g === "Female" && bwRaw.hemoglobin < 12)))
    findings.push(`Low hemoglobin (${bwRaw.hemoglobin} g/dL) — needs iron-rich foods and vitamin C for absorption`);
  if (bwRaw.ferritin != null && bwRaw.ferritin < 20)
    findings.push(`Low ferritin (${bwRaw.ferritin} ng/mL) — depleted iron stores, prioritize red meat, organ meats, legumes`);
  if (bwRaw.vitaminD != null && bwRaw.vitaminD < 30)
    findings.push(`Low vitamin D (${bwRaw.vitaminD} ng/mL) — include fatty fish, egg yolks, fortified dairy`);
  if (bwRaw.vitaminB12 != null && bwRaw.vitaminB12 < 200)
    findings.push(`Low B12 (${bwRaw.vitaminB12} pg/mL) — increase meat, fish, dairy`);
  if (bwRaw.fastingGlucose != null && bwRaw.fastingGlucose > 100)
    findings.push(`Elevated fasting glucose (${bwRaw.fastingGlucose} mg/dL) — use low-GI carbs, reduce simple sugars`);
  if (bwRaw.totalCholesterol != null && bwRaw.totalCholesterol > 200)
    findings.push(`Borderline cholesterol (${bwRaw.totalCholesterol} mg/dL)`);
  if (bwRaw.ldl != null && bwRaw.ldl > 130)
    findings.push(`High LDL (${bwRaw.ldl} mg/dL) — reduce saturated fat, increase omega-3 sources`);
  if (bwRaw.hdl != null && ((g === "Male" && bwRaw.hdl < 40) || (g === "Female" && bwRaw.hdl < 50)))
    findings.push(`Low HDL (${bwRaw.hdl} mg/dL) — add nuts, olive oil, avocado, fatty fish`);
  if (bwRaw.calcium != null && bwRaw.calcium < 8.5)
    findings.push(`Low calcium (${bwRaw.calcium} mg/dL) — increase dairy, leafy greens, fortified foods`);
  if (bwRaw.magnesium != null && bwRaw.magnesium < 1.7)
    findings.push(`Low magnesium (${bwRaw.magnesium} mg/dL) — add nuts, seeds, dark chocolate, whole grains`);

  // The hosted AI reads `allergies` and `foodDislikes` as free-text that the
  // LLM sees in its prompt. We append blood-work findings there so the LLM
  // naturally adjusts meal selection without needing a schema change.
  const baseAllergies = String(p.allergies ?? "").trim();
  const bloodContext = findings.length > 0
    ? `IMPORTANT blood work findings — adjust meals accordingly: ${findings.join("; ")}.`
    : "";
  const allergiesWithBlood = [baseAllergies, bloodContext].filter(Boolean).join(". ") || "None";

  const profilePayload = {
    age: p.age,
    gender: p.gender,
    heightCm: p.heightCm,
    weightKg: p.weightKg,
    goal: p.goal,
    experienceLevel: p.experienceLevel,
    activityLevel: p.activityLevel,
    mealsPerDay: p.mealsPerDay,
    dietaryPreference: p.dietaryPreference,
    allergies: allergiesWithBlood,
    foodDislikes: p.foodDislikes,
    limitations: p.limitations ?? [],
    daysPerWeek: p.daysPerWeek,
  };

  let workout = null;
  let nutrition = null;
  let modelName = "deterministic-fallback";

  try {
    const [w, n] = await Promise.all([
      fetchWorkoutPlan(profilePayload, catalog),
      fetchNutritionPlan(profilePayload),
    ]);
    if (isValidWorkout(w)) workout = resolveWorkout(w, byTrackedKey);
    const mappedNutrition = normalizeAiNutrition(n, p);
    if (mappedNutrition) nutrition = mappedNutrition;
  } catch {
    // fall through to the deterministic fallback for whatever is missing
  }

  if (workout && nutrition) modelName = "ai-service";
  else if (workout || nutrition) modelName = "ai-partial";

  // Fall back independently so a valid AI nutrition isn't discarded just
  // because the workout failed to generate (or vice versa).
  if (!workout) workout = buildWorkout(p, exercises, p.limitations ?? []);
  if (!nutrition) nutrition = computeNutrition(p);

  const plan = await PlanAssignment.create({
    userId,
    source: "ai",
    assignedBy: userId,
    active: false,
    workout,
    nutrition,
    generatedBy: { model: modelName, promptVersion: "v1", generatedAt: new Date() },
    notes: "",
  });

  await setActivePlan(userId, plan._id);
  return plan;
}
