import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import QtQuick.Dialogs as Dialogs
import qs.sdk

PluginWindow {
    id: root
    property var state: plugin ? plugin.main : null
    property string stage: "orb"
    property bool initialized: false
    property bool closing: false
    layer: "overlay"
    anchors.bottom: true
    // Keep the layer-shell geometry stable when switching from input to result.
    anchors.top: true
    anchors.left: true
    anchors.right: true
    margins.bottom: 0
    implicitWidth: plugin.s(800)
    implicitHeight: plugin.s(640)
    mask: Region { item: root.stage === "result" || filePicker.visible ? surface : backdrop }
    WlrLayershell.keyboardFocus: filePicker.visible ? WlrKeyboardFocus.None :
                                root.stage === "result" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive

    // Dismiss on other monitors before a click can move keyboard focus elsewhere.
    Variants {
        model: root.stage === "result" || filePicker.visible ? [] : Quickshell.screens.filter(s => s !== root.screen)
        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusiveZone: 0
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            MouseArea {
                anchors.fill: parent
                onClicked: root.closeAssistant()
            }
        }
    }

    function openInput() {
        if (state && editor.text !== state.draft) editor.text = state.draft;
        stage = "input";
        Qt.callLater(function() { editor.forceActiveFocus(); });
    }
    function send() {
        if (!state || state.busy || state.listening || !editor.text.trim()) return;
        const prompt = editor.text;
        stage = "result";
        state.ask(prompt);
    }
    function newChat() {
        if (!state || state.busy || state.listening) return;
        state.reset();
        editor.text = "";
        stage = "orb";
        Qt.callLater(function() { editor.forceActiveFocus(); });
    }
    function closeAssistant() {
        if (closing) return;
        closing = true;
        if (state) { state.cancelVoice(); state.stopVoiceMode(); }
        enterMotion.stop();
        exitMotion.start();
    }

    ParallelAnimation {
        id: enterMotion
        NumberAnimation { target: surface; property: "opacity"; from: 0; to: 1; duration: 230; easing.type: Easing.OutCubic }
        NumberAnimation { target: surfaceOffset; property: "y"; from: plugin.s(12); to: 0; duration: 280; easing.type: Easing.OutCubic }
    }
    ParallelAnimation {
        id: exitMotion
        NumberAnimation { target: surface; property: "opacity"; to: 0; duration: 170; easing.type: Easing.InCubic }
        NumberAnimation { target: surfaceOffset; property: "y"; to: plugin.s(10); duration: 190; easing.type: Easing.InCubic }
        onFinished: root.close()
    }

    Connections {
        target: root.state
        function onDraftChanged() {
            if (root.state && editor.text !== root.state.draft) editor.text = root.state.draft;
        }
        function onBusyChanged() {
            if (root.state && root.state.busy && !root.state.voiceMode) root.stage = "result";
        }
        function onListeningChanged() {
            if (root.state && !root.state.listening && root.state.draft) root.openInput();
        }
        function onVoiceModeChanged() {
            if (root.state && root.state.voiceMode) { root.stage = "voice"; return; }
            if (root.state && !root.state.voiceMode && root.stage === "voice") {
                if (root.state.messages.length) root.stage = "result";
                else root.openInput();
            }
        }
    }

    MouseArea {
        id: backdrop
        anchors.fill: parent
        enabled: root.stage !== "result"
        onClicked: root.closeAssistant()
    }

    Item {
        id: surface
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.stage === "input" ? plugin.s(6) : plugin.s(24)
        width: root.stage === "orb" ? plugin.s(126) : root.stage === "input" ? plugin.s(680) : plugin.s(680)
        height: root.stage === "orb" ? plugin.s(110) : root.stage === "voice" ? plugin.s(root.state && root.state.imagePath ? 300 : 230) :
                root.stage === "input" ? plugin.s(root.state && root.state.imagePath ? 236 : 176) : plugin.s(560)
        clip: false
        opacity: 0
        transform: Translate { id: surfaceOffset; y: 0 }
        MouseArea {
            anchors.fill: parent
            enabled: root.stage !== "result"
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "orb"
            OrbVisual { anchors.centerIn: parent; width: plugin.s(108); height: width }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openInput()
            }
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "input"
            PluginCard {
                id: statusCard
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                width: Math.min(parent.width - plugin.s(24), statusText.implicitWidth + plugin.s(24))
                height: plugin.s(30)
                radius: plugin.s(15)
                baseColor: plugin.theme.base
                visible: !!(root.state && (root.state.listening || root.state.status !== "Ready"))
                PluginText {
                    id: statusText
                    anchors.centerIn: parent
                    text: root.state && root.state.listening ? plugin.t("uiRecording", "Recording…") :
                          root.state ? root.state.status : ""
                    textFormat: Text.PlainText
                    font.pixelSize: plugin.s(12)
                }
            }
            PluginCard {
                id: pill
                anchors.bottom: parent.bottom
                anchors.bottomMargin: plugin.s(48)
                anchors.horizontalCenter: parent.horizontalCenter
                width: plugin.s(560)
                height: root.state && root.state.imagePath ? plugin.s(142) : plugin.s(70)
                radius: root.state && root.state.imagePath ? plugin.s(28) : height / 2
                baseColor: plugin.theme.base
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                ListView {
                    id: imageList
                    anchors.top: parent.top
                    anchors.topMargin: plugin.s(8)
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(18)
                    anchors.right: parent.right
                    anchors.rightMargin: plugin.s(18)
                    height: plugin.s(58)
                    orientation: ListView.Horizontal
                    spacing: plugin.s(8)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    visible: root.state && root.state.imagePaths.length > 0
                    model: root.state ? root.state.imagePaths : []
                    onCountChanged: Qt.callLater(function() { if (imageList.count) imageList.positionViewAtEnd(); })
                    delegate: Rectangle {
                        id: thumbnail
                        required property string modelData
                        required property int index
                        width: plugin.s(94)
                        height: plugin.s(56)
                        radius: plugin.s(10)
                        color: plugin.theme.surface1

                        Image {
                            id: thumbnailSource
                            anchors.fill: parent
                            anchors.margins: plugin.s(2)
                            source: "file://" + encodeURIComponent(thumbnail.modelData).replace(/%2F/g, "/")
                            fillMode: Image.PreserveAspectCrop
                            cache: false
                            visible: false
                        }
                        Rectangle {
                            id: thumbnailMask
                            anchors.fill: thumbnailSource
                            radius: plugin.s(8)
                            color: "white"
                            visible: false
                            layer.enabled: true
                        }
                        MultiEffect {
                            anchors.fill: thumbnailSource
                            source: thumbnailSource
                            maskEnabled: true
                            maskSource: thumbnailMask
                        }
                        PluginIconButton {
                            cornerRadius: size / 2
                            anchors.top: parent.top
                            anchors.right: parent.right
                            size: plugin.s(20)
                            iconFontSize: plugin.s(10)
                            icon: "\uf00d"
                            Accessible.name: plugin.t("uiRemoveImage", "Remove image") + " " + (thumbnail.index + 1)
                            onClicked: if (root.state) root.state.removeImage(thumbnail.modelData)
                        }
                    }
                }
                Item {
                    id: inputControls
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: plugin.s(70)
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: plugin.s(8)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: plugin.s(3)
                        PluginIconButton {
                            cornerRadius: size / 2
                            icon: "\uf130"
                            visible: root.state && root.state.voiceCommandsEnabled
                            enabled: root.state && !root.state.busy && !root.state.listening && !root.state.imageBusy
                            Accessible.name: plugin.t("uiVoiceMode", "Voice mode")
                            onClicked: { if (root.state.startVoiceMode()) root.stage = "voice"; }
                        }
                        PluginIconButton {
                            cornerRadius: size / 2
                            icon: "\uf030"
                            enabled: root.state && !root.state.busy && !root.state.listening && !root.state.imageBusy
                            Accessible.name: plugin.t("uiCaptureScreen", "Capture screen")
                            onClicked: {
                                if (root.state.captureScreen()) root.closeAssistant();
                            }
                        }
                        PluginIconButton {
                            cornerRadius: size / 2
                            icon: "\uf0c6"
                            enabled: root.state && !root.state.busy && !root.state.listening && !root.state.imageBusy
                            Accessible.name: plugin.t("uiAttachImage", "Attach image")
                            onClicked: filePicker.open()
                        }
                    }
                    PluginIconButton {
                            cornerRadius: size / 2
                        anchors.right: parent.right
                        anchors.rightMargin: plugin.s(14)
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "\uf062"
                        enabled: editor.text.trim().length > 0 && root.state && !root.state.busy && !root.state.listening
                        Accessible.name: plugin.t("uiSend", "Send")
                        onClicked: root.send()
                    }
                }
            }
            GlowBorder {
                anchors.fill: pill
                anchors.margins: -plugin.s(48)
                z: -1
                outset: plugin.s(44)
                inset: plugin.s(4)
                unit: plugin.s(18) / 18
                cornerRadius: root.state && root.state.imagePath ? pill.radius : -1
                active: plugin.setting("rainbowInput", true)
                moving: root.stage === "input"
            }
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "voice"
            PluginCard {
                anchors.fill: parent
                anchors.margins: plugin.s(2)
                radius: plugin.s(28)
                baseColor: plugin.theme.base
            }
            OrbVisual {
                id: voiceOrb
                anchors.top: parent.top
                anchors.topMargin: plugin.s(4)
                anchors.horizontalCenter: parent.horizontalCenter
                width: plugin.s(140)
                height: width
                animated: true
                reactive: true
                audioLevel: root.state ? root.state.voiceLevel : 0
            }
            PluginText {
                id: voiceLabel
                anchors.top: voiceOrb.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                text: !root.state ? "" : root.state.voicePhase === "speaking" ? plugin.t("uiSpeaking", "Speaking…") :
                      root.state.voicePhase === "transcribing" ? plugin.t("uiTranscribing", "Transcribing…") :
                      root.state.voicePhase === "thinking" ? plugin.t("uiThinking", "Thinking…") :
                      plugin.t("uiListening", "Listening…")
                font.bold: true
            }
            PluginText {
                id: voiceHint
                anchors.top: voiceLabel.bottom
                anchors.topMargin: plugin.s(4)
                anchors.horizontalCenter: parent.horizontalCenter
                text: plugin.t("uiVoiceHint", "Say “take a screenshot” or ask a question.")
                font.pixelSize: plugin.s(12)
            }
            Row {
                anchors.top: voiceHint.bottom
                anchors.topMargin: plugin.s(10)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: plugin.s(8)
                PluginButton {
                    text: plugin.t("uiStopVoice", "Stop voice")
                    onClicked: { root.state.stopVoiceMode(); root.openInput(); }
                }
                PluginButton {
                    text: plugin.t("uiShowChat", "Show chat")
                    onClicked: {
                        root.state.stopVoiceMode();
                        if (root.state.messages.length) root.stage = "result";
                        else root.openInput();
                    }
                }
            }
            PluginCard {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: plugin.s(18)
                anchors.horizontalCenter: parent.horizontalCenter
                width: plugin.s(560)
                height: plugin.s(70)
                radius: height / 2
                baseColor: plugin.theme.surface0
                visible: root.state && !!root.state.imagePath
                Image {
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(18)
                    anchors.verticalCenter: parent.verticalCenter
                    width: plugin.s(94)
                    height: plugin.s(56)
                    fillMode: Image.PreserveAspectFit
                    source: root.state && root.state.imagePath
                            ? "file://" + encodeURIComponent(root.state.imagePath).replace(/%2F/g, "/") : ""
                }
                PluginText {
                    anchors.centerIn: parent
                    text: plugin.t("uiImagesAttached", "Images attached") + " · " + (root.state ? root.state.imagePaths.length : 0)
                }
            }
        }

        Item {
            id: results
            anchors.fill: parent
            visible: root.stage === "result"
            transform: Translate { id: resultOffset; y: 0 }
            onVisibleChanged: if (visible) resultEnter.restart()
            ParallelAnimation {
                id: resultEnter
                NumberAnimation { target: results; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
                NumberAnimation { target: resultOffset; property: "y"; from: plugin.s(10); to: 0; duration: 280; easing.type: Easing.OutCubic }
            }
            PluginCard {
                id: answerCard
                x: plugin.s(60)
                y: plugin.s(48)
                width: plugin.s(560)
                height: parent.height - plugin.s(192)
                radius: plugin.s(36)
                baseColor: plugin.theme.base
                clip: true
                OrbVisual {
                    id: smallOrb
                    x: plugin.s(16)
                    y: plugin.s(10)
                    width: plugin.s(48)
                    height: width
                    animated: !!(root.state && root.state.busy)
                }
                PluginText {
                    anchors.left: smallOrb.right
                    anchors.leftMargin: plugin.s(8)
                    anchors.verticalCenter: smallOrb.verticalCenter
                    text: root.state && root.state.busy ? plugin.t("uiThinking", "Thinking…") : plugin.t("uiOrbAssistant", "Orb Assistant")
                    font.pixelSize: plugin.s(18)
                    font.bold: true
                }
                PluginIconButton {
                            cornerRadius: size / 2
                    id: closeButton
                    anchors.right: parent.right
                    anchors.rightMargin: plugin.s(16)
                    y: plugin.s(14)
                    icon: "\uf00d"
                    Accessible.name: plugin.t("uiClose", "Close")
                    onClicked: root.closeAssistant()
                }
                PluginIconButton {
                            cornerRadius: size / 2
                    anchors.right: closeButton.left
                    anchors.rightMargin: plugin.s(8)
                    y: plugin.s(14)
                    icon: "\uf067"
                    enabled: root.state && !root.state.busy && !root.state.listening
                    Accessible.name: plugin.t("uiNewChat", "New chat")
                    onClicked: root.newChat()
                }
                Flickable {
                    id: feed
                    anchors.fill: parent
                    anchors.topMargin: plugin.s(72)
                    anchors.bottomMargin: plugin.s(20)
                    anchors.leftMargin: plugin.s(24)
                    anchors.rightMargin: plugin.s(24)
                    contentWidth: width
                    contentHeight: feedColumn.height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    Column {
                        id: feedColumn
                        width: feed.width
                        spacing: plugin.s(16)
                        Repeater {
                            model: root.state ? root.state.messages : []
                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: feed.width
                                height: modelData.role === "user" ? promptBubble.height : answerBody.height
                                Component.onCompleted: {
                                    if (modelData.role === "user" && root.state && root.state.busy &&
                                        index === root.state.messages.length - 1) Qt.callLater(function() {
                                        if (!feed) return;
                                        feed.contentY = Math.max(0, feed.contentHeight - feed.height);
                                    });
                                }
                                PluginCard {
                                    id: promptBubble
                                    visible: modelData.role === "user"
                                    anchors.right: parent.right
                                    width: Math.min(parent.width * 0.84, promptText.implicitWidth + plugin.s(28))
                                    height: promptText.height + plugin.s(20)
                                    radius: plugin.s(18)
                                    baseColor: plugin.theme.surface2
                                    transform: Translate {
                                        id: promptOffset
                                        y: 0
                                    }
                                    ParallelAnimation {
                                        id: promptEnter
                                        NumberAnimation {
                                            target: promptBubble
                                            property: "opacity"
                                            from: 0; to: 1
                                            duration: 360
                                            easing.type: Easing.OutCubic
                                        }
                                        NumberAnimation {
                                            target: promptOffset
                                            property: "y"
                                            from: plugin.s(16); to: 0
                                            duration: 420
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Component.onCompleted: {
                                        if (modelData.role === "user" && root.state &&
                                            root.state.busy && index === root.state.messages.length - 1)
                                            promptEnter.start();
                                    }
                                    Text {
                                        id: promptText
                                        x: plugin.s(14)
                                        y: plugin.s(10)
                                        width: promptBubble.width - plugin.s(28)
                                        text: modelData.role === "user" ? modelData.text : ""
                                        textFormat: Text.PlainText
                                        wrapMode: Text.Wrap
                                        font.family: plugin.theme.fontFamily
                                        font.pixelSize: plugin.s(15)
                                        color: plugin.theme.text
                                    }
                                }
                                AnswerText {
                                    id: answerBody
                                    visible: modelData.role === "assistant"
                                    width: parent.width
                                    answer: modelData.role === "assistant" ? modelData.text : ""
                                    linkTint: plugin.theme.blue
                                    onLinkRequested: url => plugin.openUrl(url)
                                    Component.onCompleted: {
                                        const fresh = modelData.role === "assistant" && root.state && root.state.claimReveal(modelData.id);
                                        beginReveal(!!fresh);
                                        if (fresh) Qt.callLater(function() {
                                            if (!feed || !parent) return;
                                            feed.contentY = Math.max(0, Math.min(feed.contentHeight - feed.height, parent.y));
                                        });
                                    }
                                    font.family: plugin.theme.fontFamily
                                    font.pixelSize: plugin.s(15)
                                    color: plugin.theme.text
                                }
                            }
                        }
                        Item {
                            width: parent.width
                            height: visible ? plugin.s(48) : 0
                            visible: !!(root.state && root.state.busy)
                            Item {
                                id: thinkingLabel
                                x: plugin.s(8)
                                anchors.verticalCenter: parent.verticalCenter
                                width: plugin.s(100)
                                height: plugin.s(28)
                                PluginText {
                                    anchors.centerIn: parent
                                    text: plugin.t("uiThinking", "Thinking…")
                                }
                            }
                            GlowBorder {
                                anchors.fill: thinkingLabel
                                anchors.margins: -plugin.s(14)
                                z: -1
                                outset: plugin.s(12)
                                inset: plugin.s(2)
                                cornerRadius: plugin.s(14)
                                active: plugin.setting("rainbowInput", true)
                                moving: !!(root.state && root.state.busy)
                                thinking: true
                            }
                        }
                        PluginText {
                            width: parent.width
                            visible: !!(root.state && !root.state.busy && root.state.status !== "Ready")
                            textFormat: Text.PlainText
                            text: root.state ? root.state.status : ""
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
            GlowBorder {
                anchors.fill: answerCard
                anchors.margins: -plugin.s(48)
                z: -1
                outset: plugin.s(44)
                inset: plugin.s(4)
                unit: plugin.s(1)
                cornerRadius: plugin.s(36)
                active: plugin.setting("rainbowInput", true)
                moving: !!(root.state && root.state.busy)
                thinking: !!(root.state && root.state.busy)
            }
            PluginCard {
                id: followPill
                x: plugin.s(60)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: plugin.s(48)
                width: plugin.s(560)
                height: plugin.s(68)
                radius: height / 2
                baseColor: plugin.theme.base
                PluginIconButton {
                            cornerRadius: size / 2
                    anchors.right: parent.right
                    anchors.rightMargin: plugin.s(14)
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "\uf062"
                    enabled: root.state && !root.state.busy && editor.text.trim().length > 0
                    Accessible.name: plugin.t("uiSend", "Send")
                    onClicked: root.send()
                }
                PluginIconButton {
                            cornerRadius: size / 2
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(10)
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "\uf030"
                    enabled: root.state && !root.state.busy && !root.state.imageBusy && !root.state.listening
                    Accessible.name: plugin.t("uiCaptureScreen", "Capture screen")
                    onClicked: if (root.state.captureScreen()) root.closeAssistant()
                }
                PluginIconButton {
                            cornerRadius: size / 2
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(54)
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "\uf0c6"
                    enabled: root.state && !root.state.busy
                    Accessible.name: plugin.t("uiAttachImage", "Attach image")
                    onClicked: filePicker.open()
                }
            }
            PluginText {
                anchors.left: followPill.left
                anchors.bottom: followPill.top
                anchors.bottomMargin: plugin.s(2)
                visible: root.state && root.state.imagePaths.length > 0
                text: plugin.t("uiImagesAttached", "Images attached") + " · " + (root.state ? root.state.imagePaths.length : 0)
                font.pixelSize: plugin.s(11)
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.openInput()
                }
            }
            GlowBorder {
                anchors.fill: followPill
                anchors.margins: -plugin.s(48)
                z: -1
                outset: plugin.s(44)
                inset: plugin.s(4)
                unit: plugin.s(18) / 18
                active: plugin.setting("rainbowInput", true)
                moving: !!(root.state && root.state.busy)
                thinking: !!(root.state && root.state.busy)
            }

        }

        TextInput {
            id: editor
            z: 5
            x: root.stage === "result" ? plugin.s(164) : root.stage === "input" ? (surface.width - plugin.s(560)) / 2 + plugin.s(root.state && root.state.voiceCommandsEnabled ? 120 : 80) : 0
            y: root.stage === "result" ? surface.height - plugin.s(116) + (plugin.s(68) - height) / 2 : root.stage === "input" ? surface.height - plugin.s(48 + 70) + (plugin.s(70) - height) / 2 : 0
            width: root.stage === "result" ? plugin.s(392) : root.stage === "input" ? plugin.s(root.state && root.state.voiceCommandsEnabled ? 374 : 414) : 1
            height: plugin.s(28)
            opacity: root.stage === "input" || root.stage === "result" ? 1 : 0
            clip: true
            color: plugin.theme.text
            selectionColor: plugin.theme.mauve
            font.family: plugin.theme.fontFamily
            font.pixelSize: plugin.s(16)
            verticalAlignment: TextInput.AlignVCenter
            selectByMouse: true
            readOnly: root.state && root.state.busy
            onTextChanged: {
                if (root.state && root.state.draft !== text) root.state.draft = text;
                if (text.length > 0 && root.stage === "orb") root.stage = "input";
            }
            onAccepted: root.send()
            PluginText {
                anchors.fill: parent
                text: plugin.t("uiAskAnything", "Ask anything…")
                color: plugin.theme.subtext0
                font: editor.font
                verticalAlignment: Text.AlignVCenter
                visible: (root.stage === "input" || root.stage === "result") && !editor.text
            }
        }
    }
    Dialogs.FileDialog {
        id: filePicker
        title: plugin.t("uiAttachImage", "Attach image")
        fileMode: Dialogs.FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            const paths = [];
            for (let i = 0; i < selectedFiles.length; ++i) {
                const url = selectedFiles[i].toString();
                if (url.startsWith("file:///")) paths.push(decodeURIComponent(url.slice(7)));
            }
            if (root.state) root.state.importImages(paths);
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.closeAssistant() }
    Component.onCompleted: {
        if (plugin.windows.isOpen("idle-orb")) plugin.windows.close("idle-orb");
        if (state && state.voiceMode) {
            state.returnToInput = false;
            stage = "voice";
        } else if (state && state.returnToInput) {
            state.returnToInput = false;
            openInput();
        } else if (state && (state.busy || state.messages.length > 0)) {
            stage = "result";
        } else {
            openInput();
        }
        enterMotion.start();
        Qt.callLater(function() { root.initialized = true; });
    }
    Component.onDestruction: {
        if (state) {
            state.cancelVoice();
            if (state.voiceMode && !state.voiceCaptureTransition) state.stopVoiceMode();
        }
    }
}
