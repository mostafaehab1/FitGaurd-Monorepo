from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.app.db.session import get_db
from backend.app.models.user import User
from backend.app.models.workout import NutritionPlan
from backend.app.schemas.nutrition import (
    NutritionPlanGenerateRequest,
    NutritionPlanRead,
    RecipeRequest,
    RecipeResponse,
    RecipeData,
)
from backend.app.services.nutrition_service import generate_plan, get_recipe

router = APIRouter(prefix="/nutrition", tags=["nutrition"])


# ── GET /nutrition/plan/{user_id} ─────────────────────────────────────────────
# Called on page open to check if user already has a saved plan.
# Flutter shows the plan if found, or nothing if 404.
# The input form is always visible regardless.

@router.get(
    "/plan/{user_id}",
    response_model=NutritionPlanRead,
)
async def get_nutrition_plan(
    user_id: int,
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(NutritionPlan)
        .where(NutritionPlan.user_id == user_id)
        .limit(1)
    )
    plan = result.scalar_one_or_none()

    if plan is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No nutrition plan found. Generate one first.",
        )
    return plan


# ── POST /nutrition/plan/{user_id} ────────────────────────────────────────────
# Called when user submits the input form.
# Always deletes the old plan first, then generates and saves a new one.
# This is the only way to update the plan.

@router.post(
    "/plan/{user_id}",
    response_model=NutritionPlanRead,
    status_code=status.HTTP_201_CREATED,
)
async def generate_nutrition_plan(
    user_id: int,
    payload: NutritionPlanGenerateRequest,
    db: AsyncSession = Depends(get_db),
):
    # 1. Fetch user
    user = await db.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User {user_id} not found",
        )

    # 2. Delete existing plan if any
    result = await db.execute(
        select(NutritionPlan)
        .where(NutritionPlan.user_id == user_id)
        .limit(1)
    )
    existing = result.scalar_one_or_none()
    if existing:
        await db.delete(existing)
        await db.flush()

    # 3. Call Groq AI with user profile + form inputs
    ai_result = generate_plan(user, payload.model_dump())
    if not ai_result["success"]:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=ai_result["error"],
        )

    ai_data = ai_result["data"]
    daily   = ai_data["daily_target"]

    # 4. Save new plan to DB
    plan = NutritionPlan(
        user_id=user_id,
        calorie_target=daily["calories"],
        macro_targets={
            "protein_g": daily["protein_g"],
            "carbs_g":   daily["carbs_g"],
            "fat_g":     daily["fat_g"],
        },
        plan_data=ai_data,
    )
    db.add(plan)
    await db.commit()
    await db.refresh(plan)
    return plan


# ── POST /nutrition/recipe ────────────────────────────────────────────────────
# Called when user taps "Get Recipe" on any meal card.
# Stateless — no DB interaction needed.

@router.post(
    "/recipe",
    response_model=RecipeResponse,
)
async def get_meal_recipe(payload: RecipeRequest):
    result = get_recipe(
        meal_name_en=payload.meal_name_en,
        meal_name_ar=payload.meal_name_ar,
        portion=payload.portion,
        goal=payload.goal,
    )

    if not result["success"]:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=result["error"],
        )

    return RecipeResponse(success=True, data=RecipeData(**result["data"]))