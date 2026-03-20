# Garmin Approve — Claude Code Watch Permissions

Approve/deny Claude Code permission prompts from a Garmin Fenix watch.

## Architecture

```
Claude Code ──PermissionRequest hook──> FastAPI server <──poll 3s── Garmin Fenix (via phone BLE)
```

- **Server:** FastAPI, in-memory store with asyncio.Event long-polling
- **Hook:** Bash script, POSTs request → long-polls for decision → outputs JSON
- **Watch:** Monkey C app, polls /pending, shows ConfirmationView, POSTs decision

## Development

```bash
make server-dev    # Run server with auto-reload
make test          # Run pytest
make hook-test     # Test hook with fake JSON
make watch-build   # Build .prg for sideloading
make watch-sim     # Build and run in simulator
```

## Rules

- `.env` contains the API key — never commit it
- `watch/resources/strings/strings.xml` is gitignored (contains server URL + key)
- Hook must ALWAYS fall back to `{"permissionDecision": "ask"}` on any error
- Server responses must ALWAYS be JSON (Garmin errors on non-JSON)
