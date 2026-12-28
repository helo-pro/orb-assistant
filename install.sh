#!/usr/bin/env bash
set -euo pipefail

PLUGIN_ID=akksh.orb-assistant
WHISPER_COMMIT=c331e9ca30b539cb5104150cabd654b6d6cd011c
MODEL_SHA=60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe
MODEL_URL=https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
SOURCE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant"
DEST="$DATA/plugin"
MODEL="$DATA/ggml-base.bin"
DRY=0 YES=0 REPLACE=0 DEPS_ONLY=0
JOBS="${ORB_BUILD_JOBS:-2}"

usage() {
    cat <<'HELP'
Usage: bash install.sh [--dry-run] [--yes] [--replace]

  --dry-run   Show the plan without downloading or changing anything.
  --yes       Skip the installer's confirmation. System sudo prompts may remain.
  --replace   Replace an existing linked copy of this plugin. Its source is kept.
  --dependencies-only  Set up dependencies without registering a plugin copy.

Run as your desktop user, without sudo. ORB_BUILD_JOBS controls build parallelism.
HELP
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
have() { command -v "$1" >/dev/null 2>&1; }
step() { printf '\n==> %s\n' "$*"; }
run() { printf '  '; printf '%q ' "$@"; printf '\n'; "$@"; }

export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
[[ "$(uname -s)" == Linux ]] || die "This installer requires Linux."
[[ "$JOBS" =~ ^([1-9]|1[0-6])$ ]] || die "ORB_BUILD_JOBS must be between 1 and 16."
[[ "$DATA" == /* ]] || die "XDG_DATA_HOME must be an absolute path."
for file in serpantinum-plugin.json Assistant.qml BarOrb.qml GlowBorder.qml IconGlyph.qml Main.qml OrbVisual.qml bridge.py README.md install.sh Setup.qml IdleOrb.qml doctor.sh setup-action.sh LICENSE preview.png cover.png PUBLISHING.md i18n/en.json; do
    [[ -f "$SOURCE/$file" ]] || die "Missing $file. Extract the complete plugin ZIP first."
done

# Check the existing registration without changing it.
LINKED=0 OLD_LINK=0 OLD_PATH=""
check_registration() {
    LINKED=0 OLD_LINK=0 OLD_PATH=""
    if have serpantinum && info="$(serpantinum plugin info "$PLUGIN_ID" 2>/dev/null)"; then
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

VOICE_BUILD=0
if ! have whisper-cli && [[ ! -x "$DATA/bin/whisper-cli" ]]; then VOICE_BUILD=1; fi
NEED_MODEL=1
if [[ -f "$MODEL" ]] && have sha256sum && printf '%s  %s\n' "$MODEL_SHA" "$MODEL" | sha256sum -c --status; then
    NEED_MODEL=0
fi
needed=(python3 git curl arecord sha256sum install)
if (( VOICE_BUILD )); then needed+=(cmake cc c++ make); fi
MISSING=0
for tool in "${needed[@]}"; do have "$tool" || { printf 'Missing tool: %s\n' "$tool"; MISSING=1; }; done
SHELL_MISSING=0 CODEX_MISSING=0
have serpantinum || SHELL_MISSING=1
if (( DEPS_ONLY )); then SHELL_MISSING=0; fi
have codex || [[ -x "$HOME/.local/bin/codex" || -x "$HOME/bin/codex" ]] || CODEX_MISSING=1

ID_OS="" LIKE=""
if [[ -r /etc/os-release ]]; then
    # Standard distribution identification file.
    . /etc/os-release
    ID_OS="${ID:-}" LIKE="${ID_LIKE:-}"
fi
PM=""
case " $ID_OS $LIKE " in
    *" arch "*) PM=arch ;;
    *" fedora "*) PM=fedora ;;
    *" debian "*|*" ubuntu "*) PM=debian ;;
    *" void "*) PM=void ;;
    *" gentoo "*) PM=gentoo ;;
esac
if (( SHELL_MISSING )) && [[ "$PM" != arch && "$PM" != fedora && "$PM" != void && "$PM" != gentoo ]]; then
    die "Install Serpantinum using its supported method first (https://serpantinum.dev/installation), then rerun. Its automatic installer supports Arch, Fedora, Void and Gentoo families."
fi
if (( MISSING )) && [[ -z "$PM" ]]; then
    die "Install the missing tools with your distribution's package manager, then rerun."
fi

step "Installation plan"
printf 'Plugin destination: %s\n' "$DEST"
if (( DEPS_ONLY )); then printf 'Dependencies only; plugin registration is unchanged.\n'; elif (( LINKED )); then printf 'Keep existing link: %s\n' "$OLD_PATH"; else printf 'Copy plugin and link it in Serpantinum.\n'; fi
(( MISSING )) && printf 'Install missing system tools using the %s package manager (sudo may be needed).\n' "$PM"
(( SHELL_MISSING )) && printf 'Run the official Serpantinum installer. It may change desktop configuration and require sudo.\n'
(( CODEX_MISSING )) && printf 'Download and run the official Codex CLI installer.\n'
(( VOICE_BUILD )) && printf 'Build pinned whisper.cpp locally with %s job(s).\n' "$JOBS"
(( NEED_MODEL )) && printf 'Download the multilingual Whisper base model (about 142 MiB) and verify SHA-256.\n'
if (( DEPS_ONLY )); then printf 'Codex sign-in remains your choice.\n'; else printf 'Validate and register the plugin. Codex sign-in remains your choice.\n'; fi
if (( DRY )); then printf '\nDry run complete. No changes made.\n'; exit 0; fi
[[ "$EUID" != 0 ]] || die "Run as your normal desktop user, without sudo."
if (( ! YES )); then
    [[ -t 0 ]] || die "Use --yes for a non-interactive run."
    read -r -p 'Proceed with this installation? [y/N] ' reply
    [[ "$reply" == y || "$reply" == Y || "$reply" == yes ]] || { echo "Cancelled."; exit 0; }
fi

if (( MISSING )); then
    step "Install system dependencies"
    have sudo || die "sudo is needed to install system packages."
    case "$PM" in
        arch) run sudo pacman -S --needed --noconfirm base-devel git curl python alsa-utils coreutils cmake ;;
        fedora) run sudo dnf install -y gcc gcc-c++ make cmake git curl python3 alsa-utils coreutils ;;
        debian) run sudo apt-get update
                run sudo apt-get install -y build-essential cmake git curl python3 alsa-utils coreutils ;;
        void) run sudo xbps-install -Sy base-devel cmake git curl python3 alsa-utils coreutils ;;
        gentoo) run sudo emerge --ask=n --noreplace sys-devel/gcc sys-devel/make dev-build/cmake dev-vcs/git net-misc/curl dev-lang/python media-sound/alsa-utils sys-apps/coreutils ;;
    esac
    for tool in "${needed[@]}"; do have "$tool" || die "$tool is still missing."; done
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/orb-install.XXXXXX")"
STAGE=""
cleanup() {
    [[ -z "$STAGE" ]] || python3 -c 'import shutil,sys; shutil.rmtree(sys.argv[1],ignore_errors=True)' "$STAGE"
    python3 -c 'import shutil,sys; shutil.rmtree(sys.argv[1],ignore_errors=True)' "$TMP"
}
trap cleanup EXIT
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"

if (( SHELL_MISSING )); then
    step "Install Serpantinum"
    run curl --proto '=https' --tlsv1.2 -fL --retry 3 https://install.serpantinum.dev -o "$TMP/serpantinum-install.sh"
    run bash "$TMP/serpantinum-install.sh"
    have serpantinum || die "Serpantinum is installed but not on PATH. Open a new terminal and rerun."
fi
if (( CODEX_MISSING )); then
    step "Install Codex CLI"
    run curl --proto '=https' --tlsv1.2 -fL --retry 3 https://chatgpt.com/codex/install.sh -o "$TMP/codex-install.sh"
    run sh "$TMP/codex-install.sh"
fi
have codex || die "Codex is not on PATH. Open a new terminal and rerun."
if (( ! DEPS_ONLY )); then check_registration; fi

mkdir -p "$DATA/bin"
if (( VOICE_BUILD )); then
    step "Build whisper.cpp"
    run git init -q "$TMP/whisper"
    run git -C "$TMP/whisper" remote add origin https://github.com/ggml-org/whisper.cpp.git
    run git -C "$TMP/whisper" fetch --depth 1 origin "$WHISPER_COMMIT"
    run git -C "$TMP/whisper" checkout --detach FETCH_HEAD
    run cmake -S "$TMP/whisper" -B "$TMP/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON
    run cmake --build "$TMP/build" --config Release --target whisper-cli -j "$JOBS"
    run install -m 755 "$TMP/build/bin/whisper-cli" "$DATA/bin/whisper-cli"
fi
if (( NEED_MODEL )); then
    step "Download and verify speech model"
    run curl --proto '=https' --tlsv1.2 -fL --retry 3 "$MODEL_URL" -o "$TMP/ggml-base.bin"
    printf '%s  %s\n' "$MODEL_SHA" "$TMP/ggml-base.bin" | sha256sum -c -
    if [[ -e "$MODEL" ]]; then
        mv -- "$MODEL" "$MODEL.backup.$(date +%Y%m%d%H%M%S).$$"
    fi
    run install -m 644 "$TMP/ggml-base.bin" "$MODEL"
fi
command -v codex > "$DATA/codex-path"
if have whisper-cli; then command -v whisper-cli > "$DATA/whisper-path"
else printf '%s\n' "$DATA/bin/whisper-cli" > "$DATA/whisper-path"; fi

if (( DEPS_ONLY )); then
    step "Dependencies ready"
    echo "Run codex to sign in if needed, then check again in Orb Assistant."
    exit 0
fi

step "Install and register the plugin"
if (( ! LINKED )); then
    if [[ "$SOURCE" != "$(readlink -m -- "$DEST")" ]]; then
        STAGE="$(mktemp -d "$DATA/.plugin.XXXXXX")"
        mkdir -p "$STAGE/i18n"
        for file in serpantinum-plugin.json Assistant.qml BarOrb.qml GlowBorder.qml IconGlyph.qml Main.qml OrbVisual.qml bridge.py README.md install.sh Setup.qml IdleOrb.qml doctor.sh setup-action.sh LICENSE preview.png cover.png PUBLISHING.md i18n/en.json; do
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
echo "Sign in to Codex by running: codex"
echo "Open Orb Assistant with: serpantinum plugin window $PLUGIN_ID assistant toggle"
echo "Add a compositor shortcut using the examples in README.md."
