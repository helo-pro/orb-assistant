#!/usr/bin/env python3
"""One local spoken turn or local speech playback for Orb Assistant."""
import array
from collections import deque
import json
import math
import os
from pathlib import Path
import selectors
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import wave

# Reuse the bridge's Linux child-process lifetime and tool lookup helpers.
sys.dont_write_bytecode = True
from bridge import child_guard, executable, parent_death_signal, stop_child, terminate


def event(kind, **values):
    print(json.dumps({"event": kind, **values}, ensure_ascii=False), flush=True)


def rms(data):
    samples = array.array("h")
    samples.frombytes(data[:len(data) - len(data) % 2])
    if sys.byteorder != "little":
        samples.byteswap()
    return math.sqrt(sum(x * x for x in samples) / max(1, len(samples)))


def listen():
    recorder, whisper = executable("arecord"), executable("whisper-cli")
    model = Path(os.environ.get("ORB_WHISPER_MODEL", str(
        Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) /
        "orb-assistant/ggml-base.bin"))).expanduser()
    if not recorder or not whisper or not model.is_file():
        raise ValueError("Voice needs arecord, whisper-cli and a local Whisper model.")
    with tempfile.TemporaryDirectory(prefix="orb-voice-") as td:
        # Mark live directories so startup cleanup leaves them alone.
        from bridge import process_start
        (Path(td) / ".owner").write_text(f"{os.getpid()} {process_start(os.getpid())}")
        recorder_process = subprocess.Popen(
            [recorder, "-q", "-t", "raw", "-f", "S16_LE", "-r", "16000", "-c", "1"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            preexec_fn=child_guard(os.getpid()))
        selector = selectors.DefaultSelector()
        selector.register(recorder_process.stdout, selectors.EVENT_READ)
        preroll = deque(maxlen=10)
        chunks = []
        noise = 110.0
        consecutive = 0
        quiet = 0.0
        speech = False
        started = time.monotonic()
        last_level = 0.0
        try:
            event("phase", phase="listening")
            while time.monotonic() - started < 35:
                if not selector.select(timeout=0.5):
                    if recorder_process.poll() is not None:
                        raise ValueError("Microphone capture failed. Check the input device.")
                    continue
                data = os.read(recorder_process.stdout.fileno(), 2048)
                if not data:
                    raise ValueError("Microphone capture stopped. Check the input device.")
                level = rms(data)
                now = time.monotonic()
                if now - last_level >= 0.10:
                    event("level", level=min(1.0, level / 4500.0))
                    last_level = now
                threshold = max(330.0, min(2400.0, noise * 2.8))
                seconds = len(data) / 32000
                if not speech:
                    preroll.append(data)
                    consecutive = consecutive + 1 if level > threshold else 0
                    if level < threshold:
                        noise = noise * 0.97 + level * 0.03
                    if consecutive >= 3:
                        speech = True
                        chunks.extend(preroll)
                        quiet = 0.0
                else:
                    chunks.append(data)
                    quiet = quiet + seconds if level < threshold * 0.75 else 0.0
                    if quiet >= 0.9 or sum(map(len, chunks)) >= 16 * 32000:
                        break
        finally:
            selector.close()
            stop_child(recorder_process)
            recorder_process.stdout.close()
        if not speech or not chunks:
            event("empty")
            return
        wav = Path(td) / "voice.wav"
        with wave.open(str(wav), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(16000)
            out.writeframes(b"".join(chunks))
        event("phase", phase="transcribing")
        prefix = Path(td) / "transcript"
        result = subprocess.run(
            [whisper, "-m", str(model), "-f", str(wav), "-otxt", "-of", str(prefix),
             "-nt", "-t", "2", "-bs", "1", "-bo", "1", "-nf", "-ac", "640"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180,
            preexec_fn=child_guard(os.getpid()))
        transcript = Path(str(prefix) + ".txt")
        if result.returncode or not transcript.exists():
            raise ValueError("Local transcription failed. Check the Whisper model.")
        text = transcript.read_text(encoding="utf-8").strip()
        if text:
            event("transcript", text=text)
        else:
            event("empty")


def speak(text):
    speaker = shutil.which("espeak-ng") or shutil.which("espeak")
    player = shutil.which("aplay")
    if not speaker or not player:
        raise ValueError("Install espeak-ng and aplay for spoken replies.")
    with tempfile.TemporaryDirectory(prefix="orb-speech-") as td:
        wav = Path(td) / "reply.wav"
        result = subprocess.run([speaker, "-w", str(wav), "--stdin"], input=text[:16000],
                                text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                timeout=60, preexec_fn=child_guard(os.getpid()))
        if result.returncode or not wav.exists():
            raise ValueError("Speech synthesis failed.")
        with wave.open(str(wav), "rb") as audio:
            rate = audio.getframerate()
            width = audio.getsampwidth()
            channels = audio.getnchannels()
            if width != 2:
                raise ValueError("Unsupported speech audio format.")
            playback = subprocess.Popen([player, "-q", str(wav)], stdout=subprocess.DEVNULL,
                                        stderr=subprocess.DEVNULL, preexec_fn=child_guard(os.getpid()))
            try:
                event("phase", phase="speaking")
                while playback.poll() is None:
                    data = audio.readframes(max(1, int(rate * 0.08)))
                    event("level", level=min(1.0, rms(data) / 5000.0) if data else 0)
                    time.sleep(0.08)
                if playback.returncode:
                    raise ValueError("Audio playback failed.")
            finally:
                stop_child(playback)
        event("done")


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    try:
        parent_death_signal(signal.SIGTERM, os.getppid())
        if len(sys.argv) == 2 and sys.argv[1] == "listen":
            listen()
        elif len(sys.argv) == 3 and sys.argv[1] == "speak":
            speak(sys.argv[2])
        else:
            raise ValueError("Unknown voice action.")
    except (ValueError, OSError, subprocess.SubprocessError, wave.Error) as exc:
        event("error", message=str(exc))
        sys.exit(1)
