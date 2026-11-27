import os

os.environ["DATABASE_URL"] = "sqlite:///./test.db"
os.environ["JWT_SECRET"] = "test-secret-test-secret-test-secret"

from datetime import date, timedelta

from fastapi.testclient import TestClient

from app import models  # noqa: F401
from app.database import Base, engine
from app.main import app

Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)
c = TestClient(app)


def auth(email):
    r = c.post("/auth/register", json={"name": email, "email": email, "password": "secret1"})
    assert r.status_code == 201, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}


def test_flow():
    assert c.get("/tiffin/plans").status_code == 401
    prov, cust = auth("p@example.com"), auth("c@example.com")
    assert c.post("/auth/login", json={"email": "p@example.com", "password": "bad"}).status_code == 401
    p = c.post("/tiffin/plans", headers=prov, json={"name": "Basic", "plan_type": "veg", "duration_days": 7, "price": "700.50"})
    assert p.status_code == 201, p.text
    pid = p.json()["id"]
    assert c.patch(f"/tiffin/plans/{pid}", headers=cust, json={"name": "x"}).status_code == 403
    assert c.patch(f"/tiffin/plans/{pid}", headers=prov, json={"name": "Basic+"}).json()["name"] == "Basic+"
    m = c.post("/tiffin/menu", headers=prov, json={"plan_id": pid, "day_of_week": 0, "meal_type": "lunch", "item_name": "Dal"})
    assert m.status_code == 201
    mid = m.json()["id"]
    assert c.patch(f"/tiffin/menu/{mid}", headers=prov, json={"item_name": "Dal Rice"}).json()["item_name"] == "Dal Rice"
    assert len(c.get(f"/tiffin/plans/{pid}/menu", headers=cust).json()) == 1

    today = date.today()
    s = c.post("/subscriptions/", headers=cust, json={"plan_id": pid, "start_date": str(today), "delivery_address": "12 Main St"})
    assert s.status_code == 201, s.text
    sid = s.json()["id"]
    assert s.json()["end_date"] == str(today + timedelta(days=6))
    body = {"delivery_date": str(today), "meal_type": "lunch"}
    assert c.post(f"/subscriptions/{sid}/deliveries", headers=cust, json=body).status_code == 409  # not active yet
    assert c.patch(f"/subscriptions/{sid}/pause", headers=cust).status_code == 409
    assert c.patch(f"/subscriptions/{sid}/confirm", headers=cust).json()["status"] == "active"
    d = c.post(f"/subscriptions/{sid}/deliveries", headers=cust, json=body)
    assert d.status_code == 201
    assert c.post(f"/subscriptions/{sid}/deliveries", headers=cust, json=body).status_code == 409  # duplicate
    up = c.patch(f"/subscriptions/{sid}/deliveries/{d.json()['id']}", headers=prov, json={"status": "delivered"})
    assert up.json()["delivered_at"]
    assert c.patch(f"/subscriptions/{sid}/pause", headers=cust).json()["status"] == "paused"
    assert c.patch(f"/subscriptions/{sid}/resume", headers=cust).json()["status"] == "active"
    r = c.post(f"/subscriptions/{sid}/renew", headers=cust)
    assert r.status_code == 201 and r.json()["start_date"] == str(today + timedelta(days=7))
    assert len(c.get("/subscriptions/", headers=cust).json()) == 2
    assert c.patch(f"/subscriptions/{sid}/cancel", headers=cust, json={"reason": "moving"}).json()["status"] == "cancelled"
    assert c.patch(f"/tiffin/plans/{pid}/deactivate", headers=prov).json()["is_active"] is False
    assert c.delete(f"/tiffin/menu/{mid}", headers=prov).status_code == 204


def test_realtime_broadcast():
    h = auth("rt@example.com")
    token = h["Authorization"].split()[1]
    with c.websocket_connect(f"/ws?token={token}") as ws:
        r = c.post("/tiffin/plans", headers=h, json={"name": "RT", "duration_days": 3, "price": "10"})
        assert r.status_code == 201
        assert ws.receive_json()["topic"] == "plans"
        c.patch(f"/tiffin/plans/{r.json()['id']}/deactivate", headers=h)
        assert ws.receive_json()["topic"] == "plans"
