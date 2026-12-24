from fastapi import FastAPI

from app.routers import (
    observation_map,
    species,
    starlight,
    suitability,
    tide,
    trails,
    trails_detail,
)
from app.regions.router import router as regions_router

app = FastAPI()

app.include_router(species.router)
app.include_router(suitability.router)
app.include_router(starlight.router)
app.include_router(trails.router)
app.include_router(trails_detail.router)
app.include_router(tide.router)
app.include_router(observation_map.router)
app.include_router(regions_router)


@app.get("/api/health")
def health() -> dict[str, str]:
    return {"status": "ok"}
