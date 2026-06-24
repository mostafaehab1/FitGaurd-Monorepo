import json
import re

from openai import OpenAI

from backend.app.core.config import settings
from backend.app.models.user import ActivityLevelEnum, PrimaryGoalEnum, User

MODEL = "llama-3.3-70b-versatile"

# ── Map project enums → Groq-friendly strings ────────────────────────────────

_GOAL_MAP = {
    PrimaryGoalEnum.muscle_building: "Muscle Building",
    PrimaryGoalEnum.weight_loss:     "Weight Loss",
    PrimaryGoalEnum.strength:        "Muscle Building",
    PrimaryGoalEnum.endurance:       "Maintain",
    PrimaryGoalEnum.general_health:  "Maintain",
    PrimaryGoalEnum.mobility:        "Maintain",
}

_ACTIVITY_MAP = {
    ActivityLevelEnum.sedentary:   "Sedentary",
    ActivityLevelEnum.light:       "Light",
    ActivityLevelEnum.moderate:    "Moderate",
    ActivityLevelEnum.very_active: "Active",
    ActivityLevelEnum.athlete:     "Very Active",
}

_GENDER_MAP = {
    "male":              "Male",
    "female":            "Female",
    "other":             "Male",
    "prefer_not_to_say": "Male",
}


def _get_client() -> OpenAI:
    return OpenAI(
        api_key=settings.groq_api_key,
        base_url="https://api.groq.com/openai/v1",
    )


# ── Call 1: Generate 7-day plan ───────────────────────────────────────────────

