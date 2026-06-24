from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from backend.app.db.session import get_db
from backend.app.models.exercise import Exercise
from backend.app.models.user import User
from backend.app.models.workout import ExerciseLog, WorkoutSession
from backend.app.schemas.workout import WorkoutSessionCreate, WorkoutSessionRead

router = APIRouter(prefix="/workouts", tags=["workouts"])


@router.post("/sessions", response_model=WorkoutSessionRead, status_code=status.HTTP_201_CREATED)
async def create_workout_session(
    payload: WorkoutSessionCreate,
    db: AsyncSession = Depends(get_db),
):
    user = await db.get(User, payload.user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    session = WorkoutSession(
        user_id=payload.user_id,
        workout_plan_id=payload.workout_plan_id,
        started_at=payload.started_at,
        ended_at=payload.ended_at,
        duration_seconds=payload.duration_seconds,
        total_target_reps=payload.total_target_reps,
        total_actual_reps=payload.total_actual_reps,
        improper_reps=payload.improper_reps,
        cv_summary=payload.cv_summary,
        notes=payload.notes,
    )
    db.add(session)
    await db.flush()

    for log_item in payload.exercise_logs:
        exercise = await db.get(Exercise, log_item.exercise_id)
        if exercise is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Exercise not found: {log_item.exercise_id}",
            )

        db.add(
            ExerciseLog(
                workout_session_id=session.id,
                exercise_id=log_item.exercise_id,
                plan_step_index=log_item.plan_step_index,
                target_reps=log_item.target_reps,
                actual_reps=log_item.actual_reps,
                improper_reps=log_item.improper_reps,
                duration_seconds=log_item.duration_seconds,
                form_errors=[error.model_dump() for error in log_item.form_errors],
                cv_metrics=log_item.cv_metrics,
            )
        )

    await db.commit()
    result = await db.execute(
        select(WorkoutSession)
        .options(selectinload(WorkoutSession.exercise_logs))
        .where(WorkoutSession.id == session.id)
    )
    refreshed_session = result.scalar_one()
    return refreshed_session
