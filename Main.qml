import QtQuick
import Quickshell.Io
import qs.sdk

PluginMain {
    id: root
    property bool busy: false
    property bool listening: false
    property string voiceToken: ""
    property bool voiceCancelled: false
    property bool checking: false
    property bool checked: false
    property string status: "Ready"
    property string draft: ""
    property var messages: []
    property var doctor: ({})
    property string setupError: ""
    property bool startupPending: true
    readonly property bool aiReady: doctor.python === true && doctor.codex === true && doctor.codexSupported === true && doctor.signedIn === true
    readonly property bool voiceReady: doctor.recorder === true && doctor.whisper === true && doctor.model === true
    readonly property bool allReady: checked && aiReady && voiceReady

    function runHelper(args, callback) {
        if (!plugin || !plugin.permissions.has("exec")) {
            callback(-1, "", "Enable Run commands in Serpantinum plugin permissions.");
            return false;
        }
        return plugin.exec(args, callback);
    }

    function checkDependencies() {
        if (checking) return;
        checking = true;
        setupError = "";
        const started = runHelper(["bash", plugin.path + "/doctor.sh"], function(code, out, err) {
            checking = false;
            try {
                if (code !== 0) throw new Error(err || "Dependency check failed.");
                doctor = JSON.parse(out);
                checked = true;
            } catch (e) {
                checked = false;
                doctor = ({});
                setupError = String(e.message || e);
            }
            if (startupPending) {
                startupPending = false;
                if (!allReady && !plugin.setting("setupSeen", false)) {
                    plugin.setSetting("setupSeen", true);
                    plugin.windows.open("setup");
                } else if (aiReady && plugin.setting("startupOrb", false)) {
                    plugin.windows.open("idle-orb");
                }
            }
        });
        if (!started) {
            checking = false;
            checked = false;
            setupError = "Enable Run commands in Settings → Plugins → Orb Assistant.";
            if (startupPending) {
                startupPending = false;
                if (!plugin.setting("setupSeen", false)) {
                    plugin.setSetting("setupSeen", true);
                    plugin.windows.open("setup");
                }
            }
        }
    }

    function ask(value) {
        let prompt = value.trim();
        if (!prompt || busy || listening) return;
        if (!aiReady) {
            status = "Set up Codex to ask a question.";
            plugin.windows.open("setup");
            return;
        }
        let previous = messages.slice(-6).map(function(m) { return {role: m.role, text: m.text.slice(0, 2500)}; });
        messages = messages.concat([{role: "user", text: prompt}]);
        draft = "";
        busy = true;
        status = "Thinking…";
        if (!plugin.permissions.has("exec")) {
            busy = false;
            status = "Enable Run commands in plugin permissions.";
            return;
        }
        const process = askProcess.createObject(root, {payload: JSON.stringify({prompt: prompt, history: previous})});
        if (!process) {
            busy = false;
            status = "Could not start Codex.";
            return;
        }
        process.running = true;
    }
    Component {
        id: askProcess
        Process {
            property string payload: ""
            command: ["python3", plugin.path + "/bridge.py", "ask-stdin", plugin.runDir]
            stdinEnabled: true
            stdout: StdioCollector { id: askOutput }
            stderr: StdioCollector { id: askErrors }
            onStarted: {
                write(payload + "\n");
                payload = "";
            }
            onExited: (code) => {
                root.handleResult(askOutput.text, false, code, askErrors.text);
                destroy();
            }
        }
    }
    function startVoice() {
        if (busy || listening) return;
        if (!voiceReady) {
            status = "Set up local voice first.";
            plugin.windows.open("setup");
            return;
        }
        listening = true;
        status = "Recording and transcribing…";
        voiceToken = String(Date.now()) + "-" + Math.random().toString(36).slice(2);
        voiceCancelled = false;
        const started = runHelper(["python3", plugin.path + "/bridge.py", "voice", plugin.runDir, voiceToken],
            function(code, out, err) {
                if (root.voiceCancelled) {
                    root.listening = false;
                    root.status = "Ready";
                    root.voiceToken = "";
                } else {
                    root.handleResult(out, true, code, err);
                    root.voiceToken = "";
                }
            });
        if (!started) { listening = false; voiceToken = ""; status = "Enable Run commands in plugin permissions."; }
    }
    function cancelVoice() {
        if (!listening || !voiceToken) return;
        voiceCancelled = true;
        runHelper(["python3", plugin.path + "/bridge.py", "cancel-voice", plugin.runDir, voiceToken],
            function(code, out, err) {});

    }
    function reset() {
        if (busy || listening) return;
        messages = [];
        draft = "";
        status = "Ready";
    }
    function handleResult(raw, voice, code, err) {
        let result;
        try { result = JSON.parse(raw); }
        catch (e) { result = {error: code === -1 ? "Run commands permission or a required program is missing." : "The helper stopped unexpectedly."}; }
        if (voice) {
            listening = false;
            if (result.error) status = result.error;
            else { if (result.text) draft = (draft ? draft + " " : "") + result.text; status = result.text ? "Review your dictation, then send." : "No speech detected."; }
        } else {
            busy = false;
            if (result.error) status = result.error;
            else {
                messages = messages.concat([{role: "assistant", text: result.text || ""}]);
                status = "Ready";
            }
        }
    }
    Ipc {
        function askQuestion(prompt: string) { root.ask(prompt) }
        function currentStatus(): string { return root.status }
        function resetChat() { root.reset() }
        function openSetup() { plugin.windows.open("setup") }
        function checkSetup() { root.checkDependencies() }
    }
    onLoaded: {
        runHelper(["python3", plugin.path + "/bridge.py", "cleanup"], function(code, out, err) {});
        checkDependencies();
    }
    onUnloading: cancelVoice()
}
