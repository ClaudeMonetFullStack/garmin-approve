import asyncio

import pytest
from httpx import ASGITransport, AsyncClient

from server.main import app
from server.store import RequestStore, _make_summary


# --- Unit tests for store ---


def test_make_summary_bash():
    s = _make_summary("Bash", {"command": "rm -rf /tmp/test"})
    assert s.startswith("Bash: ")
    assert len(s) <= 26


def test_make_summary_edit_long_path():
    s = _make_summary("Edit", {"file_path": "/very/long/path/to/some/file.py"})
    assert s.startswith("Edit: ")
    assert len(s) <= 26


def test_make_summary_truncation():
    s = _make_summary("Bash", {"command": "a" * 100})
    assert len(s) <= 26
    assert s.endswith("...")


@pytest.mark.asyncio
async def test_store_roundtrip():
    s = RequestStore()
    req_id, summary = s.create_request("Bash", {"command": "ls"})
    assert s.get_pending() == (req_id, summary)

    ok = s.set_decision(req_id, "allow")
    assert ok is True

    decision = await s.await_decision(req_id, timeout=1)
    assert decision == "allow"

    assert s.get_pending() is None


@pytest.mark.asyncio
async def test_store_long_poll_wakes_on_decision():
    s = RequestStore()
    req_id, _ = s.create_request("Bash", {"command": "ls"})

    async def decide_later():
        await asyncio.sleep(0.1)
        s.set_decision(req_id, "deny")

    task = asyncio.create_task(decide_later())
    decision = await s.await_decision(req_id, timeout=5)
    assert decision == "deny"
    await task


@pytest.mark.asyncio
async def test_store_timeout():
    s = RequestStore()
    req_id, _ = s.create_request("Bash", {"command": "ls"})
    decision = await s.await_decision(req_id, timeout=0.1)
    assert decision is None


# --- Integration tests for API ---

API_KEY = "test-key"
HEADERS = {"X-API-Key": API_KEY}


@pytest.fixture(autouse=True)
def _reset_store(monkeypatch):
    """Reset the store and set API key for each test."""
    monkeypatch.setattr("server.main.store", RequestStore())
    monkeypatch.setattr("server.config.API_KEY", API_KEY)
    monkeypatch.setattr("server.main.API_KEY", API_KEY)


@pytest.mark.asyncio
async def test_health():
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as ac:
        r = await ac.get("/health")
        assert r.status_code == 200
        assert r.json() == {"status": "ok"}


@pytest.mark.asyncio
async def test_auth_required():
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as ac:
        r = await ac.get("/pending")
        assert r.status_code == 422  # missing header


@pytest.mark.asyncio
async def test_auth_wrong_key():
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as ac:
        r = await ac.get("/pending", headers={"X-API-Key": "wrong"})
        assert r.status_code == 401


@pytest.mark.asyncio
async def test_full_roundtrip():
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as ac:
        # Create request
        r = await ac.post(
            "/request",
            json={"tool_name": "Bash", "tool_input": {"command": "rm -rf /tmp"}},
            headers=HEADERS,
        )
        assert r.status_code == 200
        data = r.json()
        request_id = data["request_id"]

        # Check pending
        r = await ac.get("/pending", headers=HEADERS)
        assert r.status_code == 200
        assert r.json()["request_id"] == request_id

        # Post decision
        r = await ac.post(
            f"/decision/{request_id}",
            json={"decision": "allow"},
            headers=HEADERS,
        )
        assert r.status_code == 200
        assert r.json()["decision"] == "allow"

        # Pending should now be empty
        r = await ac.get("/pending", headers=HEADERS)
        assert r.json() == {}


@pytest.mark.asyncio
async def test_invalid_decision():
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as ac:
        r = await ac.post(
            "/request",
            json={"tool_name": "Bash", "tool_input": {"command": "ls"}},
            headers=HEADERS,
        )
        request_id = r.json()["request_id"]

        r = await ac.post(
            f"/decision/{request_id}",
            json={"decision": "maybe"},
            headers=HEADERS,
        )
        assert r.status_code == 400
