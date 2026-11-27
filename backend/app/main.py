from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .routers import auth, plans, subscriptions

app = FastAPI(title="Tiffin Service API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in settings.cors_origins.split(",")],
    allow_methods=["*"], allow_headers=["*"],
)
app.include_router(auth.router)
app.include_router(plans.router)
app.include_router(subscriptions.router)


@app.get("/health")
def health():
    return {"status": "ok"}
