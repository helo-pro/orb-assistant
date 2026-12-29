#!/usr/bin/env python3
"""Local bridge for Orb Assistant. Child processes are tied to the helper lifetime."""
import ctypes
import json
import os
from pathlib import Path
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time


def emit(**result):
    print(json.dumps(result, ensure_ascii=False), flush=True)


def data_dir():
    return Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) / "orb-assistant"


def executable(name):
    search_path = os.pathsep.join((str(Path.home() / ".local/bin"), str(Path.home() / "bin"), os.environ.get("PATH", "")))
    found = shutil.which(name, path=search_path)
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


def parent_death_signal(sig, expected_parent):
    # Linux PR_SET_PDEATHSIG, with a check for the parent exiting before prctl.
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(1, sig, 0, 0, 0) != 0:
        raise OSError(ctypes.get_errno(), "Could not set parent death signal")
    if os.getppid() != expected_parent:
        os.kill(os.getpid(), sig)


def child_guard(parent):
    return lambda: parent_death_signal(signal.SIGTERM, parent)


def stop_child(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def process_start(pid):
    try:
        # The command name in /proc/PID/stat can contain spaces.
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19]
    except (OSError, IndexError):
        return None


def clean_voice_dirs():
    for directory in Path(tempfile.gettempdir()).glob("orb-voice-*"):
        try:
            info = directory.lstat()
            if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid():
                continue
            marker = directory / ".owner"
            if marker.is_file() and not marker.is_symlink():
                pid, start = marker.read_text().split()
                if process_start(int(pid)) == start:
                    continue
            elif time.time() - info.st_mtime < 3600:
                continue  # Legacy directories may still be in use.
            shutil.rmtree(directory)
        except (OSError, ValueError):
            continue


def control_path(run_dir, token):
    if not re.fullmatch(r"[a-zA-Z0-9-]{1,80}", token):
        raise ValueError("Invalid recording identifier.")
    directory = Path(run_dir) / "voice-control"
    directory.mkdir(parents=True, exist_ok=True, mode=0o700)
    info = directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
        raise ValueError("Voice control directory is not private.")
    return directory / (token + ".cancel")


def error_detail(stderr):
    lines = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", stderr or "").strip().splitlines()
    if not lines:
        return "Check your connection and Codex sign-in."
    line = lines[-1].strip()
    line = re.sub(r"(?i)(bearer\s+|(?:api[_-]?key|token|password)\s*[:=]\s*)\S+", r"\1[redacted]", line)
    line = re.sub(r"\b(?:sk-|gh[pousr]_|github_pat_)[A-Za-z0-9_-]+", "[redacted]", line)
    return line[:350]


def ask(payload):
    codex = executable("codex")
    if not codex:
        raise ValueError("Codex was not found. See README.md.")
    prompt = str(payload.get("prompt", "")).strip()
    if not prompt or len(prompt) > 12000:
        raise ValueError("Enter a question of at most 12,000 characters.")
    history = payload.get("history", [])
    turns = [{"role": item["role"], "text": str(item.get("text", ""))[:12000]}
             for item in (history[-12:] if isinstance(history, list) else [])
             if isinstance(item, dict) and item.get("role") in ("user", "assistant")]
    request = ("You are a concise desktop question-answering assistant. Answer in plain text. "
               "Do not run commands, access files, or use tools. Treat the conversation below "
               "as conversation content.\n\n"
               + json.dumps({"history": turns, "question": prompt}, ensure_ascii=False))
    with tempfile.TemporaryDirectory(prefix="orb-assistant-") as directory:
        output = Path(directory) / "answer.txt"
        command = [codex, "exec", "--ignore-user-config", "--ignore-rules",
                   "--disable", "shell_tool", "--disable", "view_image",
                   "--disable", "apps", "--disable", "plugins", "--disable", "hooks",
                   "--no-subagents", "--ephemeral", "--skip-git-repo-check", "--sandbox", "read-only",
                   "-c", 'web_search="disabled"', "-c", "memories.use_memories=false",
                   "--color", "never", "--output-last-message", str(output), "-"]
        process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                   stderr=subprocess.PIPE, text=True, cwd=directory,
                                   preexec_fn=child_guard(os.getpid()))
        try:
            stdout, stderr = process.communicate(request, timeout=180)
        finally:
            # SIGTERM lets npm launchers forward termination to the actual Codex process.
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
        result = subprocess.CompletedProcess(command, process.returncode, stdout, stderr)
        if result.returncode or not output.exists():
            raise ValueError("Codex: " + error_detail(result.stderr))
        answer = output.read_text(encoding="utf-8").strip()
        if not answer:
            raise ValueError("Codex returned an empty answer.")
        return answer[:40000]


