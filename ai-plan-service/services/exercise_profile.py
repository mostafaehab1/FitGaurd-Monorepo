import os
import sys

# Ensure project root is importable
ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if ROOT_DIR not in sys.path:
    sys.path.append(ROOT_DIR)

from configs.exercise_config import EXERCISE_CONFIG


_ALIASES = {
    "hinge": "deadlift",
    "press": "pushup",
    "lunge": "lunge",
}


def resolve_exercise_key(exercise_key):
    if not exercise_key:
        return "bodyweight_squat"
    return _ALIASES.get(exercise_key, exercise_key)


def _to_title(exercise_key):
    return str(exercise_key).replace("_", " ").title()


def get_exercise_profile(exercise_key, fallback_name=None):
    resolved_key = resolve_exercise_key(exercise_key)
    cfg = EXERCISE_CONFIG.get(resolved_key, {})

    display_name = cfg.get("display_name") or fallback_name or _to_title(exercise_key)
    instructions = cfg.get(
        "instructions",
        "Maintain stable posture and follow the on-screen form cues.",
    )
    default_weight = cfg.get("default_weight", "Bodyweight")

    return {
        "requested_key": exercise_key,
        "resolved_key": resolved_key,
        "display_name": display_name,
        "instructions": instructions,
        "default_weight": default_weight,
    }
