# Orb Assistant

![Orb Assistant cover](preview.png)

An aurora-inspired desktop assistant for Serpantinum on Linux. Ask Codex questions, attach images, or capture your screen and ask about it from the glowing input pill.

## Features

- Animated aurora orb and configurable rainbow input border
- Text chat and follow-up questions
- Multiple PNG, JPEG or WebP attachments, with removable thumbnails
- Wayland screen capture with a rainbow ripple and thumbnail animation
- Optional local microphone dictation using whisper.cpp
- First-run setup checks, a bar module, and an optional startup orb

Hands-free voice commands are disabled. Dictation starts only when you click the microphone, and you can edit the transcript before sending.

## Requirements

| Component | Purpose |
| --- | --- |
| Serpantinum 2.8 or newer | Runs the plugin |
| Bash and Python 3 | Local checks and bridge |
| Codex CLI 0.179 or newer | Chat and image questions |
| `grim` | Optional Wayland screen capture |
| `arecord`, `whisper-cli` and a compatible Whisper model | Optional local dictation |

Install prerequisites using your system package manager or their official instructions. The plugin does not download or install software. Codex requires an account with access and may have usage limits.

## Install

1. Find **Orb Assistant** in **Settings → Plugins** in Serpantinum.
2. Review the **Run commands** permission and install the plugin.
3. Open the setup window. Choose **Setup guide** for prerequisite instructions.
4. Choose **Sign in** to run Codex login, then choose **Check again**.
5. When ready, choose **Open assistant**.

For a local checkout, run

```bash
serpantinum plugin validate .
serpantinum plugin link .
serpantinum plugin window akksh.orb-assistant assistant toggle
```

Serpantinum may ask you to confirm installation of a plugin outside the marketplace.

## Ask a question

Click the bar orb or open the assistant with the command above. Click the orb or start typing, then press **Enter** or click the send arrow. The result card supports follow-ups. Use the plus button to start a new chat and **Escape** to close the assistant.

### Images and screenshots

Click the **paperclip** to select images or the **camera** to capture the screen. Screen capture requires `grim` and a compatible Wayland compositor. It captures all outputs. The screenshot appears as a thumbnail after the ripple animation. Attach up to eight images, each at most 20 MiB. Scroll the thumbnail row to see more and use the close button to remove an attachment.

Review the thumbnails before sending. Attachments remain available for follow-ups until removed or the chat is reset. Original files are left unchanged.

### Dictation

Install `arecord`, `whisper-cli` and a compatible model to enable the microphone button. The default model path is `${XDG_DATA_HOME:-$HOME/.local/share}/orb-assistant/ggml-base.bin`. Set `ORB_WHISPER_MODEL` in the environment that starts Serpantinum to use another model. Click the microphone to record up to eight seconds, then review the transcript before sending.

### Settings and shortcuts

In **Settings → Plugins → Orb Assistant**, toggle the rainbow typing border or startup orb. Right-click the bar orb to reopen setup. The startup orb is passive until clicked.

Bind this command to a free compositor shortcut

```bash
serpantinum plugin window akksh.orb-assistant assistant toggle
```

For example, Niri supports

```kdl
Mod+Shift+A { spawn "serpantinum" "plugin" "window" "akksh.orb-assistant" "assistant" "toggle"; }
```

For Hyprland Lua configuration

```lua
hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("serpantinum plugin window akksh.orb-assistant assistant toggle"))
```

## Privacy and permissions

**Run commands** lets the plugin check dependencies, invoke Codex, capture the screen on request, and record and transcribe dictation on request. The sign-in button opens a terminal after a click.

Sending a question sends the question, recent chat history and attached images to OpenAI through Codex. The bridge ignores custom Codex providers and models. Account limits and billing may apply. Codex runs in an ephemeral read-only session with shell, image-viewing tools, apps, plugins, hooks and web search disabled. Images explicitly attached by the user are supplied as prompt inputs.

Questions travel to the bridge over stdin. Image copies are stored in the plugin's private runtime directory and removed when detached, on a new chat, or at the next plugin load. Codex manages authentication. The plugin does not read credentials.

## Troubleshooting

- If setup reports missing tools, install them and choose **Check again**.
- If Codex is signed out, run `codex login` in a terminal.
- If capture fails, check that `grim` works in your Wayland session.
- If an image question fails, check that your Codex account and model support image input.
- If the bar orb is missing, add the **Orb Assistant** bar module in Serpantinum settings.

## License

MIT. See [LICENSE](LICENSE). Third-party tools and models retain their own licenses.
