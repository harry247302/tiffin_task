import jwt
from fastapi import FastAPI, Request, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .realtime import hub
from .routers import admin, auth, plans, subscriptions

app = FastAPI(title="Tiffin Service API", version="1.0.0")
# app.add_middleware(
#     CORSMiddleware,
#     allow_origins=[o.strip() for o in settings.cors_origins.split(",")],
#     allow_methods=["*"], allow_headers=["*"],
# )
origins = [
    origin.strip()
    for origin in settings.cors_origins.split(",")
    if origin.strip()
]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
@app.get("/")
def root():
    return {
        "message": "Tiffin Service API is running",
        "status": "ok"
    }
app.include_router(auth.router)
app.include_router(plans.router)
app.include_router(subscriptions.router)
app.include_router(admin.router)


def _topic(path: str):
    if path.startswith("/admin"):
        return "subscriptions" if "/subscriptions" in path else "plans"
    if path.startswith("/subscriptions"):
        return "subscriptions"  # includes deliveries
    if path.startswith("/tiffin/menu"):
        return "menu"
    if path.startswith("/tiffin/plans"):
        return "plans"
    return None


@app.middleware("http")
async def notify_changes(request: Request, call_next):
    """After every successful create/update/delete, tell all connected clients."""
    response = await call_next(request)
    if request.method in ("POST", "PATCH", "PUT", "DELETE") and response.status_code < 400:
        topic = _topic(request.url.path)
        if topic:
            await hub.broadcast({"topic": topic, "method": request.method, "path": request.url.path})
    return response


@app.websocket("/ws")
async def ws_endpoint(websocket: WebSocket, token: str = ""):
    try:
        jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
    except jwt.PyJWTError:
        await websocket.close(code=4401)
        return
    await hub.connect(websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        pass
    finally:
        hub.disconnect(websocket)


@app.get("/health")
def health():
    return {"status": "ok"}
