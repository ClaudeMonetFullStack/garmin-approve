# Garmin Approve

Approve or deny [Claude Code](https://docs.anthropic.com/en/docs/claude-code) permission prompts from your Garmin Fenix watch — no need to walk back to the terminal.

## How It Works

```
Claude Code ──PermissionRequest hook──> FastAPI server <──poll 3s── Garmin Fenix watch
```

1. Claude Code hits a permission prompt and fires the `PermissionRequest` hook
2. The hook POSTs the request to a local FastAPI server
3. The server holds the request; the hook long-polls for a decision
4. Your Garmin watch polls the server every 3 seconds via HTTPS tunnel
5. A native approve/deny dialog appears on your wrist
6. Your decision flows back through the server to the hook
7. Claude Code continues (or stops)

If the server is down or you don't respond, it falls back to the normal terminal prompt.

## Requirements

- Python 3.10+
- [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) (9.x)
- Java 11+ (for the Monkey C compiler)
- [cloudflared](https://github.com/cloudflare/cloudflared) (for HTTPS tunnel)
- [OpenMTP](https://openmtp.ganeshrvel.com/) (for sideloading to watch on macOS)
- Garmin Fenix 7 series (other Connect IQ devices may work with manifest changes)
- iPhone with Garmin Connect app (must be in recent apps for BLE relay)

## Setup

### 1. Server

```bash
git clone https://github.com/ClaudeMonetFullStack/garmin-approve.git
cd garmin-approve
cp .env.example .env        # Edit with a random API key
make setup                   # Creates venv, installs dependencies
make test                    # Verify everything works
```

### 2. Hook

Symlink the hook and add it to your Claude Code settings:

```bash
ln -sf "$(pwd)/hook/watch-approval.sh" ~/.claude/hooks/watch-approval.sh
```

Add to `~/.claude/settings.json` under `"hooks"`:

```json
"PermissionRequest": [
  {
    "hooks": [
      {
        "type": "command",
        "command": "~/.claude/hooks/watch-approval.sh"
      }
    ]
  }
]
```

### 3. HTTPS Tunnel

Garmin requires HTTPS. Run cloudflared to tunnel your local server:

```bash
make server-dev   # Terminal tab 1
make tunnel       # Terminal tab 2 — note the https://*.trycloudflare.com URL
```

The tunnel URL changes each session on the free tier.

### 4. Watch App

Generate a developer key (one-time):

```bash
openssl genrsa -out ~/garmin-developer-key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER \
  -in ~/garmin-developer-key.pem -out ~/garmin-developer-key.der -nocrypt
```

Configure the watch app with your server URL and API key:

```bash
cp watch/resources/strings/strings.xml.example watch/resources/strings/strings.xml
# Edit strings.xml with your tunnel URL and API key
```

Build and sideload:

```bash
make watch-build   # Produces watch/bin/GarminApprove.prg
# Connect watch via USB, open OpenMTP, copy .prg to GARMIN/APPS/
```

## Usage

1. Start the server and tunnel (two terminal tabs)
2. Launch **GarminApprove** on your watch — it shows "Watching..."
3. Walk away from your computer
4. When Claude Code needs permission, your watch buzzes with the tool name
5. Press UP to approve, DOWN to deny
6. Claude Code continues immediately

## API Endpoints

| Endpoint | Method | Purpose | Called by |
|---|---|---|---|
| `/health` | GET | Server status (no auth) | You |
| `/request` | POST | Register a permission request | Hook |
| `/pending` | GET | Get oldest unresolved request | Watch |
| `/decision/{id}` | GET | Long-poll for a decision | Hook |
| `/decision/{id}` | POST | Submit approve/deny | Watch |

All endpoints except `/health` require an `X-API-Key` header.

## License

[MIT](LICENSE)
