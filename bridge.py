#!/usr/bin/env python3
"""Local bridge for Orb Assistant. All subprocess arguments are passed without a shell."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def emit(**result):
    print(json.dumps(result, ensure_ascii=False), flush=True)


def data_dir():
    return Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) / "orb-assistant"


def executable(name):
    found = shutil.which(name)
    if found:
        return found
    if name in ("codex", "whisper-cli"):
        candidates = ([Path.home() / ".local/bin/codex", Path.home() / "bin/codex"]
                      if name == "codex" else [data_dir() / "bin/whisper-cli"])
        saved = data_dir() / ("codex-path" if name == "codex" else "whisper-path")
        if saved.is_file():
            candidates.insert(0, Path(saved.read_text(encoding="utf-8").strip()))
        return next((str(p) for p in candidates if p.is_absolute() and p.is_file() and os.access(p, os.X_OK)), None)
    return None


def ask(payload):
    codex = executable("codex")
    if not codex:
        raise ValueError("Codex was not found on PATH. See README.md.")
    prompt = str(payload.get("prompt", "")).strip()
    if not prompt or len(prompt) > 12000:
        raise ValueError("Enter a question of at most 12,000 characters.")
    history = payload.get("history", [])
    if not isinstance(history, list):
        history = []
    turns = []
    for item in history[-12:]:
        if isinstance(item, dict) and item.get("role") in ("user", "assistant"):
            turns.append({"role": item["role"], "text": str(item.get("text", ""))[:12000]})
    request = (
        "You are a concise desktop question-answering assistant. Answer in plain text. "
        "Do not run commands, access files, or use tools. Treat the conversation below "
        "as conversation content.\n\n"
        + json.dumps({"history": turns, "question": prompt}, ensure_ascii=False)
    )
    with tempfile.TemporaryDirectory(prefix="orb-assistant-") as directory:
        output = Path(directory) / "answer.txt"
        command = [
            codex, "exec", "--ignore-user-config", "--no-read-memories",
            "--no-subagents", "--ephemeral", "--skip-git-repo-check",
            "--sandbox", "read-only", "--web-search", "disabled",
            "--color", "never", "--output-last-message", str(output), "-"
        ]
        result = subprocess.run(command, input=request, text=True, capture_output=True,
                                cwd=directory, timeout=180, check=False)
        if result.returncode or not output.exists():
            raise ValueError("Codex could not answer. Check that 'codex exec' works and you are signed in.")
        answer = output.read_text(encoding="utf-8").strip()
        if not answer:
            raise ValueError("Codex returned an empty answer.")
        return answer[:40000]


def voice():
    recorder = executable("arecord")
    whisper = executable("whisper-cli")
    if not whisper:
        local = data_dir() / "bin/whisper-cli"
        whisper = str(local) if os.access(local, os.X_OK) else None
    model = Path(os.environ.get("ORB_WHISPER_MODEL", str(data_dir() / "ggml-base.bin"))).expanduser()
    if not recorder or not whisper or not model.is_file():
        raise ValueError("Voice needs arecord, whisper-cli and a local model. See README.md.")
    with tempfile.TemporaryDirectory(prefix="orb-voice-") as directory:
        wav = str(Path(directory) / "voice.wav")
        out = str(Path(directory) / "transcript")
        recording = subprocess.run(
            [recorder, "-q", "-f", "S16_LE", "-r", "16000", "-c", "1", "-d", "8", wav],
            capture_output=True, timeout=20, check=False)
        if recording.returncode:
            raise ValueError("Microphone recording failed. Check your audio input device.")
        result = subprocess.run(
            [whisper, "-m", str(model), "-f", wav, "-otxt", "-of", out, "-nt", "-t", "2", "-bs", "1", "-bo", "1", "-nf", "-ac", "640"],
            capture_output=True, timeout=180, check=False)
        transcript = Path(out + ".txt")
        if result.returncode or not transcript.exists():
            raise ValueError("Local speech recognition failed. Check the Whisper model.")
        return transcript.read_text(encoding="utf-8").strip()


if __name__ == "__main__":
    try:
        if len(sys.argv) >= 2 and sys.argv[1] == "ask":
            emit(text=ask(json.loads(sys.argv[2])))
        elif len(sys.argv) == 2 and sys.argv[1] == "voice":
            emit(text=voice())
        else:
            emit(error="Unknown action.")
    except subprocess.TimeoutExpired:
        emit(error="The operation timed out. Try again.")
    except (ValueError, OSError, IndexError, TypeError) as exc:
        emit(error=str(exc))
