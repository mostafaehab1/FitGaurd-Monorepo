from fastapi import FastAPI

from backend.app.core.config import settings
from backend.app.routers.users import router as users_router
from backend.app.routers.workouts import router as workouts_router
from backend.app.routers.nutrition import router as nutrition_router

app = FastAPI(title=settings.project_name)
app.include_router(users_router, prefix=settings.api_v1_prefix)
app.include_router(workouts_router, prefix=settings.api_v1_prefix)
app.include_router(nutrition_router, prefix=settings.api_v1_prefix)


@app.get("/health")
async def health_check():
    return {"status": "ok"}
