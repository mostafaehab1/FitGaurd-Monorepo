from __future__ import annotations

from dataclasses import dataclass

from backend.app.models.user import PrimaryGoalEnum, User


@dataclass(frozen=True)
class GeneratedWorkoutPlan:
    name: str
    goal: str
    difficulty: str
    plan_data: dict


@dataclass(frozen=True)
class GeneratedNutritionPlan:
    calorie_target: int
    macro_targets: dict
    plan_data: dict


def generate_workout_plan_for_user(user: User) -> GeneratedWorkoutPlan:
    has_inbody = any(
        value is not None
        for value in (
            user.bmr,
            user.percent_body_fat,
            user.skeletal_muscle_mass,
            user.visceral_fat_level,
        )
    )

    if has_inbody and user.primary_goal == PrimaryGoalEnum.muscle_building:
        difficulty = "advanced"
        focus = ["compound_strength", "hypertrophy", "accessory_volume"]
    elif has_inbody:
        difficulty = "intermediate"
        focus = ["goal_specific", "form_quality", "progressive_overload"]
    else:
        difficulty = "foundational"
        focus = ["movement_quality", "basic_strength", "consistency"]

    plan_data = {
        "user_id": user.id,
        "has_inbody": has_inbody,
        "focus": focus,
        "note": (
            "Advanced logic used because INBODY metrics exist."
            if has_inbody
            else "Baseline plan used until INBODY metrics are available."
        ),
    }

    return GeneratedWorkoutPlan(
        name=f"{user.primary_goal.value.replace('_', ' ').title()} Plan",
        goal=user.primary_goal.value,
        difficulty=difficulty,
        plan_data=plan_data,
    )


def generate_nutrition_plan_for_user(user: User) -> GeneratedNutritionPlan:
    if user.bmr is not None:
        calorie_target = int(user.bmr)
    else:
        base = 10 * user.weight_kg + 6.25 * user.height_cm - 5 * user.age
        calorie_target = int(base + (5 if user.gender.value == "male" else -161))

    if user.primary_goal == PrimaryGoalEnum.weight_loss:
        calorie_target -= 400
    elif user.primary_goal == PrimaryGoalEnum.muscle_building:
        calorie_target += 250

    macro_targets = {
        "protein_g": round(user.weight_kg * 1.8, 1),
        "carbs_g": round(user.weight_kg * 2.5, 1),
        "fat_g": round(user.weight_kg * 0.8, 1),
    }

    plan_data = {
        "user_id": user.id,
        "primary_goal": user.primary_goal.value,
        "source": "inbody" if user.bmr is not None else "estimated",
    }

    return GeneratedNutritionPlan(
        calorie_target=calorie_target,
        macro_targets=macro_targets,
        plan_data=plan_data,
    )
