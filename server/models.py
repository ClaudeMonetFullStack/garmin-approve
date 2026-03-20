from pydantic import BaseModel


class PermissionRequest(BaseModel):
    tool_name: str
    tool_input: dict = {}


class PermissionRequestResponse(BaseModel):
    request_id: str
    summary: str


class PendingResponse(BaseModel):
    request_id: str
    summary: str


class DecisionRequest(BaseModel):
    decision: str  # "allow" or "deny"


class DecisionResponse(BaseModel):
    decision: str  # "allow", "deny", or "timeout"
