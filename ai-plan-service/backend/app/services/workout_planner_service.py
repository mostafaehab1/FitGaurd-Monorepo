from backend.app.models.user import User

# Import the generator from AI/services/ folder
from services.workout_generator import generate_workout_plan as _generate


def generate_plan_for_user(user: User, payload: dict) -> dict:
    """
    Wraps workout_generator.generate_workout_plan.
    Accepts the User ORM object + form payload dict.

    Note: 'name' comes from the form payload (user's display name),
    not from the User DB model, matching the Streamlit sidebar behavior.
    """
    plan_data = _generate(
        name      = payload["name"],
        goal      = payload["goal"],
        level     = payload["level"],
        duration  = payload["duration"],
        equipment = payload["equipment"],
    )
    return plan_data
