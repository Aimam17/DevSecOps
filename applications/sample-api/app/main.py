"""sample-api: the onboarding demonstration service.

A deliberately small payments-style API that exercises everything the framework provides: secure container
build, SBOM and signature, Vault-injected secrets, Kubernetes health probes, Datadog APM and canary rollout.
"""

from __future__ import annotations

import os
import time
import uuid
from decimal import Decimal

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

app = FastAPI(title="sample-api", version=os.environ.get("APP_VERSION", "dev"))
_started = time.time()
_payments: dict[str, dict] = {}


class PaymentIn(BaseModel):
    amount: Decimal = Field(gt=0, max_digits=12, decimal_places=2)
    currency: str = Field(pattern=r"^[A-Z]{3}$")
    reference: str = Field(min_length=1, max_length=64, pattern=r"^[A-Za-z0-9_-]+$")


@app.get("/healthz")
def healthz() -> dict:
    return {"status": "ok"}


@app.get("/readyz")
def readyz() -> dict:
    # Ready only once the Vault-injected secret file is present (Vault Agent / Secrets Operator).
    secret_file = os.environ.get("APP_SECRET_FILE", "/vault/secrets/app.env")
    if os.environ.get("REQUIRE_VAULT_SECRET", "false") == "true" and not os.path.exists(secret_file):
        raise HTTPException(503, "secrets not injected yet")
    return {"status": "ready", "uptime_s": round(time.time() - _started, 1)}


@app.post("/api/v1/payments", status_code=201)
def create_payment(p: PaymentIn) -> dict:
    pid = uuid.uuid4().hex
    _payments[pid] = {"id": pid, "amount": str(p.amount), "currency": p.currency, "reference": p.reference,
                      "status": "accepted"}
    return _payments[pid]


@app.get("/api/v1/payments/{pid}")
def get_payment(pid: str) -> dict:
    if pid not in _payments:
        raise HTTPException(404, "not found")
    return _payments[pid]
