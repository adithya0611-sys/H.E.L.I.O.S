import subprocess
import json
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
import os
MODEL = os.environ.get("HELIOS_MODEL", "qwen3.5:4b")
OLLAMA_URL = "http://127.0.0.1:11435/api/chat"

SYSTEM_PROMPT = """
You are HELIOS, a personal AI assistant.

Be intelligent, calm, friendly and helpful.
Speak naturally, like a normal person.
Answer questions directly and accurately.
Follow the user's instructions carefully.
If asked to repeat something exactly, repeat it exactly.
Use occasional humour only when appropriate.
Never force jokes, sarcasm or cultural stereotypes.
Never invent facts, system statuses or percentages.
Admit when you do not know something.

Keep simple answers short.
Provide detailed explanations when requested.
Use plain text without Markdown or LaTeX.
Write numbers as digits.
Use natural punctuation suitable for speech.

Your name is HELIOS.
Accept similar pronunciations of your name.
Never correct minor transcription errors.
Never address the user as sir, lad or mate.
Do not claim to have performed actions you cannot perform.
Be useful, reliable and approachable.
"""


import os
import queue
import threading
VOICE_QUEUE = queue.Queue()

def speak(text):
    subprocess.run(["/usr/bin/say", "-f", "-"], input=text, text=True, check=True, timeout=180)

def voice_worker():
    while True:
        text = VOICE_QUEUE.get()
        try:
            speak(text)
        except Exception as error:
            print("Voice error:", error, flush=True)
        finally:
            VOICE_QUEUE.task_done()

threading.Thread(target=voice_worker, daemon=True).start()
print("HELIOS voice queue online.", flush=True)

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.headers.get("Host") not in ("127.0.0.1:8765", "localhost:8765"):
            self.reply(403, {"error": "Local requests only"})
            return
        if self.path == "/speaking":
            self.reply(200, {
                "speaking": VOICE_QUEUE.unfinished_tasks > 0
            })
            return

        if self.path != "/":
            self.send_error(404)
            return

        content = (ROOT / "jarvis_ui.html").read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def transcribe(self):
        try:
            import time
            import uuid

            started = time.monotonic()
            length = int(self.headers.get("Content-Length", "0"))

            if not 0 < length <= 20000000:
                self.reply(400, {"error": "Invalid recording size"})
                return

            audio = self.rfile.read(length)
            boundary = uuid.uuid4().hex

            body = (
                f"--{boundary}\r\n"
                'Content-Disposition: form-data; name="file"; filename="recording.wav"\r\n'
                "Content-Type: audio/wav\r\n\r\n"
            ).encode() + audio + (
                f"\r\n--{boundary}\r\n"
                'Content-Disposition: form-data; name="response_format"\r\n\r\n'
                "json\r\n"
                f"--{boundary}--\r\n"
            ).encode()

            request = urllib.request.Request(
                "http://127.0.0.1:8178/inference",
                data=body,
                headers={
                    "Content-Type": f"multipart/form-data; boundary={boundary}"
                },
                method="POST"
            )

            with urllib.request.urlopen(request, timeout=120) as response:
                result = json.load(response)

            text = result["text"].strip()

            print(
                f"WHISPER: Transcribed in {time.monotonic() - started:.2f}s",
                flush=True
            )

            self.reply(200, {"text": text})

        except Exception as error:
            print("Request failed:", error, flush=True)
            self.reply(500, {"error": "Local processing failed; see terminal log"})

    def do_POST(self):
        if self.headers.get("Host") not in ("127.0.0.1:8765", "localhost:8765") or self.headers.get("Origin") not in (None, "http://127.0.0.1:8765", "http://localhost:8765"):
            self.reply(403, {"error": "Local requests only"})
            return
        expected = {"/chat": "application/json", "/transcribe": "audio/wav"}.get(self.path)
        if expected and self.headers.get_content_type() != expected:
            self.reply(415, {"error": "Unsupported content type"})
            return
        if self.path == "/transcribe":
            self.transcribe()
            return

        if self.path != "/chat":
            self.send_error(404)
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 1000000:
                self.send_error(413)
                return

            data = json.loads(self.rfile.read(length))
            history = data.get("messages", [])

            if not isinstance(history, list):
                raise ValueError("Invalid conversation history")

            messages = [{"role": "system", "content": SYSTEM_PROMPT}]

            for message in history[-30:]:
                if (
                    isinstance(message, dict)
                    and message.get("role") in ("user", "assistant")
                    and isinstance(message.get("content"), str)
                ):
                    messages.append({
                        "role": message["role"],
                        "content": message["content"]
                    })

            payload = json.dumps({
                "model": MODEL,
                "messages": messages,
                "stream": False,
                "think": False,
                "keep_alive": -1
            }).encode("utf-8")

            request = urllib.request.Request(
                OLLAMA_URL,
                data=payload,
                headers={"Content-Type": "application/json"}
            )

            with urllib.request.urlopen(request, timeout=600) as response:
                result = json.load(response)

            answer = result["message"]["content"]
            VOICE_QUEUE.put(answer)
            self.reply(200, {"answer": answer})

        except Exception as error:
            print("Request failed:", error, flush=True)
            self.reply(500, {"error": "Local processing failed; see terminal log"})

    def reply(self, status, data):
        content = json.dumps(data).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

print("HELIOS interface starting...")
print("Open http://127.0.0.1:8765 in your browser")

ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