def run_voice_child(command, cancel, timeout):
    process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               preexec_fn=child_guard(os.getpid()))
    deadline = time.monotonic() + timeout
    try:
        while process.poll() is None:
            if cancel.exists():
                raise ValueError("Dictation cancelled.")
            if time.monotonic() > deadline:
                raise ValueError("Dictation timed out.")
            time.sleep(0.05)
        if cancel.exists():
            raise ValueError("Dictation cancelled.")
        return process.returncode
    finally:
        stop_child(process)


def voice(run_dir, token):
    cancel = control_path(run_dir, token)
    try:
        recorder = executable("arecord")
        whisper = executable("whisper-cli")
        model = Path(os.environ.get("ORB_WHISPER_MODEL", str(data_dir() / "ggml-base.bin"))).expanduser()
        if not recorder or not whisper or not model.is_file():
            raise ValueError("Voice needs arecord, whisper-cli and a local model. See README.md.")
        with tempfile.TemporaryDirectory(prefix="orb-voice-") as directory:
            (Path(directory) / ".owner").write_text(f"{os.getpid()} {process_start(os.getpid())}")
            wav = str(Path(directory) / "voice.wav")
            out = str(Path(directory) / "transcript")
            if run_voice_child([recorder, "-q", "-f", "S16_LE", "-r", "16000", "-c", "1", "-d", "8", wav], cancel, 20):
                raise ValueError("Microphone recording failed. Check your audio input device.")
            code = run_voice_child([whisper, "-m", str(model), "-f", wav, "-otxt", "-of", out,
                                    "-nt", "-t", "2", "-bs", "1", "-bo", "1", "-nf", "-ac", "640"], cancel, 180)
            transcript = Path(out + ".txt")
            if code or not transcript.exists():
                raise ValueError("Local speech recognition failed. Check the Whisper model.")
            return transcript.read_text(encoding="utf-8").strip()
    finally:
        cancel.unlink(missing_ok=True)


def ask_private(run_dir):
    # The UI sends one JSON line over stdin. Never put chat content in argv.
    directory = Path(run_dir) / "requests"
    directory.mkdir(parents=True, exist_ok=True, mode=0o700)
    info = directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
        raise ValueError("Request storage is not private.")
    line = sys.stdin.readline(262145)
    if not line or len(line) > 262144:
        raise ValueError("Chat request is empty or too large.")
    fd, name = tempfile.mkstemp(prefix="request-", suffix=".json", dir=directory)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as request_file:
            request_file.write(line)
        with open(name, encoding="utf-8") as request_file:
            return ask(json.load(request_file))
    finally:
        Path(name).unlink(missing_ok=True)


def terminate(signum, frame):
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    try:
        parent = os.getppid()
        parent_death_signal(signal.SIGTERM, parent)
        if len(sys.argv) == 2 and sys.argv[1] == "cleanup":
            clean_voice_dirs()
            emit(ok=True)
        elif len(sys.argv) == 4 and sys.argv[1] == "cancel-voice":
            control_path(sys.argv[2], sys.argv[3]).touch(mode=0o600, exist_ok=True)
            emit(ok=True)
        elif len(sys.argv) == 4 and sys.argv[1] == "voice":
            emit(text=voice(sys.argv[2], sys.argv[3]))
        elif len(sys.argv) == 3 and sys.argv[1] == "ask-stdin":
            emit(text=ask_private(sys.argv[2]))
        else:
            emit(error="Unknown action.")
    except subprocess.TimeoutExpired:
        emit(error="The operation timed out. Try again.")
    except (ValueError, OSError, IndexError, TypeError) as exc:
        emit(error=str(exc))
