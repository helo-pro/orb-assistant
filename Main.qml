import QtQuick
import Quickshell.Io
import qs.sdk

PluginMain {
    id: root
    property bool busy: false
    property bool listening: false
    readonly property bool canRun: plugin ? plugin.permissions.has("exec") : false
    property var activeAsk: null
    property string pendingReveal: ""
    property bool voiceMode: false
    readonly property bool voiceCommandsEnabled: plugin ? plugin.setting("enableVoiceCommands", false) : false
    onCanRunChanged: {
        if (!canRun) {
            stopVoiceMode();
            if (activeAsk) { activeAsk.running = false; activeAsk = null; }
            if (busy) { busy = false; status = "Run commands permission was removed."; }
        }
    }
    function claimReveal(id) {
        if (!id || pendingReveal !== id) return false;
        pendingReveal = "";
        return true;
    }
    onVoiceCommandsEnabledChanged: { if (!voiceCommandsEnabled && voiceMode) stopVoiceMode(); }
    property bool voiceSpeaking: false
    property bool voiceCaptureTransition: false
    property real voiceLevel: 0
    property string voicePhase: "off"
    property string pendingUtterance: ""
    property string voiceFault: ""
    property string lastHeard: ""
    property var imagePaths: []
    readonly property string imagePath: imagePaths.length ? imagePaths[imagePaths.length - 1] : ""
    property bool imageBusy: false
    property bool returnToInput: false
    property bool capturePresentationPending: false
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
        activeAsk = process;
        process.running = true;
    }
    Component {
        id: askProcess
        Process {
            id: runningAsk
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
                if (root.activeAsk === runningAsk) {
                    root.activeAsk = null;
                    if (root.canRun) root.handleResult(askOutput.text, false, code, askErrors.text);
                }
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
        if (paths.length + imagePaths.length > 8) {
            status = "Attach up to 8 images per chat.";
            return;
        }
        imageBusy = true;
        const started = runHelper(["python3", plugin.path + "/bridge.py", "import-images", plugin.runDir, JSON.stringify(paths)],
            function(code, out, err) { root.imageResult(code, out); });
        if (!started) { imageBusy = false; status = "Enable Run commands to attach images."; }
    }
    function captureScreen() {
        if (imageBusy || busy || listening) return false;
        if (imagePaths.length >= 8) { status = "Attach up to 8 images per chat."; return false; }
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
        voiceCaptureTransition = false;
        returnToInput = true;
        plugin.windows.open("assistant");
        if (voiceMode) Qt.callLater(resumeVoiceMode);
    }

    Timer {
        interval: 4000
        running: root.capturePresentationPending
        onTriggered: root.reopenAfterCapture()
    }
    function startVoiceMode() {
        if (!voiceCommandsEnabled) return false;
        if (busy || listening || imageBusy || !plugin.permissions.has("exec")) return false;
        if (!voiceReady || !aiReady) {
            status = "Set up Codex and local voice first.";
            plugin.windows.open("setup");
            return false;
        }
        voiceMode = true;
        voiceFault = "";
        voicePhase = "listening";
        Qt.callLater(resumeVoiceMode);
        return true;
    }
    function resumeVoiceMode() {
        if (!canRun || !voiceMode || busy || imageBusy || capturePresentationPending || voiceCaptureTransition ||
            voiceProc.running || speechProc.running) return;
        pendingUtterance = "";
        voiceFault = "";
        voicePhase = "listening";
        voiceLevel = 0;
        voiceProc.running = true;
    }
    function stopVoiceMode() {
        voiceMode = false;
        voiceCaptureTransition = false;
        voiceSpeaking = false;
        voicePhase = "off";
        voiceLevel = 0;
        pendingUtterance = "";
        voiceProc.running = false;
        speechProc.running = false;
    }
    function captureVoiceScreen() {
        if (!voiceMode || busy || voiceSpeaking || imageBusy) return;
        voiceCaptureTransition = true;
        voiceProc.running = false;
        plugin.windows.close("assistant");
        if (!captureScreen()) {
            voiceCaptureTransition = false;
            plugin.windows.open("assistant");
            Qt.callLater(resumeVoiceMode);
        }
    }
    function voiceEvent(line) {
        let e;
        try { e = JSON.parse(line); } catch (error) { return; }
        if (e.event === "level") voiceLevel = Math.max(0, Math.min(1, e.level || 0));
        else if (e.event === "phase") voicePhase = e.phase;
        else if (e.event === "transcript") pendingUtterance = e.text || "";
        else if (e.event === "error") voiceFault = e.message || "Voice failed.";
    }
    function voiceTurnEnded(code) {
        if (!voiceMode || voiceCaptureTransition) return;
        voiceLevel = 0;
        if (voiceFault || code !== 0) {
            const reason = voiceFault || "Microphone helper stopped unexpectedly.";
            stopVoiceMode();
            status = reason;
            return;
        }
        const text = pendingUtterance.trim();
        pendingUtterance = "";
        if (!text) { Qt.callLater(resumeVoiceMode); return; }
        lastHeard = text;
        const command = text.toLowerCase().replace(/[^a-z ]/g, " ").replace(/\s+/g, " ").trim();
        if (/^(stop listening|stop voice mode|exit voice mode)$/.test(command)) {
            stopVoiceMode();
        } else if (/^(take|capture|make) (a )?(screen ?shot|screen capture)$/.test(command)) {
            voiceCaptureTransition = true;
            plugin.windows.close("assistant");
            if (!captureScreen()) {
                voiceCaptureTransition = false;
                Qt.callLater(resumeVoiceMode);
            }
        } else {
            voicePhase = "thinking";
            ask(text);
        }
    }
    function speakReply(text) {
        if (!canRun || !voiceMode) return;
        if (!plugin.setting("speakReplies", true) || !doctor.speaker || !text) {
            voicePhase = "listening";
            Qt.callLater(resumeVoiceMode);
            return;
        }
        voiceFault = "";
        voiceSpeaking = true;
        voicePhase = "speaking";
        speechProc.reply = text.slice(0, 16000);
        speechProc.running = true;
    }

    Process {
        id: voiceProc
        command: ["python3", plugin.path + "/voice-session.py", "listen"]
        stdout: SplitParser { onRead: data => root.voiceEvent(data) }
        onExited: (code) => Qt.callLater(function() { root.voiceTurnEnded(code); })
    }
    Process {
        id: speechProc
        property string reply: ""
        command: ["python3", plugin.path + "/voice-session.py", "speak", reply]
        stdout: SplitParser { onRead: data => root.voiceEvent(data) }
        onExited: (code) => {
            root.voiceSpeaking = false;
            root.voiceLevel = 0;
            if (root.voiceMode) {
                if (code !== 0 && root.voiceFault) root.status = root.voiceFault;
                root.voiceFault = "";
                Qt.callLater(root.resumeVoiceMode);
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
        pendingReveal = "";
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
            if (result.error) {
                status = result.error;
                if (voiceMode) { voicePhase = "listening"; Qt.callLater(resumeVoiceMode); }
            } else {
                const id = String(Date.now()) + "-" + Math.random().toString(36).slice(2);
                pendingReveal = id;
                messages = messages.concat([{role: "assistant", text: result.text || "", id: id}]);
                status = "Ready";
                        if (voiceMode) speakReply(result.text || "");
            }
        }
    }
    Ipc {
        function startVoice(): bool {
            if (!root.startVoiceMode()) return false;
            plugin.windows.open("assistant");
            return true;
        }
        function stopVoice(): bool {
            root.stopVoiceMode();
            return true;
        }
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
    onUnloading: { stopVoiceMode(); cancelVoice(); }
}
