from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.app.db.session import get_db
from backend.app.models.user import User
from backend.app.models.workout import WorkoutPlan
from backend.app.schemas.workout_planner import (
    WorkoutPlanGenerateRequest,
    WorkoutPlanRead,
)
from backend.app.services.workout_planner_service import generate_plan_for_user

router = APIRouter(prefix="/workout-planner", tags=["workout-planner"])


# ── GET /workout-planner/plan/{user_id} ───────────────────────────────────────
# Called on page open.
# Returns saved plan if exists, 404 if user hasn't generated one yet.
# Flutter shows the plan OR empty form — form is always visible.

@router.get(
    "/plan/{user_id}",
    response_model=WorkoutPlanRead,
)
async def get_workout_plan(
    user_id: int,
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(WorkoutPlan)
        .where(WorkoutPlan.user_id == user_id)
        .order_by(WorkoutPlan.created_at.desc())
        .limit(1)
    )
    plan = result.scalar_one_or_none()

    if plan is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No workout plan found. Generate one first.",
        )
    return plan


# ── POST /workout-planner/plan/{user_id} ──────────────────────────────────────
# Called when user submits the form.
# Deletes old plan → generates new one → saves to DB → returns it.
#
# Flutter behavior after receiving the response:
#   - Render each item in plan_data["plan"]["main"]:
#       type == "exercise" → show exercise card with 📷 "Start AI Tracking" button
#                            button navigates to live camera screen passing internal_key
#       type == "cooldown" → show ❄️ cooldown card (no camera button)
#   - internal_key is passed to the live camera screen so it knows which
#     exercise processor to load (e.g. "bodyweight_squat" → squat_processor.py)

@router.post(
    "/plan/{user_id}",
    response_model=WorkoutPlanRead,
    status_code=status.HTTP_201_CREATED,
)
async def generate_workout_plan(
    user_id: int,
    payload: WorkoutPlanGenerateRequest,
    db: AsyncSession = Depends(get_db),
):
    # 1. Fetch user
    user = await db.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User {user_id} not found",
        )

    # 2. Delete existing plan if any (always 1 plan per user)
    result = await db.execute(
        select(WorkoutPlan)
        .where(WorkoutPlan.user_id == user_id)
        .order_by(WorkoutPlan.created_at.desc())
        .limit(1)
    )
    existing = result.scalar_one_or_none()
    if existing:
        await db.delete(existing)
        await db.flush()

    # 3. Generate plan using workout_generator.py logic
    plan_data = generate_plan_for_user(user, payload.model_dump())

    # 4. Save to DB
    plan = WorkoutPlan(
        user_id    = user_id,
        name       = payload.name,
        goal       = payload.goal,
        difficulty = payload.level,
        plan_data  = plan_data,
    )
    db.add(plan)
    await db.commit()
    await db.refresh(plan)
    return plan
