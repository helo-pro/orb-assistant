import QtQuick
import Quickshell.Io
import qs.sdk

PluginMain {
    id: root
    property var imagePaths: []
    readonly property string imagePath: imagePaths.length ? imagePaths[imagePaths.length - 1] : ""
    property bool imageBusy: false
    property bool returnToInput: false
    property bool capturePresentationPending: false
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
        const process = askProcess.createObject(root, {payload: JSON.stringify({prompt: prompt, history: previous, images: imagePaths})});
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
    function removeImage(path) {
        if (!path) return;
        imagePaths = imagePaths.filter(function(p) { return p !== path; });
        runHelper(["python3", plugin.path + "/bridge.py", "remove-image", plugin.runDir, path], function(code, out, err) {});
    }
    function clearImages() {
        const old = imagePaths.slice();
        for (let i = 0; i < old.length; ++i) removeImage(old[i]);
    }
    function imageResult(code, out) {
        imageBusy = false;
        let result;
        try { result = JSON.parse(out); } catch (e) { result = {error: "Image helper stopped unexpectedly."}; }
        const added = result.paths || (result.path ? [result.path] : []);
        if (added.length) {
            imagePaths = imagePaths.concat(added);
            status = "Ready";
            return true;
        }
        status = result.error || "Image attachment failed.";
        return false;
    }
    function importImages(paths) {
        if (imageBusy || busy || listening || !paths.length) return;
        if (imagePaths.length + paths.length > 8) { status = "Attach up to 8 images."; return; }
        imageBusy = true;
        const started = runHelper(["python3", plugin.path + "/bridge.py", "import-images", plugin.runDir, JSON.stringify(paths)],
            function(code, out, err) { root.imageResult(code, out); });
        if (!started) { imageBusy = false; status = "Enable Run commands to attach images."; }
    }
    function captureScreen() {
        if (imageBusy || busy || listening) return false;
        if (imagePaths.length >= 8) { status = "Attach up to 8 images."; return false; }
        imageBusy = true;
        const started = runHelper(["python3", plugin.path + "/bridge.py", "capture-image", plugin.runDir],
            function(code, out, err) {
                const attached = root.imageResult(code, out);
                if (!attached) { root.reopenAfterCapture(); return; }
                root.capturePresentationPending = true;
                try { plugin.windows.open("capture-wave"); }
                catch (e) { root.reopenAfterCapture(); }
            });
        if (!started) { imageBusy = false; status = "Enable Run commands to capture the screen."; }
        return started;
    }
    function reopenAfterCapture() {
        capturePresentationPending = false;
        returnToInput = true;
        plugin.windows.open("assistant");
    }

    Timer {
        interval: 4000
        running: root.capturePresentationPending
        onTriggered: root.reopenAfterCapture()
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
        clearImages();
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
        runHelper(["python3", plugin.path + "/bridge.py", "clean-images", plugin.runDir], function(code, out, err) {});
        checkDependencies();
    }
    onUnloading: cancelVoice()
}
