# HELIOS

An experimental offline-first, voice-controlled personal AI assistant for Apple Silicon macOS.

## Features

- Selectable local Qwen inference through Ollama
- Whisper Small.en speech recognition and built-in macOS speech
- Custom HTML/CSS/JavaScript dashboard with continuous conversation mode
- Python HTTP backend, automatic model warmup and shutdown
- Portable project layout; models and engines are not included in this repository

## Architecture

Browser dashboard (127.0.0.1:8765) → Python backend → Ollama (11435), Whisper (8178), and macOS speech. All servers bind to loopback. No cloud AI is required after dependencies are installed.

## Setup (experimental)

Tested original prototype: Apple M4 MacBook Air, 16 GB RAM. A separate-directory installation was successfully tested by the owner. You need Python 3, Google Chrome, microphone permission, and sufficient storage for several GB of models and engines. Internet access is needed for initial downloads.

An experimental installer is available: `bash scripts/install.sh`. It requires Python 3, Git, CMake, Chrome, an installed Ollama app. It copies Ollama, builds Whisper, downloads Small.en and pulls the selected model. The installer offers 0.8B, 2B, 4B (default), 9B, 27B and custom local Ollama tags. It saves the successful selection in `.helios-model`; rerun the installer to change models. RAM guidance is approximate, and custom models are not guaranteed compatible. Speech uses the built-in macOS system voice. Upstream revisions are not fully pinned; the installer is not yet tested on a clean Mac. Manual setup below remains available.

1. Download or clone this repository.
2. Run `bash scripts/setup-python.sh` from its root.
3. Obtain [Ollama](https://ollama.com/), [whisper.cpp](https://github.com/ggml-org/whisper.cpp) from their upstream sources. Review their licenses before use or redistribution.
4. Provision the following paths relative to the repository root:

```text
Ollama.app/Contents/Resources/ollama
AI_Models/models/                 # Ollama model store containing qwen3.5:4b
Whisper/Engine/build/bin/whisper-server
Whisper/Models/ggml-small.en.bin
```

Build whisper.cpp for macOS with its upstream instructions and use the Small.en model. For Ollama, start the provisioned executable with OLLAMA_HOST=127.0.0.1:11435 and OLLAMA_MODELS pointing to the absolute AI_Models/models path, then use the same host with the Ollama CLI to pull qwen3.5:4b. Stop that server before launching HELIOS.

5. From the repository root, run:

```bash
HELIOS_PYTHON="$PWD/.venv/bin/python" bash "Start HELIOS.command"
```

Wait for model warmup (several minutes on slow USB storage). Allow microphone access when prompted. Press Control+C in the launcher terminal to shut down.

## Limitations

- Early development; macOS Apple Silicon only tested in the original prototype.
- CPU/memory/power indicators are demonstration values, not live measurements.
- Conversation history is session-only. No email integration or wake word.
- Local model responses can be inaccurate. The local HTTP server is not intended for public or LAN exposure.
- Experimental installer available; clean-machine testing and exact dependency verification remain pending. See RELEASE_CHECKLIST.md and SECURITY.md.

## Voice integration

HELIOS uses the built-in macOS `say` command with the system voice.

## License

Original HELIOS source code is licensed under MIT (see LICENSE). Third-party engines and models retain their own licenses. No redistribution rights are granted by this README. See THIRD_PARTY.md for outstanding checks.

The launcher uses a dedicated local Chrome profile (`.helios-chrome`) to isolate the dashboard from ordinary browser windows and stops its browser process on shutdown. This profile retains local browser settings and microphone permissions; it is excluded from Git. The owner reported successful shutdown testing on Apple Silicon macOS.

## Test status

The owner reported successful installation, Qwen 3.5 4B chat, microphone, macOS speech, continuous conversation, offline use while running, and shutdown on an M4 MacBook Air with 16 GB RAM. Other models, cold offline startup and the final error-handling change have not been runtime-tested. This is experimental software, not a security-audited product.
