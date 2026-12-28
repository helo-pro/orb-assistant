#!/usr/bin/env bash
# Run only in a terminal explicitly opened by the user.
set -u
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
data="${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant"
result=0
case "${1:-}" in
    install)
        echo "Install Python 3 and Codex CLI using your system or the official instructions."
        echo "Run codex login after installing Codex."
        echo "For optional voice, install arecord and whisper-cli and provide a local model."
        echo "See the Requirements and Voice input sections of: $dir/README.md"
        ;;
    signin)
        codex="$(command -v codex 2>/dev/null || true)"
        if [[ -z "$codex" && -r "$data/codex-path" ]]; then IFS= read -r codex < "$data/codex-path" || true; fi
        if [[ -n "$codex" && -x "$codex" ]]; then "$codex" login || result=$?
        else echo "Install Codex first."; result=1; fi ;;
    *) echo "Unknown setup action."; result=2 ;;
esac
printf '\nFinished with status %s. Return to Orb Assistant and press Check again.\n' "$result"
read -r -p "Press Enter to close this terminal. " _ || true
exit "$result"
