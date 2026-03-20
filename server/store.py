import asyncio
import uuid
from collections import OrderedDict

MAX_DISPLAY_LEN = 26


def _make_summary(tool_name: str, tool_input: dict) -> str:
    """Build a short summary string for the watch display (~26 chars max)."""
    if tool_name == "Bash":
        detail = tool_input.get("command", "")
    elif tool_name == "Edit":
        detail = tool_input.get("file_path", "")
        # Show just the filename
        if "/" in detail:
            detail = detail.rsplit("/", 1)[-1]
    elif tool_name == "Write":
        detail = tool_input.get("file_path", "")
        if "/" in detail:
            detail = detail.rsplit("/", 1)[-1]
    elif tool_name == "Read":
        detail = tool_input.get("file_path", "")
        if "/" in detail:
            detail = detail.rsplit("/", 1)[-1]
    else:
        detail = next(iter(tool_input.values()), "") if tool_input else ""
        if not isinstance(detail, str):
            detail = str(detail)

    prefix = f"{tool_name}: "
    budget = MAX_DISPLAY_LEN - len(prefix)
    if len(detail) > budget:
        detail = detail[: budget - 3] + "..."
    return prefix + detail


class RequestStore:
    """In-memory store for pending permission requests with long-poll support."""

    def __init__(self) -> None:
        self._requests: OrderedDict[str, dict] = OrderedDict()

    def create_request(self, tool_name: str, tool_input: dict) -> tuple[str, str]:
        """Create a new pending request. Returns (request_id, summary)."""
        request_id = uuid.uuid4().hex[:12]
        summary = _make_summary(tool_name, tool_input)
        self._requests[request_id] = {
            "tool_name": tool_name,
            "tool_input": tool_input,
            "summary": summary,
            "decision": None,
            "event": asyncio.Event(),
        }
        return request_id, summary

    def get_pending(self) -> tuple[str, str] | None:
        """Return (request_id, summary) for the oldest unresolved request, or None."""
        for req_id, data in self._requests.items():
            if data["decision"] is None:
                return req_id, data["summary"]
        return None

    def set_decision(self, request_id: str, decision: str) -> bool:
        """Set the decision for a request. Returns False if not found."""
        if request_id not in self._requests:
            return False
        entry = self._requests[request_id]
        if entry["decision"] is not None:
            return False  # already decided
        entry["decision"] = decision
        entry["event"].set()
        return True

    async def await_decision(self, request_id: str, timeout: float) -> str | None:
        """Block until a decision is made or timeout. Returns decision or None."""
        if request_id not in self._requests:
            return None
        entry = self._requests[request_id]
        if entry["decision"] is not None:
            return entry["decision"]
        try:
            await asyncio.wait_for(entry["event"].wait(), timeout=timeout)
            return entry["decision"]
        except asyncio.TimeoutError:
            return None

    def cleanup(self, request_id: str) -> None:
        """Remove a resolved request from the store."""
        self._requests.pop(request_id, None)
