from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from backend.app.db.session import get_db
from backend.app.models.user import User
from backend.app.models.workout import NutritionPlan, WorkoutPlan
from backend.app.schemas.user import UserCreate, UserRead
from backend.app.schemas.workout import NutritionPlanRead, WorkoutPlanRead
from backend.app.services.plans import generate_nutrition_plan_for_user, generate_workout_plan_for_user

router = APIRouter(prefix="/users", tags=["users"])


@router.post("/", response_model=UserRead, status_code=status.HTTP_201_CREATED)
async def create_user(payload: UserCreate, db: AsyncSession = Depends(get_db)):
    existing = await db.scalar(select(User).where(User.email == payload.email))
    if existing:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already exists")

    user = User(**payload.model_dump())
    db.add(user)
    await db.commit()
    await db.refresh(user)
    return user


@router.post(
    "/{user_id}/workout-plans",
    response_model=WorkoutPlanRead,
    status_code=status.HTTP_201_CREATED,
)
async def create_workout_plan_for_user(user_id: int, db: AsyncSession = Depends(get_db)):
    user = await db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    generated = generate_workout_plan_for_user(user)
    workout_plan = WorkoutPlan(
        user_id=user.id,
        name=generated.name,
        goal=generated.goal,
        difficulty=generated.difficulty,
        plan_data=generated.plan_data,
    )
    db.add(workout_plan)
    await db.commit()
    await db.refresh(workout_plan)
    return workout_plan


@router.post(
    "/{user_id}/nutrition-plans",
    response_model=NutritionPlanRead,
    status_code=status.HTTP_201_CREATED,
)
async def create_nutrition_plan_for_user(user_id: int, db: AsyncSession = Depends(get_db)):
    user = await db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    generated = generate_nutrition_plan_for_user(user)
    nutrition_plan = NutritionPlan(
        user_id=user.id,
        calorie_target=generated.calorie_target,
        macro_targets=generated.macro_targets,
        plan_data=generated.plan_data,
    )
    db.add(nutrition_plan)
    await db.commit()
    await db.refresh(nutrition_plan)
    return nutrition_plan
