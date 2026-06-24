import enum

from sqlalchemy import DateTime, Enum, Float, Integer, String, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.app.db.base import Base


class GenderEnum(str, enum.Enum):
    male = "male"
    female = "female"
    other = "other"
    prefer_not_to_say = "prefer_not_to_say"


class ActivityLevelEnum(str, enum.Enum):
    sedentary = "sedentary"
    light = "light"
    moderate = "moderate"
    very_active = "very_active"
    athlete = "athlete"


class PrimaryGoalEnum(str, enum.Enum):
    muscle_building = "muscle_building"
    weight_loss = "weight_loss"
    strength = "strength"
    endurance = "endurance"
    general_health = "general_health"
    mobility = "mobility"


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    full_name: Mapped[str] = mapped_column(String(150), nullable=False)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    gender: Mapped[GenderEnum] = mapped_column(Enum(GenderEnum), nullable=False)
    age: Mapped[int] = mapped_column(Integer, nullable=False)
    weight_kg: Mapped[float] = mapped_column(Float, nullable=False)
    height_cm: Mapped[float] = mapped_column(Float, nullable=False)
    activity_level: Mapped[ActivityLevelEnum] = mapped_column(Enum(ActivityLevelEnum), nullable=False)
    primary_goal: Mapped[PrimaryGoalEnum] = mapped_column(Enum(PrimaryGoalEnum), nullable=False)

    bmr: Mapped[float | None] = mapped_column(Float, nullable=True)
    percent_body_fat: Mapped[float | None] = mapped_column(Float, nullable=True)
    skeletal_muscle_mass: Mapped[float | None] = mapped_column(Float, nullable=True)
    visceral_fat_level: Mapped[float | None] = mapped_column(Float, nullable=True)

    created_at: Mapped[object] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[object] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
    )

    workout_plans = relationship("WorkoutPlan", back_populates="user", cascade="all, delete-orphan")
    nutrition_plans = relationship("NutritionPlan", back_populates="user", cascade="all, delete-orphan")
    workout_sessions = relationship("WorkoutSession", back_populates="user", cascade="all, delete-orphan")
