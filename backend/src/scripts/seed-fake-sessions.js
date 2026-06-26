// Seed ~6 months of realistic tracked workout sessions for a test account.
// Run: node src/scripts/seed-fake-sessions.js <email> <password>
//
// Creates ~100 sessions (4/week × 26 weeks) with:
//   - Realistic exercise rotation (push/pull/legs splits)
//   - Progressive skill improvement (mistake rate drops over time)
//   - Persistent weak spots (lower back stays elevated, knees moderate)
//   - Enough data to fully populate the injury risk body map + trends

const BASE = "https://fitguard-api.fly.dev/api";

const WORKOUTS = [
  {
    focus: "Push",
    exercises: [
      { trackedKey: "pushup", mistakes: ["hip_sag"] },
      { trackedKey: "chest_press_machine", mistakes: ["incomplete_press"] },
    ],
  },
  {
    focus: "Pull",
    exercises: [
      { trackedKey: "bicep_curl", mistakes: ["elbow_drift"] },
      { trackedKey: "hammer_curl", mistakes: ["elbow_drift"] },
      { trackedKey: "lat_pulldown", mistakes: ["excessive_lean"] },
      { trackedKey: "seated_row", mistakes: ["excessive_lean"] },
    ],
  },
  {
    focus: "Legs",
    exercises: [
      { trackedKey: "bodyweight_squat", mistakes: ["knee_valgus", "back_lean", "insufficient_depth"] },
      { trackedKey: "lunge", mistakes: ["front_knee_lean", "insufficient_depth"] },
      { trackedKey: "deadlift", mistakes: ["back_rounding"] },
    ],
  },
  {
    focus: "Core & Hinge",
    exercises: [
      { trackedKey: "plank", mistakes: ["body_line_deviation"] },
      { trackedKey: "kettlebell_swing", mistakes: ["back_rounding"] },
      { trackedKey: "wall_sit", mistakes: ["body_line_deviation"] },
    ],
  },
];

// Mistake rates per body region — some stay stubbornly high (lower back).
// Rate = probability of a mistake per rep at week 0. Decays over weeks.
const REGION_DIFFICULTY = {
  hip_sag: { base: 0.35, decay: 0.012 },
  incomplete_press: { base: 0.15, decay: 0.008 },
  elbow_drift: { base: 0.30, decay: 0.015 },
  excessive_lean: { base: 0.40, decay: 0.010 },
  knee_valgus: { base: 0.25, decay: 0.012 },
  back_lean: { base: 0.30, decay: 0.008 },
  insufficient_depth: { base: 0.20, decay: 0.010 },
  front_knee_lean: { base: 0.22, decay: 0.009 },
  back_rounding: { base: 0.45, decay: 0.006 }, // stubborn — stays high
  body_line_deviation: { base: 0.35, decay: 0.007 },
};

function rand(min, max) {
  return Math.floor(Math.random() * (max - min + 1)) + min;
}

function mistakeCount(key, weekIndex, reps) {
  const { base, decay } = REGION_DIFFICULTY[key] || { base: 0.2, decay: 0.01 };
  const rate = Math.max(0.03, base - decay * weekIndex);
  // Add some session-level variance
  const jitter = 0.7 + Math.random() * 0.6;
  const expected = reps * rate * jitter;
  return Math.round(expected);
}

async function api(method, path, token, body) {
  const opts = { method, headers: { "Content-Type": "application/json" } };
  if (token) opts.headers["Authorization"] = `Bearer ${token}`;
  if (body) opts.body = JSON.stringify(body);
  const res = await fetch(`${BASE}${path}`, opts);
  const data = await res.json();
  if (!res.ok) throw new Error(`${res.status}: ${JSON.stringify(data)}`);
  return data;
}

async function main() {
  const email = process.argv[2];
  const password = process.argv[3];
  if (!email || !password) {
    console.error("Usage: node seed-fake-sessions.js <email> <password>");
    process.exit(1);
  }

  console.log(`Logging in as ${email}...`);
  const { accessToken: token } = await api("POST", "/auth/login", null, { email, password });
  console.log("Logged in.");

  const WEEKS = 26;
  const SESSIONS_PER_WEEK = 4;
  const now = new Date();
  const startDate = new Date(now.getTime() - WEEKS * 7 * 86400000);

  let created = 0;
  let errors = 0;

  for (let week = 0; week < WEEKS; week++) {
    // Pick which workout days this week (random 4 out of 7)
    const days = [0, 1, 2, 3, 4, 5, 6].sort(() => Math.random() - 0.5).slice(0, SESSIONS_PER_WEEK).sort((a, b) => a - b);

    for (let d = 0; d < days.length; d++) {
      const workout = WORKOUTS[d % WORKOUTS.length];
      const dayOffset = week * 7 + days[d];
      const sessionDate = new Date(startDate.getTime() + dayOffset * 86400000);

      // Morning-ish start time with some variance
      const hour = 7 + rand(0, 4);
      const minute = rand(0, 59);
      sessionDate.setHours(hour, minute, 0, 0);

      // Pick 2-3 exercises from the workout
      const count = Math.min(workout.exercises.length, rand(2, 3));
      const shuffled = [...workout.exercises].sort(() => Math.random() - 0.5);
      const chosen = shuffled.slice(0, count);

      const efforts = [];
      for (const ex of chosen) {
        const sets = rand(3, 4);
        const repsPerSet = rand(8, 12);
        const totalReps = sets * repsPerSet;

        // Generate mistakes — rate improves over weeks
        const mistakes = [];
        let wrongReps = 0;
        for (const mKey of ex.mistakes) {
          const mCount = mistakeCount(mKey, week, totalReps);
          if (mCount > 0) {
            mistakes.push({ categoryKey: mKey, count: mCount });
            wrongReps += mCount;
          }
        }
        wrongReps = Math.min(wrongReps, totalReps);
        const correctReps = totalReps - wrongReps;

        efforts.push({
          trackedKey: ex.trackedKey,
          setsCompleted: sets,
          correctReps,
          wrongReps,
          mistakes,
        });
      }

      const durationMin = rand(25, 55);
      const endDate = new Date(sessionDate.getTime() + durationMin * 60000);

      try {
        await api("POST", "/workouts/sessions", token, {
          dayFocus: workout.focus,
          source: "device_cv",
          startedAt: sessionDate.toISOString(),
          endedAt: endDate.toISOString(),
          efforts,
        });
        created++;
        if (created % 10 === 0) {
          console.log(`  ${created} sessions created (week ${week + 1}/${WEEKS})...`);
        }
      } catch (err) {
        errors++;
        console.error(`  FAILED week ${week + 1} day ${days[d]}: ${err.message}`);
      }
    }
  }

  console.log(`\nDone: ${created} sessions created, ${errors} errors.`);
  console.log("Risk profile has been recomputed by the backend on each session.");
  console.log("Open the app → Progress to see the body map + trends.");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
