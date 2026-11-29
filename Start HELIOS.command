#!/bin/bash

ROOT="$(cd "$(dirname "$0")" && pwd)"

WHISPER_PID=""
HELIOS_PID=""
OLLAMA_PID=""
CHROME_PID=""
CHROME="$HOME/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [ ! -x "$CHROME" ]; then
    CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
fi

cleanup() {
    echo ""
    echo "Shutting down HELIOS..."

    trap '' INT TERM HUP
    for pid in "$CHROME_PID" "$HELIOS_PID" "$WHISPER_PID" "$OLLAMA_PID"; do
        if [ -n "$pid" ]; then
            kill "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
        fi
    done

    echo "HELIOS offline."
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

set -o pipefail


echo "===================================="
echo "       H.E.L.I.O.S. SYSTEM"
echo "===================================="

wait_ready() {
    for ((i=0; i<120; i++)); do
        if curl -fsS --max-time 1 "$1" >/dev/null 2>&1; then
            return 0
        fi
        sleep 1
    done
    return 1
}

for port in 11435 8178 8765; do
    if lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1; then
        echo "Port $port is occupied. Stop the existing service first."
        exit 1
    fi
done
for file in "$ROOT/Ollama.app/Contents/Resources/ollama" "$ROOT/Whisper/Engine/build/bin/whisper-server" "$ROOT/Whisper/Models/ggml-small.en.bin"; do
    if [ ! -f "$file" ]; then
        echo "Missing dependency: $file (see README.md)"
        exit 1
    fi
done
echo "[1/4] Checking Ollama..."

if lsof -nP -iTCP:11435 -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Port 11435 is already occupied. Stop the existing server first."
    exit 1
fi

if [ -f "$ROOT/.helios-model" ]; then
    HELIOS_MODEL="$(cat "$ROOT/.helios-model")"
fi
export HELIOS_MODEL="${HELIOS_MODEL:-qwen3.5:4b}"
export OLLAMA_HOST=127.0.0.1:11435
export OLLAMA_MODELS="$ROOT/AI_Models/models"
export OLLAMA_LOAD_TIMEOUT=15m
export OLLAMA_NO_CLOUD=1

"$ROOT/Ollama.app/Contents/Resources/ollama" serve &
OLLAMA_PID=$!

wait_ready http://127.0.0.1:11435/api/tags || exit 1

echo "[OK] AI backend online."
echo "[PRELOAD] Loading $HELIOS_MODEL into memory..."
echo "This may take several minutes. Please wait."

if ! python3 -c 'import json,os; print(json.dumps(dict(model=os.environ["HELIOS_MODEL"],stream=False,think=False,keep_alive=-1,messages=[dict(role="user",content="Say ready.")])))' | curl -fsS --max-time 1200 http://127.0.0.1:11435/api/chat     -H "Content-Type: application/json"     --data-binary @-     | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("done") and d.get("message",{}).get("content") else 1)'
then
    echo "[ERROR] Model preloading failed."
    exit 1
fi

echo "[OK] Model loaded and ready."

echo "[2/4] Starting Whisper..."

if ! curl -fsS --max-time 2 http://127.0.0.1:8178/health >/dev/null 2>&1; then
    "$ROOT/Whisper/Engine/build/bin/whisper-server" \
        -m "$ROOT/Whisper/Models/ggml-small.en.bin" \
        --host 127.0.0.1 \
        --port 8178 \
        -l en &
    WHISPER_PID=$!
fi

wait_ready http://127.0.0.1:8178/health || { echo "Whisper startup failed."; exit 1; }

echo "[OK] Speech recognition online."

echo "[3/4] Starting HELIOS and voice..."

"${HELIOS_PYTHON:-python3}" "$ROOT/Project/jarvis_ui.py" &
HELIOS_PID=$!

wait_ready http://127.0.0.1:8765/ || { echo "Dashboard startup failed."; exit 1; }

echo "[OK] HELIOS online."

echo "[4/4] Opening dashboard..."

if [ ! -x "$CHROME" ]; then
    echo "Google Chrome not found."
    exit 1
fi
"$CHROME" --user-data-dir="$ROOT/.helios-chrome" --no-first-run --no-default-browser-check --app="http://127.0.0.1:8765" &
CHROME_PID=$!
sleep 2
if ! kill -0 "$CHROME_PID" 2>/dev/null; then
    echo "Dashboard browser exited unexpectedly."
    exit 1
fi

echo ""
echo "ALL SYSTEMS ONLINE"
echo "Press Control + C to shut down."
echo ""

wait "$HELIOS_PID"
