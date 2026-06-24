from pathlib import Path
import os

from pydantic import BaseModel, Field


def _load_env_file(env_path: Path) -> None:
    if not env_path.exists():
        return

    for line in env_path.read_text(encoding="utf-8").splitlines():
        stripped_line = line.strip()
        if not stripped_line or stripped_line.startswith("#") or "=" not in stripped_line:
            continue

        key, value = stripped_line.split("=", 1)
        # Force overwrite so .env always wins over any empty env vars
        os.environ[key.strip()] = value.strip().strip('"').strip("'")


def _normalize_database_url(database_url: str) -> str:
    if database_url.startswith("postgresql://"):
        database_url = "postgresql+asyncpg://" + database_url.removeprefix("postgresql://")

    if database_url.startswith("postgresql+asyncpg://") and "ssl=" not in database_url and "sslmode=" not in database_url:
        separator = "&" if "?" in database_url else "?"
        database_url = f"{database_url}{separator}ssl=require"

    return database_url


_PROJECT_ROOT = Path(__file__).resolve().parents[3]
_load_env_file(_PROJECT_ROOT / ".env")


def _get_database_url() -> str:
    raw_database_url = (
        os.getenv("DATABASE_URL")
        or os.getenv("SUPABASE_DATABASE_URL")
        or "postgresql+asyncpg://postgres:postgres@localhost:5432/ai_fitness"
    )
    return _normalize_database_url(raw_database_url)


class Settings(BaseModel):
    project_name: str = "AI Fitness Trainer API"
    api_v1_prefix: str = "/api/v1"
    database_url: str
    groq_api_key: str = Field(default=os.getenv("GROQ_API_KEY", ""))


settings = Settings(database_url=_get_database_url())
