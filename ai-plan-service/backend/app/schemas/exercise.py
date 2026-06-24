from pydantic import BaseModel, ConfigDict, Field


class ExerciseRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    key: str
    name: str
    display_name: str | None = None
    target_muscle_groups: list[str]
    difficulty_level: str
    description: str | None = None
