#!/usr/bin/env bash
# Read-only checks. Never print authentication output or credentials.
set -u
data="${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant"
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
find_tool() {
    local name="$1" saved="$2" candidate
    candidate="$(command -v "$name" 2>/dev/null || true)"
    if [[ -n "$candidate" ]]; then printf '%s' "$candidate"; return; fi
    if [[ -r "$data/$saved" ]]; then
        IFS= read -r candidate < "$data/$saved" || true
        if [[ "$candidate" == /* && -x "$candidate" ]]; then printf '%s' "$candidate"; return; fi
    fi
    if [[ "$name" == whisper-cli && -x "$data/bin/whisper-cli" ]]; then printf '%s' "$data/bin/whisper-cli"; fi
}
codex="$(find_tool codex codex-path)"
whisper="$(find_tool whisper-cli whisper-path)"
has_codex=false codex_supported=false signed_in=false recorder=false has_whisper=false model=false python=false speaker=false terminal=""
if [[ -n "$codex" ]]; then
    has_codex=true
    version="$(timeout 10 "$codex" --version 2>/dev/null || true)"
    if [[ "$version" =~ ([0-9]+)\.([0-9]+)\.([0-9]+) ]]; then
        major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]}
        if (( major > 0 || minor >= 179 )); then codex_supported=true; fi
    fi
fi
if [[ -n "$codex" ]] && command -v timeout >/dev/null 2>&1; then
    if timeout 10 "$codex" login status >/dev/null 2>&1; then signed_in=true; fi
fi
if { command -v espeak-ng >/dev/null 2>&1 || command -v espeak >/dev/null 2>&1; } && command -v aplay >/dev/null 2>&1; then speaker=true; fi
command -v python3 >/dev/null 2>&1 && python=true
command -v arecord >/dev/null 2>&1 && recorder=true
[[ -n "$whisper" ]] && has_whisper=true
[[ -s "${ORB_WHISPER_MODEL:-$data/ggml-base.bin}" ]] && model=true
for app in foot kitty alacritty wezterm gnome-terminal konsole x-terminal-emulator xterm; do
    if command -v "$app" >/dev/null 2>&1; then terminal="$app"; break; fi
done
printf '{"python":%s,"codex":%s,"codexSupported":%s,"signedIn":%s,"recorder":%s,"whisper":%s,"model":%s,"speaker":%s,"terminal":"%s"}\n' \
    "$python" "$has_codex" "$codex_supported" "$signed_in" "$recorder" "$has_whisper" "$model" "$speaker" "$terminal"
