#!/usr/bin/env bash
set -euo pipefail
PLUGIN_ID=akksh.orb-assistant
SOURCE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant"
DEST="$DATA/plugin"
DRY=0 REPLACE=0 DEPS_ONLY=0 YES=0
usage() {
    echo "Usage: bash install.sh [--dry-run] [--yes] [--replace] [--dependencies-only]"
    echo "Registers a local copy. Install prerequisites separately; see README.md."
}
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY=1 ;;
        --yes) YES=1 ;;
        --replace) REPLACE=1 ;;
        --dependencies-only) DEPS_ONLY=1 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }
run() { printf '  '; printf '%q ' "$@"; printf '\n'; "$@"; }
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
[[ "$DATA" == /* ]] || die "XDG_DATA_HOME must be absolute."
if (( DEPS_ONLY )); then
    echo "Install Python 3 and Codex CLI using their official installation instructions."
    echo "Sign in with codex login. For optional voice, install arecord and whisper-cli"
    echo "and provide a compatible model. See README.md for the setup guide."
    exit 0
fi
[[ "$EUID" != 0 || "$DRY" == 1 ]] || die "Run as your normal desktop user."
for file in serpantinum-plugin.json Assistant.qml CaptureWave.qml CaptureWave.frag CaptureWave.frag.qsb voice-session.py BarOrb.qml GlowBorder.qml IconGlyph.qml Main.qml OrbVisual.qml bridge.py README.md install.sh Setup.qml IdleOrb.qml doctor.sh setup-action.sh LICENSE preview.png cover.png PUBLISHING.md i18n/en.json; do
    [[ -f "$SOURCE/$file" ]] || die "Missing $file. Extract the complete plugin first."
done
command -v serpantinum >/dev/null || die "Install Serpantinum first."
# Check the existing registration without changing it.
LINKED=0 OLD_LINK=0 OLD_PATH=""
check_registration() {
    LINKED=0 OLD_LINK=0 OLD_PATH=""
    if info="$(serpantinum plugin info "$PLUGIN_ID" 2>/dev/null)"; then
        if ! grep -q '^Source: link$' <<<"$info"; then
            die "$PLUGIN_ID is already installed as a managed plugin. Remove it in Serpantinum first if you want a local installation."
        fi
        OLD_LINK=1
        OLD_PATH="$(sed -n 's/^Directory: //p' <<<"$info")"
        OLD_PATH="$(readlink -f -- "$OLD_PATH")"
        if [[ "$OLD_PATH" == "$SOURCE" || "$OLD_PATH" == "$(readlink -m -- "$DEST")" ]]; then
            if (( ! REPLACE )); then LINKED=1; fi
        elif (( ! REPLACE )); then
            die "$PLUGIN_ID is linked to $OLD_PATH. Use --replace to switch to this copy."
        fi
    fi
}
if (( ! DEPS_ONLY )); then check_registration; fi


step "Local installation plan"
echo "Plugin destination: $DEST"
echo "No software or models will be downloaded."
if (( DRY )); then echo "Dry run complete."; exit 0; fi
if (( ! YES )); then
    [[ -t 0 ]] || die "Use --yes for a non-interactive run."
    read -r -p 'Proceed with local registration? [y/N] ' reply
    [[ "$reply" == y || "$reply" == Y || "$reply" == yes ]] || exit 0
fi
mkdir -p "$DATA"
STAGE=""
cleanup() {
    if [[ -n "$STAGE" && -d "$STAGE" ]]; then rm -rf -- "$STAGE"; fi
}
trap cleanup EXIT
step "Install and register the plugin"
if (( ! LINKED )); then
    if [[ "$SOURCE" != "$(readlink -m -- "$DEST")" ]]; then
        STAGE="$(mktemp -d "$DATA/.plugin.XXXXXX")"
        mkdir -p "$STAGE/i18n"
        for file in serpantinum-plugin.json Assistant.qml CaptureWave.qml CaptureWave.frag CaptureWave.frag.qsb voice-session.py BarOrb.qml GlowBorder.qml IconGlyph.qml Main.qml OrbVisual.qml bridge.py README.md install.sh Setup.qml IdleOrb.qml doctor.sh setup-action.sh LICENSE preview.png cover.png PUBLISHING.md i18n/en.json; do
            install -m 644 "$SOURCE/$file" "$STAGE/$file"
        done
        chmod 755 "$STAGE/install.sh" "$STAGE/doctor.sh" "$STAGE/setup-action.sh"
    fi
    if [[ -n "$STAGE" ]]; then run serpantinum plugin validate "$STAGE"; fi
    BACKUP=""
    if (( OLD_LINK )); then run serpantinum plugin unlink "$PLUGIN_ID"; fi
    if [[ -n "$STAGE" ]]; then
        if [[ -e "$DEST" ]]; then
            BACKUP="$DEST.backup.$(date +%Y%m%d%H%M%S).$$"
            run mv -- "$DEST" "$BACKUP"
        fi
        run mv -- "$STAGE" "$DEST"
        STAGE=""
    fi
    if ! serpantinum plugin link "$DEST"; then
        echo "Plugin linking failed." >&2
        if [[ -n "$BACKUP" ]]; then
            mv -- "$DEST" "$DEST.failed.$$"
            mv -- "$BACKUP" "$DEST"
        fi
        if (( OLD_LINK )) && [[ -d "$OLD_PATH" ]]; then
            serpantinum plugin link "$OLD_PATH" || true
        fi
        exit 1
    fi
else
    run serpantinum plugin validate "$OLD_PATH"
fi
step "Done"
echo "Install and sign in to Codex separately if needed: codex login"
echo "Open Orb Assistant with: serpantinum plugin window $PLUGIN_ID assistant toggle"
echo "Add a compositor shortcut using the examples in README.md."
