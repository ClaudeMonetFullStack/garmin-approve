from fastapi import Depends, FastAPI, Header, HTTPException

from .config import API_KEY
from .models import (
    DecisionRequest,
    DecisionResponse,
    PendingResponse,
    PermissionRequest,
    PermissionRequestResponse,
)
from .store import RequestStore

app = FastAPI(title="Garmin Approve")
store = RequestStore()


def verify_api_key(x_api_key: str = Header(...)) -> None:
    if not API_KEY:
        raise HTTPException(status_code=500, detail="API key not configured")
    if x_api_key != API_KEY:
        raise HTTPException(status_code=401, detail="Invalid API key")


@app.get("/health")
async def health():
    return {"status": "ok"}


@app.post("/request", response_model=PermissionRequestResponse)
async def create_request(body: PermissionRequest, _: None = Depends(verify_api_key)):
    request_id, summary = store.create_request(body.tool_name, body.tool_input)
    return PermissionRequestResponse(request_id=request_id, summary=summary)


@app.get("/pending", response_model=PendingResponse | dict)
async def get_pending(_: None = Depends(verify_api_key)):
    result = store.get_pending()
    if result is None:
        return {}
    request_id, summary = result
    return PendingResponse(request_id=request_id, summary=summary)


@app.get("/decision/{request_id}", response_model=DecisionResponse)
async def await_decision(
    request_id: str, timeout: int = 60, _: None = Depends(verify_api_key)
):
    timeout = min(timeout, 120)  # cap at 2 minutes
    decision = await store.await_decision(request_id, timeout=timeout)
    if decision is None:
        return DecisionResponse(decision="timeout")
    store.cleanup(request_id)
    return DecisionResponse(decision=decision)


@app.delete("/request/{request_id}")
async def cancel_request(request_id: str, _: None = Depends(verify_api_key)):
    """Cancel a pending request (hook exited without a watch decision)."""
    store.cleanup(request_id)
    return {"status": "cancelled"}


@app.post("/decision/{request_id}", response_model=DecisionResponse)
async def set_decision(
    request_id: str,
    body: DecisionRequest,
    _: None = Depends(verify_api_key),
):
    if body.decision not in ("allow", "deny"):
        raise HTTPException(
            status_code=400, detail="Decision must be 'allow' or 'deny'"
        )
    ok = store.set_decision(request_id, body.decision)
    if not ok:
        raise HTTPException(
            status_code=404, detail="Request not found or already decided"
        )
    return DecisionResponse(decision=body.decision)
