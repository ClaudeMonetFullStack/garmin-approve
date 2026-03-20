.PHONY: server-dev test hook-test watch-build watch-sim setup tunnel health dev

# Load .env if it exists
ifneq (,$(wildcard .env))
    include .env
    export
endif

GARMIN_APPROVE_PORT ?= 8765
GARMIN_APPROVE_API_KEY ?= test-key
CONNECT_IQ_SDK ?= $(HOME)/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.1.0-2026-03-09-6a872a80b/bin

setup:
	python3 -m venv .venv
	.venv/bin/pip install -e ".[dev]"
	@echo "Run: cp .env.example .env && edit .env with your API key"

server-dev:
	.venv/bin/uvicorn server.main:app --host 0.0.0.0 --port $(GARMIN_APPROVE_PORT) --reload

test:
	.venv/bin/pytest tests/ -v

health:
	@curl -s http://localhost:$(GARMIN_APPROVE_PORT)/health | python3 -m json.tool

hook-test:
	@echo '{"tool_name":"Bash","tool_input":{"command":"rm -rf /tmp/test"}}' | \
		GARMIN_APPROVE_SERVER=http://localhost:$(GARMIN_APPROVE_PORT) \
		GARMIN_APPROVE_API_KEY=$(GARMIN_APPROVE_API_KEY) \
		bash hook/watch-approval.sh

dev:
	@echo "Starting server + tunnel..."
	.venv/bin/uvicorn server.main:app --host 0.0.0.0 --port $(GARMIN_APPROVE_PORT) --reload &
	@sleep 1
	cloudflared tunnel --url http://localhost:$(GARMIN_APPROVE_PORT)

tunnel:
	cloudflared tunnel --url http://localhost:$(GARMIN_APPROVE_PORT)

watch-build:
	"$(CONNECT_IQ_SDK)/monkeyc" \
		-o watch/bin/GarminApprove.prg \
		-f watch/monkey.jungle \
		-y $(HOME)/garmin-developer-key.der \
		-d fenix7

watch-sim:
	"$(CONNECT_IQ_SDK)/connectiq" &
	sleep 2
	"$(CONNECT_IQ_SDK)/monkeyc" \
		-o watch/bin/GarminApprove.prg \
		-f watch/monkey.jungle \
		-y $(HOME)/garmin-developer-key.der \
		-d fenix7
	"$(CONNECT_IQ_SDK)/monkeydo" watch/bin/GarminApprove.prg fenix7
