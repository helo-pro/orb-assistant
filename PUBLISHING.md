# Publishing Orb Assistant

## Listing details

**Name**

Orb Assistant

**Plugin ID**

`akksh.orb-assistant`

**Category and tags**

Desktop assistant, AI, voice, productivity, Wayland

**Short description**

A Codex-powered desktop assistant with an animated Arctic aurora and optional local voice dictation.

**Full description**

Orb Assistant brings a compact AI chat interface to the Serpantinum desktop. Open the animated northern-lights orb from the bar or a compositor shortcut, then start typing to expand its glowing input pill. Answers appear in a conversation card with follow-up chat and a new-chat control.

Optional voice input records up to eight seconds and transcribes locally with whisper.cpp. Review the transcription before sending it to Codex. A guided setup screen checks Python, Codex sign-in, microphone tools, and the speech model. It can open a terminal for dependency installation and sign-in.

The plugin includes a bar module and an optional passive startup orb. Codex CLI and a signed-in account are required for answers. Voice requires `arecord`, `whisper-cli`, and a compatible local model.

**Permission explanation**

The `exec` permission runs local dependency checks, invokes Codex for questions, and runs the local microphone and transcription helpers when requested. Sign-in opens a terminal only after a user clicks an action. The setup guide displays instructions in the window and sign-in invokes the installed Codex CLI. The plugin does not download code or models. The plugin does not read credentials.

**Images**

- `preview.png` is the real screenshot for the Serpantinum marketplace listing.
- `cover.png` is a 1280 × 800 project cover for the repository and announcements.

## Submit

1. Review the MIT license and author metadata in `serpantinum-plugin.json`. Replace the contributor name with your preferred public author name if desired.
2. Put the contents of the plugin folder at the root of a public GitHub repository. Include the images, license, translations, and executable shell scripts.
3. From the repository root, run `serpantinum plugin validate .`. Test the plugin on a Serpantinum installation.
4. Open the [Serpantinum publishing guide](https://serpantinum.dev/plugins/publishing) and follow its submission form link. Supply the repository, optional commit hash, and the permission explanation above.
5. Wait for maintainer review. Validation alone does not publish or guarantee approval.

For updates, raise the manifest version and push the changes. Keep the plugin ID and repository address stable. See the publishing guide for review details.
