from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field


# ── Meal & Plan structures (mirrors Groq AI output) ──────────────────────────

class MacroTarget(BaseModel):
    calories: int
    protein_g: int
    carbs_g: int
    fat_g: int


class MealItem(BaseModel):
    meal_type: str
    name_en: str
    name_ar: str
    portion: str
    calories: int
    protein: int
    carbs: int
    fat: int
    health_note: Optional[str] = ""
    suitable_for_goal: bool = True


class WeeklyPlanData(BaseModel):
    daily_target: MacroTarget
    weekly_plan: dict[str, list[MealItem]]


# ── DB-backed schemas (matches NutritionPlan model in models/workout.py) ─────

class NutritionPlanCreate(BaseModel):
    calorie_target: int = Field(ge=0)
    macro_targets: dict
    plan_data: dict


class NutritionPlanRead(NutritionPlanCreate):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    created_at: datetime


# ── Request schemas ───────────────────────────────────────────────────────────

class NutritionPlanGenerateRequest(BaseModel):
    """
    Nutrition-specific fields not stored on the User model.
    The rest of the profile (age, weight, height, goal, activity)
    is read directly from the User row in the DB.
    """
    meals_per_day: int = Field(default=4, ge=3, le=5)
    diet_pref: str = Field(default="No restriction")
    dislikes: Optional[str] = "None"
    health_conditions: Optional[str] = "None"
    allergies: Optional[str] = "None"


class RecipeRequest(BaseModel):
    meal_name_en: str
    meal_name_ar: str
    portion: str
    goal: str


# ── Response schemas ──────────────────────────────────────────────────────────

class RecipeData(BaseModel):
    ingredients: list[str]
    how_to_make: list[str]


class RecipeResponse(BaseModel):
    success: bool
    data: Optional[RecipeData] = None
    error: Optional[str] = None
