#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    echo "Apple Silicon macOS is required for this experimental installer."
    exit 1
fi
for cmd in python3 git cmake curl lsof; do
    command -v "$cmd" >/dev/null || { echo "Install $cmd first (see README)."; exit 1; }
done
if [[ ! -d "/Applications/Google Chrome.app" && ! -d "$HOME/Applications/Google Chrome.app" ]]; then
    echo "Install Google Chrome first."
    exit 1
fi
if [[ ! -x "$ROOT/Ollama.app/Contents/Resources/ollama" ]]; then
    if [[ ! -x /Applications/Ollama.app/Contents/Resources/ollama ]]; then
        echo "Install Ollama from https://ollama.com/download first."
        exit 1
    fi
    ditto /Applications/Ollama.app "$ROOT/Ollama.app"
fi
RAM=$(( $(sysctl -n hw.memsize) / 1073741824 ))
echo "Detected unified memory: ${RAM} GiB"
echo "1) Qwen 3.5 0.8B (lightweight)"
echo "2) Qwen 3.5 2B (fast)"
echo "3) Qwen 3.5 4B (default)"
echo "4) Qwen 3.5 9B (16 GiB or more suggested)"
echo "5) Qwen 3.5 27B (32 GiB or more suggested)"
echo "6) Custom local Ollama model"
read -r -p "Select model [3]: " choice
case "${choice:-3}" in
  1) MODEL=qwen3.5:0.8b ;;
  2) MODEL=qwen3.5:2b ;;
  3) MODEL=qwen3.5:4b ;;
  4) MODEL=qwen3.5:9b ;;
  5) MODEL=qwen3.5:27b ;;
  6) read -r -p "Local model tag: " MODEL ;;
  *) echo "Invalid selection."; exit 1 ;;
esac
if [[ ! "$MODEL" =~ ^[a-zA-Z0-9][a-zA-Z0-9._/:a-zA-Z0-9-]*$ || "$MODEL" == *cloud* ]]; then
    echo "Invalid or cloud model tag."; exit 1
fi
if [[ ( "$MODEL" == qwen3.5:9b && "$RAM" -lt 16 ) || ( "$MODEL" == qwen3.5:27b && "$RAM" -lt 32 ) ]]; then
    read -r -p "Model may exceed available memory. Continue? [y/N]: " confirm
    [[ "$confirm" == y || "$confirm" == Y ]] || exit 1
fi
echo "Selected model: $MODEL"
bash scripts/setup-python.sh
mkdir -p Whisper Models AI_Models/models Whisper/Models
if [[ ! -d Whisper/Engine/.git ]]; then
    git clone --depth 1 https://github.com/ggml-org/whisper.cpp.git Whisper/Engine
fi
cmake -S Whisper/Engine -B Whisper/Engine/build -DCMAKE_BUILD_TYPE=Release
cmake --build Whisper/Engine/build --config Release -j 4
if [[ ! -s Whisper/Models/ggml-small.en.bin ]]; then
    curl -fL --retry 3 https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en.bin -o Whisper/Models/ggml-small.en.bin.part
    mv Whisper/Models/ggml-small.en.bin.part Whisper/Models/ggml-small.en.bin
fi
if lsof -nP -iTCP:11435 -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Stop the service on port 11435 and retry."
    exit 1
fi
export OLLAMA_HOST=127.0.0.1:11435 OLLAMA_MODELS="$ROOT/AI_Models/models" OLLAMA_NO_CLOUD=1
OLLAMA="$ROOT/Ollama.app/Contents/Resources/ollama"
"$OLLAMA" serve &
PID=$!
trap 'kill "$PID" 2>/dev/null || true; wait "$PID" 2>/dev/null || true' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for ((i=0;i<120;i++)); do
    if curl -fsS --max-time 1 http://127.0.0.1:11435/api/tags >/dev/null 2>&1; then break; fi
    kill -0 "$PID" || exit 1
    sleep 1
done
curl -fsS --max-time 5 http://127.0.0.1:11435/api/tags >/dev/null
"$OLLAMA" pull "$MODEL"
printf '%s\n' "$MODEL" > "$ROOT/.helios-model.tmp"
mv "$ROOT/.helios-model.tmp" "$ROOT/.helios-model"
echo 'Setup complete. After this script exits, run HELIOS_PYTHON="$PWD/.venv/bin/python" bash "Start HELIOS.command"'
