import QtQuick
import Quickshell
import qs.sdk

PluginWindow {
    id: root
    property var state: plugin ? plugin.main : null
    layer: "overlay"
    keyboardFocus: true
    implicitWidth: plugin.s(640)
    implicitHeight: plugin.s(616)

    function launch(action) {
        if (!state || !plugin.permissions.has("exec")) return;
        const terminal = state.doctor.terminal || "";
        const args = {
            "foot": ["foot"], "kitty": ["kitty"], "alacritty": ["alacritty", "-e"],
            "wezterm": ["wezterm", "start", "--"], "gnome-terminal": ["gnome-terminal", "--"],
            "konsole": ["konsole", "-e"], "x-terminal-emulator": ["x-terminal-emulator", "-e"],
            "xterm": ["xterm", "-e"]
        };
        if (args[terminal]) {
            Quickshell.execDetached(args[terminal].concat(["bash", plugin.path + "/setup-action.sh", action]));
        }
    }
    function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    PluginCard {
        anchors.fill: parent
        baseColor: plugin.theme.base
        Column {
            anchors.fill: parent
            anchors.margins: plugin.s(22)
            spacing: plugin.s(12)

            Item {
                width: parent.width
                height: plugin.s(54)
                OrbVisual {
                    id: emblem
                    width: plugin.s(58)
                    height: width
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    animated: false
                }
                Column {
                    anchors.left: emblem.right
                    anchors.leftMargin: plugin.s(10)
                    anchors.verticalCenter: parent.verticalCenter
                    PluginText { text: plugin.t("uiOrbAssistantSetup", "Orb Assistant setup"); font.pixelSize: plugin.s(20); font.bold: true }
                    PluginText { text: plugin.t("uiCheckTheToolsUsedByYourAssistant", "Check the tools used by your assistant."); opacity: 0.8 }
                }
                PluginButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: plugin.t("uiClose", "Close")
                    onClicked: root.close()
                }
            }
            Repeater {
                model: [
                    {label: plugin.t("uiPython3", "Python 3"), key: "python"},
                    {label: plugin.t("uiCodexCLI", "Codex CLI"), key: "codex"},
                    {label: plugin.t("uiCodexSignIn", "Codex sign-in"), key: "signedIn"},
                    {label: plugin.t("uiMicrophoneRecorder", "Microphone recorder"), key: "recorder"},
                    {label: plugin.t("uiWhisperCLI", "Whisper CLI"), key: "whisper"},
                    {label: plugin.t("uiLocalSpeechModel", "Local speech model"), key: "model"}
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: plugin.s(32)
                    radius: plugin.s(8)
                    color: plugin.theme.surface0
                    PluginText {
                        anchors.left: parent.left
                        anchors.leftMargin: plugin.s(10)
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                    }
                    PluginText {
                        anchors.right: parent.right
                        anchors.rightMargin: plugin.s(10)
                        anchors.verticalCenter: parent.verticalCenter
                        text: !root.state || root.state.checking ? plugin.t("uiChecking", "Checking…") :
                              !root.state.checked ? plugin.t("uiUnavailable", "Unavailable") :
                              root.state.doctor[modelData.key] ? plugin.t("uiReady", "Ready") : plugin.t("uiMissing", "Missing")
                        font.bold: true
                    }
                }
            }
            PluginText {
                width: parent.width
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                text: root.state && root.state.setupError ? root.state.setupError :
                      "Install tools in a terminal, sign in to Codex, then check again. Voice is optional."
            }
            Row {
                spacing: plugin.s(8)
                PluginButton {
                    text: plugin.t("uiInstallTools", "Install tools")
                    enabled: root.state && root.state.doctor.terminal && plugin.permissions.has("exec")
                    onClicked: root.launch("install")
                }
                PluginButton {
                    text: plugin.t("uiSignIn", "Sign in")
                    enabled: root.state && root.state.doctor.codex && root.state.doctor.terminal && plugin.permissions.has("exec")
                    onClicked: root.launch("signin")
                }
                PluginButton {
                    text: plugin.t("uiCheckAgain", "Check again")
                    enabled: root.state && !root.state.checking
                    onClicked: root.state.checkDependencies()
                }
                PluginButton {
                    text: plugin.t("uiOpenAssistant", "Open assistant")
                    enabled: root.state && root.state.aiReady
                    onClicked: { root.close(); plugin.windows.open("assistant"); }
                }
            }
            PluginText {
                width: parent.width
                wrapMode: Text.WordWrap
                visible: !root.state || !root.state.doctor.terminal
                text: plugin.t("uiIfNoTerminalWasDetectedRunThisCommandManuallyThenRunCodexLogin", "If no terminal was detected, run this command manually, then run codex login.")
            }
            Rectangle {
                width: parent.width
                height: plugin.s(42)
                visible: !root.state || !root.state.doctor.terminal
                radius: plugin.s(8)
                color: plugin.theme.surface0
                TextInput {
                    anchors.fill: parent
                    anchors.margins: plugin.s(10)
                    text: "bash " + root.shellQuote(plugin.path + "/install.sh") + " --dependencies-only"
                    color: plugin.theme.text
                    font.pixelSize: plugin.s(12)
                    verticalAlignment: TextInput.AlignVCenter
                    readOnly: true
                    selectByMouse: true
                    clip: true
                }
            }
            PluginText { text: plugin.t("uiShortcutCommand", "Shortcut command"); font.bold: true }
            Rectangle {
                width: parent.width
                height: plugin.s(36)
                radius: plugin.s(8)
                color: plugin.theme.surface0
                TextInput {
                    anchors.fill: parent
                    anchors.margins: plugin.s(10)
                    text: plugin.t("uiSerpantinumPluginWindowAkkshOrbAssistantAssistantToggle", "serpantinum plugin window akksh.orb-assistant assistant toggle")
                    color: plugin.theme.text
                    font.pixelSize: plugin.s(12)
                    verticalAlignment: TextInput.AlignVCenter
                    readOnly: true
                    selectByMouse: true
                    clip: true
                }
            }
            PluginText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: plugin.t("uiRightClickTheBarOrbToReopenSetupEnableStartupInPluginSettingsIfDesired", "Right-click the bar orb to reopen setup. Enable startup in plugin settings if desired.")
                opacity: 0.8
            }
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.close() }
}
