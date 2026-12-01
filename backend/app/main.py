"""App entry point: creates the FastAPI app and wires everything together.

Run from the backend folder with:
    uvicorn app.main:app --reload
"""

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .database import init_db
from .realtime import ws_router
from .routes import router
from .seed import seed_if_empty


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Runs once when the server starts (everything before `yield`)."""
    init_db()
    seed_if_empty()
    yield


app = FastAPI(title="HaafSync Lite", lifespan=lifespan)


app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(router)
app.include_router(ws_router)


@app.get("/health")
def health() -> dict:
    """Simple check that the server is up (handy for Docker)."""
    return {"status": "ok"}
