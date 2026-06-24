from typing import Annotated

from pydantic import BaseModel, ConfigDict, EmailStr, Field

from backend.app.models.user import ActivityLevelEnum, GenderEnum, PrimaryGoalEnum


class UserBase(BaseModel):
    full_name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    gender: GenderEnum
    age: int = Field(ge=13, le=120)
    weight_kg: float = Field(gt=0)
    height_cm: float = Field(gt=0)
    activity_level: ActivityLevelEnum
    primary_goal: PrimaryGoalEnum
    bmr: float | None = Field(default=None, ge=0)
    percent_body_fat: float | None = Field(default=None, ge=0, le=100)
    skeletal_muscle_mass: float | None = Field(default=None, ge=0)
    visceral_fat_level: float | None = Field(default=None, ge=0)


class UserCreate(UserBase):
    pass


class UserUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=2, max_length=150)
    email: EmailStr | None = None
    gender: GenderEnum | None = None
    age: int | None = Field(default=None, ge=13, le=120)
    weight_kg: float | None = Field(default=None, gt=0)
    height_cm: float | None = Field(default=None, gt=0)
    activity_level: ActivityLevelEnum | None = None
    primary_goal: PrimaryGoalEnum | None = None
    bmr: float | None = Field(default=None, ge=0)
    percent_body_fat: float | None = Field(default=None, ge=0, le=100)
    skeletal_muscle_mass: float | None = Field(default=None, ge=0)
    visceral_fat_level: float | None = Field(default=None, ge=0)


class UserRead(UserBase):
    model_config = ConfigDict(from_attributes=True)

    id: int
