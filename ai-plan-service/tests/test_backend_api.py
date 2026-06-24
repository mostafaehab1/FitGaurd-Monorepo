from datetime import datetime

import pytest
from fastapi.testclient import TestClient
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from backend.app.db.base import Base
from backend.app.db.session import get_db
from backend.app.main import app
from backend.app.models import Exercise


TEST_DB_URL = "sqlite+aiosqlite:///./test_backend_api.db"


@pytest.fixture(scope="function")
async def db_session_factory() -> async_sessionmaker[AsyncSession]:
    engine = create_async_engine(TEST_DB_URL, future=True)

    # Ensure model metadata is loaded before schema creation.
    from backend.app.models import exercise as _exercise  # noqa: F401
    from backend.app.models import user as _user  # noqa: F401
    from backend.app.models import workout as _workout  # noqa: F401

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)

    session_factory = async_sessionmaker(bind=engine, class_=AsyncSession, expire_on_commit=False)

    yield session_factory

    await engine.dispose()


@pytest.fixture(scope="function")
def client(db_session_factory: async_sessionmaker[AsyncSession]) -> TestClient:
    async def _override_get_db():
        async with db_session_factory() as session:
            yield session

    app.dependency_overrides[get_db] = _override_get_db

    with TestClient(app) as test_client:
        yield test_client

    app.dependency_overrides.clear()


@pytest.fixture(scope="function")
async def seeded_exercise_id(db_session_factory: async_sessionmaker[AsyncSession]) -> int:
    async with db_session_factory() as session:
        exercise = Exercise(
            key="bodyweight_squat",
            name="Bodyweight Squat",
            display_name="Bodyweight Squat",
            target_muscle_groups=["legs", "glutes"],
            difficulty_level="beginner",
            description="Basic squat movement",
        )
        session.add(exercise)
        await session.commit()
        await session.refresh(exercise)
        return exercise.id


def _valid_user_payload(email: str = "user@example.com") -> dict:
    return {
        "full_name": "Test User",
        "email": email,
        "gender": "male",
        "age": 28,
        "weight_kg": 78.0,
        "height_cm": 178.0,
        "activity_level": "moderate",
        "primary_goal": "muscle_building",
    }


def test_health_check(client: TestClient) -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_create_user_success(client: TestClient) -> None:
    response = client.post("/api/v1/users/", json=_valid_user_payload())

    assert response.status_code == 201
    body = response.json()
    assert body["id"] > 0
    assert body["email"] == "user@example.com"
    assert body["primary_goal"] == "muscle_building"


def test_create_user_duplicate_email_returns_409(client: TestClient) -> None:
    payload = _valid_user_payload()

    first = client.post("/api/v1/users/", json=payload)
    second = client.post("/api/v1/users/", json=payload)

    assert first.status_code == 201
    assert second.status_code == 409
    assert second.json()["detail"] == "Email already exists"


def test_create_user_validation_error_returns_422(client: TestClient) -> None:
    invalid_payload = _valid_user_payload()
    invalid_payload["age"] = 10

    response = client.post("/api/v1/users/", json=invalid_payload)

    assert response.status_code == 422


def test_generate_workout_plan_for_user_success(client: TestClient) -> None:
    user_response = client.post("/api/v1/users/", json=_valid_user_payload())
    user_id = user_response.json()["id"]

    response = client.post(f"/api/v1/users/{user_id}/workout-plans")

    assert response.status_code == 201
    body = response.json()
    assert body["user_id"] == user_id
    assert body["goal"] == "muscle_building"
    assert body["difficulty"] in {"foundational", "intermediate", "advanced"}
    assert "focus" in body["plan_data"]


def test_generate_workout_plan_user_not_found_returns_404(client: TestClient) -> None:
    response = client.post("/api/v1/users/999999/workout-plans")

    assert response.status_code == 404
    assert response.json()["detail"] == "User not found"


def test_generate_nutrition_plan_for_user_success(client: TestClient) -> None:
    user_response = client.post("/api/v1/users/", json=_valid_user_payload(email="food@example.com"))
    user_id = user_response.json()["id"]

    response = client.post(f"/api/v1/users/{user_id}/nutrition-plans")

    assert response.status_code == 201
    body = response.json()
    assert body["user_id"] == user_id
    assert body["calorie_target"] > 0
    assert set(body["macro_targets"].keys()) == {"protein_g", "carbs_g", "fat_g"}


def test_generate_nutrition_plan_user_not_found_returns_404(client: TestClient) -> None:
    response = client.post("/api/v1/users/999999/nutrition-plans")

    assert response.status_code == 404
    assert response.json()["detail"] == "User not found"


def test_create_workout_session_success(client: TestClient, seeded_exercise_id: int) -> None:
    user_response = client.post("/api/v1/users/", json=_valid_user_payload(email="session@example.com"))
    user_id = user_response.json()["id"]

    payload = {
        "user_id": user_id,
        "workout_plan_id": None,
        "started_at": datetime(2026, 2, 8, 10, 0, 0).isoformat(),
        "ended_at": datetime(2026, 2, 8, 10, 20, 0).isoformat(),
        "duration_seconds": 1200,
        "total_target_reps": 30,
        "total_actual_reps": 28,
        "improper_reps": 2,
        "cv_summary": {"overall_form_score": 0.9},
        "notes": "Strong session",
        "exercise_logs": [
            {
                "exercise_id": seeded_exercise_id,
                "plan_step_index": 0,
                "target_reps": 15,
                "actual_reps": 14,
                "improper_reps": 1,
                "duration_seconds": 300,
                "form_errors": [
                    {
                        "frame_index": 123,
                        "code": "knee_valgus",
                        "message": "Knees collapsed inward",
                        "severity": "low",
                    }
                ],
                "cv_metrics": {"avg_rom": 0.81},
            }
        ],
    }

    response = client.post("/api/v1/workouts/sessions", json=payload)

    assert response.status_code == 201
    body = response.json()
    assert body["user_id"] == user_id
    assert len(body["exercise_logs"]) == 1
    assert body["exercise_logs"][0]["exercise_id"] == seeded_exercise_id


def test_create_workout_session_user_not_found_returns_404(client: TestClient) -> None:
    payload = {
        "user_id": 999999,
        "workout_plan_id": None,
        "started_at": None,
        "ended_at": None,
        "duration_seconds": 10,
        "total_target_reps": 0,
        "total_actual_reps": 0,
        "improper_reps": 0,
        "cv_summary": None,
        "notes": None,
        "exercise_logs": [],
    }

    response = client.post("/api/v1/workouts/sessions", json=payload)

    assert response.status_code == 404
    assert response.json()["detail"] == "User not found"


def test_create_workout_session_exercise_not_found_returns_404(client: TestClient) -> None:
    user_response = client.post("/api/v1/users/", json=_valid_user_payload(email="missing-ex@example.com"))
    user_id = user_response.json()["id"]

    payload = {
        "user_id": user_id,
        "workout_plan_id": None,
        "started_at": None,
        "ended_at": None,
        "duration_seconds": 10,
        "total_target_reps": 5,
        "total_actual_reps": 5,
        "improper_reps": 0,
        "cv_summary": None,
        "notes": None,
        "exercise_logs": [
            {
                "exercise_id": 999999,
                "plan_step_index": 0,
                "target_reps": 5,
                "actual_reps": 5,
                "improper_reps": 0,
                "duration_seconds": 10,
                "form_errors": [],
                "cv_metrics": None,
            }
        ],
    }

    response = client.post("/api/v1/workouts/sessions", json=payload)

    assert response.status_code == 404
    assert response.json()["detail"] == "Exercise not found: 999999"
