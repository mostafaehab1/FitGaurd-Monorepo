from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class WorkoutPlanCreate(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    goal: str = Field(min_length=2, max_length=100)
    difficulty: str = Field(min_length=2, max_length=50)
    plan_data: dict


class WorkoutPlanRead(WorkoutPlanCreate):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    created_at: datetime


class NutritionPlanCreate(BaseModel):
    calorie_target: int = Field(ge=0)
    macro_targets: dict
    plan_data: dict


class NutritionPlanRead(NutritionPlanCreate):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    created_at: datetime


class FormErrorLog(BaseModel):
    frame_index: int | None = None
    code: str
    message: str
    severity: str | None = None


class ExerciseLogCreate(BaseModel):
    exercise_id: int
    plan_step_index: int | None = None
    target_reps: int = Field(ge=0)
    actual_reps: int = Field(ge=0)
    improper_reps: int = Field(default=0, ge=0)
    duration_seconds: int = Field(ge=0)
    form_errors: list[FormErrorLog] = Field(default_factory=list)
    cv_metrics: dict | None = None


class WorkoutSessionCreate(BaseModel):
    user_id: int
    workout_plan_id: int | None = None
    started_at: datetime | None = None
    ended_at: datetime | None = None
    duration_seconds: int = Field(ge=0)
    total_target_reps: int = Field(ge=0)
    total_actual_reps: int = Field(ge=0)
    improper_reps: int = Field(default=0, ge=0)
    cv_summary: dict | None = None
    notes: str | None = None
    exercise_logs: list[ExerciseLogCreate] = Field(default_factory=list)


class ExerciseLogRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    workout_session_id: int
    exercise_id: int
    plan_step_index: int | None
    target_reps: int
    actual_reps: int
    improper_reps: int
    duration_seconds: int
    form_errors: list[dict]
    cv_metrics: dict | None
    created_at: datetime


class WorkoutSessionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    workout_plan_id: int | None
    started_at: datetime | None
    ended_at: datetime | None
    duration_seconds: int
    total_target_reps: int
    total_actual_reps: int
    improper_reps: int
    cv_summary: dict | None
    notes: str | None
    created_at: datetime
    exercise_logs: list[ExerciseLogRead] = Field(default_factory=list)
