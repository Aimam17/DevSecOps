from app.main import app
from fastapi.testclient import TestClient

c = TestClient(app)


def test_health_and_ready():
    assert c.get("/healthz").json() == {"status": "ok"}
    assert c.get("/readyz").status_code == 200


def test_payment_round_trip():
    r = c.post("/api/v1/payments", json={"amount": "19.99", "currency": "USD", "reference": "order-1"})
    assert r.status_code == 201
    assert c.get(f"/api/v1/payments/{r.json()['id']}").json()["amount"] == "19.99"


def test_input_validation_rejects_injection_shaped_input():
    assert c.post("/api/v1/payments", json={"amount": "1", "currency": "USD", "reference": "x'; DROP TABLE"}).status_code == 422
    assert c.post("/api/v1/payments", json={"amount": "-5", "currency": "USD", "reference": "a"}).status_code == 422
