# Orb Assistant

![Orb Assistant cover](cover.png)

**A Linux desktop assistant for Serpantinum with an animated Arctic aurora, Codex-powered chat, and optional local voice dictation.**

Open the orb, start typing, and watch it expand into a glowing input pill. Send a question to see the answer in a compact conversation card. Follow up in the same session or start a new chat.

## Features

- Animated northern lights, stars, and snowy mountains inside the orb
- An optional animated rainbow input border with a soft outward glow
- Text questions and follow-up conversation
- Optional microphone dictation through local whisper.cpp
- A first-run setup screen with dependency and sign-in checks
- A clickable bar module and an optional passive startup orb
- Compositor shortcut instructions for Hyprland and Niri

## Requirements

| Component | Purpose |
| --- | --- |
| Serpantinum 2.8 or newer | Runs the plugin and provides its desktop windows |
| Bash and Python 3 | Run local checks and the assistant bridge |
| Codex CLI 0.179 or newer | Generates answers through your signed-in Codex account |
| `arecord` | Records microphone input when dictation is requested |
| `whisper-cli` and a compatible model | Transcribe speech locally |

The last two rows are optional for text chat. Codex access and usage limits depend on your account. Install prerequisites separately using your system package manager or the tools’ official instructions. The plugin does not download or install software.

## Install from the marketplace

Once the plugin has been approved and listed:

1. Open **Settings → Plugins** in Serpantinum and find **Orb Assistant**.
2. Review the requested **Run commands** permission and install the plugin.
3. If tools are missing, the setup window opens on first run. Choose **Setup guide** to display prerequisite instructions in the setup window.
4. Choose **Sign in** to open Codex login. Complete the login in the terminal or browser.
5. Return to setup and choose **Check again**. When Codex is ready, choose **Open assistant**.

Voice is optional. If no supported terminal is detected, see the requirements above. The command shown in setup displays guidance. You can also run `codex login` in your terminal.

Install Python 3 and [Codex CLI](https://developers.openai.com/codex/cli/) before using chat. Install `arecord` (usually provided by alsa-utils) and [whisper.cpp](https://github.com/ggml-org/whisper.cpp) separately if you want voice input.

## Install from the ZIP or a checkout

Extract the complete package or open the repository root, then run

```bash
bash install.sh --dry-run
bash install.sh
```

Run as your normal desktop user. The script validates and links a local plugin copy. It does not install dependencies or download code.

Use `bash install.sh --dependencies-only` to display prerequisite guidance without registering a plugin copy. Use `bash install.sh --replace` to replace an existing linked development copy. The script leaves marketplace-managed installations alone. See `bash install.sh --help` for options.

## Open and use the assistant

Click the **Orb Assistant** bar module, or run

```bash
serpantinum plugin window akksh.orb-assistant assistant toggle
```

If the bar module is not visible, add it under **Settings → Bar → General**.

1. Start typing when the orb appears, or click the orb to expand the input pill.
2. Type a question and press **Enter** or click the send arrow.
3. Read the answer in the result card. Choose **Ask a follow-up** or start typing to continue.
4. Use the plus button for a new chat. Close the card or press **Escape** to dismiss it.

The conversation lives in memory while the plugin is loaded. New chat clears it. Reopening the panel during the same plugin session can retain the conversation.

### Voice input

Open the input pill and click the microphone. The plugin records up to eight seconds with `arecord`, then transcribes the audio using the local Whisper model. Review or edit the text before sending it. Transcription can take a minute or longer on a CPU.

The default model lives at `${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant/ggml-base.bin`. To use another compatible model, set `ORB_WHISPER_MODEL` in the environment that launches Serpantinum. The plugin finds `whisper-cli` on your PATH or at the local data directory’s `bin/whisper-cli`. Place a compatible model at the default path or set `ORB_WHISPER_MODEL`.

### Setup and startup

Right-click the bar orb to reopen setup. You can also run

```bash
serpantinum plugin window akksh.orb-assistant setup open
```

In **Settings → Plugins → Orb Assistant**, use **Animated rainbow typing border** to switch the glow on or off. It defaults to on and appears while the input contains text. With it off, the input uses the Serpantinum theme. The answer card always follows the theme.

The **Show orb when Serpantinum starts** switch is in **Settings → Plugins → Orb Assistant**. It defaults to off. The startup orb is passive until clicked and does not capture keyboard input.

### Keyboard shortcut

Bind the toggle command to a free key in your compositor. For a Hyprland Lua configuration

```lua
hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("serpantinum plugin window akksh.orb-assistant assistant toggle"))
```

For legacy Hyprland syntax

```ini
bind = SUPER SHIFT, A, exec, serpantinum plugin window akksh.orb-assistant assistant toggle
```

For Niri, merge this into the existing `binds` block

```kdl
Mod+Shift+A { spawn "serpantinum" "plugin" "window" "akksh.orb-assistant" "assistant" "toggle"; }
```

The plugin does not modify compositor keybindings. Choose another shortcut if this one is already in use.

## Privacy and permissions

The plugin requests **Run commands** to check local tools, invoke Codex, and record and transcribe speech when requested. The sign-in button opens a terminal only after a click. The setup guide displays instructions in the setup window. The plugin does not download software or models. Codex connects to its configured service to answer questions.

Sending a question sends it and recent conversation context to the default Codex service. The bridge ignores the user’s Codex configuration, including custom providers and models. Account limits and billing may apply. The bridge requests an ephemeral, read-only Codex session with web search disabled and asks the model to answer without tools. Codex manages its own authentication. The plugin does not read or log credentials.

Audio recording and transcription run locally. Temporary audio and transcript files are removed after processing or cancellation. Stale recording directories are cleaned up when the plugin loads. Microphone input is only started by clicking the microphone.

## Troubleshooting

| Issue | What to check |
| --- | --- |
| Setup cannot run checks | Enable **Run commands** in the plugin's permissions |
| Codex is missing or signed out | Run `codex login`, then `codex login status` and **Check again** |
| Codex cannot answer | Check account access and run `codex exec --skip-git-repo-check "Say hello"` in a terminal |
| Microphone fails | Check the input device with `arecord -l` |
| Voice is unavailable | Check `whisper-cli`, the model path, and setup status |
| Setup cannot find a terminal | Read the requirements in this README and install tools separately |
| Shortcut does nothing | Check the compositor binding and plugin ID |
| Plugin errors | Run `serpantinum plugin logs akksh.orb-assistant` |

## Project files

- `Main.qml` manages conversation state, setup checks, and permission-aware helper execution.
- `Assistant.qml`, `IdleOrb.qml`, and `BarOrb.qml` provide the assistant and entry points.
- `OrbVisual.qml` and `GlowBorder.qml` draw the aurora and input glow.
- `Setup.qml`, `doctor.sh`, and `setup-action.sh` provide guided setup.
- `bridge.py` invokes Codex and local speech recognition.
- `install.sh` registers a local development copy and displays prerequisite guidance.
- `preview.png` is the marketplace screenshot. `cover.png` is the project cover.
- `i18n/en.json` contains English interface strings.

## License

MIT. See [LICENSE](LICENSE). Codex, Serpantinum, whisper.cpp, and speech models retain their respective licenses and terms.
