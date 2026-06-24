from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field


# ── Request ───────────────────────────────────────────────────────────────────

class WorkoutPlanGenerateRequest(BaseModel):
    """
    Input form fields from the workout planner page.
    Matches the sidebar inputs in 3_Workout_Planner.py
    """
    name:      str = Field(min_length=1, max_length=150)
    goal:      str = Field(..., pattern="^(Muscle Building|Weight Loss|Strength & Power|Flexibility)$")
    level:     str = Field(..., pattern="^(Beginner|Intermediate|Pro)$")
    duration:  int = Field(default=45, ge=15, le=90)
    equipment: str = Field(..., pattern="^(Home|Gym)$")


# ── Plan structure (mirrors workout_generator.py output) ─────────────────────

class WarmupItem(BaseModel):
    name:     str
    duration: str


class ExerciseItem(BaseModel):
    type:         str                    # "exercise" → show exercise card
                                         # "cooldown"  → show ❄️ cooldown card
    exercise:     str
    internal_key: Optional[str] = None  # Flutter uses this to launch live camera
                                         # None for cooldown breaks
    sets:         int
    reps:         str
    rest:         str
    note:         Optional[str] = None


class PlanMeta(BaseModel):
    generated_for: str
    date:          str
    goal:          str
    difficulty:    str
    environment:   str
    duration_mins: int


class PlanBody(BaseModel):
    warmup:   list[WarmupItem]
    main:     list[ExerciseItem]  # mix of exercise + cooldown entries
    cooldown: list[ExerciseItem]  # final cooldown


# ── DB-backed schemas (matches WorkoutPlan model in models/workout.py) ────────

class WorkoutPlanCreate(BaseModel):
    name:       str = Field(min_length=2, max_length=150)
    goal:       str = Field(min_length=2, max_length=100)
    difficulty: str = Field(min_length=2, max_length=50)
    plan_data:  dict


class WorkoutPlanRead(WorkoutPlanCreate):
    model_config = ConfigDict(from_attributes=True)

    id:         int
    user_id:    int
    created_at: datetime