def generate_plan(user: User, overrides: dict) -> dict:
    """
    Build a 7-day Egyptian meal plan for `user`.
    `overrides` carries nutrition-specific fields not on the User model:
        meals_per_day, diet_pref, dislikes, health_conditions, allergies
    """
    meals_per_day = int(overrides.get("meals_per_day", 4))
    diet_pref     = overrides.get("diet_pref", "No restriction")
    dislikes      = overrides.get("dislikes", "None") or "None"
    health_cond   = overrides.get("health_conditions", "None") or "None"
    allergies     = overrides.get("allergies", "None") or "None"

    goal     = _GOAL_MAP.get(user.primary_goal, "Maintain")
    activity = _ACTIVITY_MAP.get(user.activity_level, "Moderate")
    gender   = _GENDER_MAP.get(user.gender.value, "Male")

    meal_type_map = {
        3: "breakfast, lunch, dinner",
        4: "breakfast, lunch, dinner, snack",
        5: "breakfast, morning_snack, lunch, afternoon_snack, dinner",
    }
    meal_types_str = meal_type_map.get(meals_per_day, "breakfast, lunch, dinner, snack")

    splits = {
        3: [0.30, 0.45, 0.25],
        4: [0.25, 0.40, 0.20, 0.15],
        5: [0.20, 0.35, 0.20, 0.13, 0.12],
    }.get(meals_per_day, [0.25, 0.40, 0.20, 0.15])

    system_prompt = (
        "You are a certified Egyptian sports nutritionist and dietitian. "
        "You ONLY return valid compact JSON. No markdown, no explanation, no code fences. "
        "You prioritize high-protein, fitness-optimized Egyptian meals."
    )

    user_prompt = (
        f"Create a 7-day FITNESS meal plan using Egyptian cuisine for this person.\n\n"
        f"PROFILE:\n"
        f"- Age: {user.age}y, Gender: {gender}\n"
        f"- Weight: {user.weight_kg}kg, Height: {user.height_cm}cm\n"
        f"- Goal: {goal}, Activity: {activity}\n"
        f"- Health conditions: {health_cond}\n"
        f"- Allergies: {allergies}\n"
        f"- Dietary preference: {diet_pref}\n"
        f"- Food dislikes: {dislikes}\n\n"
        f"CALORIE CALCULATION:\n"
        f"1. BMR = {'use provided BMR: ' + str(user.bmr) if user.bmr else 'Mifflin-St Jeor formula'}\n"
        f"2. TDEE = BMR × activity (Sedentary 1.2, Light 1.375, Moderate 1.55, Active 1.725, Very Active 1.9)\n"
        f"3. Final = Muscle Building TDEE+300 | Weight Loss TDEE-400 min 1200 | Maintain TDEE\n\n"
        f"STRICT MEAL RULES:\n"
        f"- Egyptian cuisine ONLY\n"
        f"- CRITICAL: The SUM of all meal calories per day MUST equal the daily calorie target (within 5%)\n"
        f"- Each meal's calories must be proportional: "
        f"{dict(zip(meal_types_str.split(', '), [f'{int(s * 100)}%' for s in splits]))}\n"
        f"- Use LARGE, realistic portions to hit calorie targets\n"
        f"- For {goal}: prioritize HIGH PROTEIN meals\n"
        f"- AVOID heavy fried foods, sweets, pastries unless goal is bulking\n"
        f"- No same meal on consecutive days\n"
        f"- Strictly respect health conditions, allergies, dietary preferences, dislikes\n\n"
        f"Return ONLY this exact JSON (fill all 7 days fully):\n"
        f'{{\"daily_target\":{{\"calories\":0,\"protein_g\":0,\"carbs_g\":0,\"fat_g\":0}},'
        f'\"weekly_plan\":{{\"Monday\":[{{\"meal_type\":\"breakfast\",\"name_en\":\"Ful Medames\",\"name_ar\":\"فول مدمس\",'
        f'\"portion\":\"2 cups ful (400g) with 2 boiled eggs and brown bread\",\"calories\":520,\"protein\":28,\"carbs\":62,\"fat\":12,'
        f'\"health_note\":\"High protein plant-based breakfast\",\"suitable_for_goal\":true}}],'
        f'\"Tuesday\":[],\"Wednesday\":[],\"Thursday\":[],\"Friday\":[],\"Saturday\":[],\"Sunday\":[]}}}}\n\n'
        f"Each day MUST have exactly {meals_per_day} meals using types: {meal_types_str}\n"
        f"IMPORTANT: Make portions large enough so day total calories match the daily target exactly."
    )

    try:
        client   = _get_client()
        response = client.chat.completions.create(
            model=MODEL,
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user",   "content": user_prompt},
            ],
            max_tokens=4096,
            temperature=0.6,
        )
        raw = response.choices[0].message.content.strip()
        raw = re.sub(r"```json|```", "", raw).strip()
        data = json.loads(raw)

        # Scale meals up if day total falls below 90% of target
        target_cal = data["daily_target"]["calories"]
        if target_cal > 0:
            for day_meals in data["weekly_plan"].values():
                day_total = sum(m.get("calories", 0) for m in day_meals)
                if 0 < day_total < target_cal * 0.90:
                    scale = target_cal / day_total
                    for m in day_meals:
                        m["calories"] = round(m.get("calories", 0) * scale)
                        m["protein"]  = round(m.get("protein",  0) * scale)
                        m["carbs"]    = round(m.get("carbs",    0) * scale)
                        m["fat"]      = round(m.get("fat",      0) * scale)

        return {"success": True, "data": data}

    except json.JSONDecodeError as e:
        return {"success": False, "error": f"Model returned invalid JSON. Try again. ({e})"}
    except Exception as e:
        return {"success": False, "error": str(e)}


# ── Call 2: Recipe on-demand ──────────────────────────────────────────────────

def get_recipe(meal_name_en: str, meal_name_ar: str, portion: str, goal: str) -> dict:
    user_prompt = (
        f"Egyptian chef. Home-cooking recipe for: {meal_name_en} ({meal_name_ar})\n"
        f"Portion: {portion} | Goal: {goal}\n\n"
        f"Return ONLY valid JSON, no markdown:\n"
        f'{{\"ingredients\":[\"qty item\",...],\"how_to_make\":[\"Step 1: ...\",\"Step 2: ...\"]}}\n\n'
        f"5-8 ingredients with quantities. 3-5 steps each starting with Step N:"
    )
    try:
        client   = _get_client()
        response = client.chat.completions.create(
            model=MODEL,
            messages=[
                {"role": "system", "content": "Egyptian chef. Return only valid JSON, no markdown, no code fences."},
                {"role": "user",   "content": user_prompt},
            ],
            max_tokens=600,
            temperature=0.4,
        )
        raw = response.choices[0].message.content.strip()
        raw = re.sub(r"```json|```", "", raw).strip()
        return {"success": True, "data": json.loads(raw)}
    except Exception as e:
        return {"success": False, "error": str(e)}
