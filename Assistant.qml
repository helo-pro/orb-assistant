import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs as Dialogs
import Quickshell
import Quickshell.Wayland
import qs.sdk

PluginWindow {
    id: root
    property var state: plugin ? plugin.main : null
    property string stage: "orb"
    layer: "overlay"
    anchors.bottom: true
    anchors.top: root.stage !== "result"
    anchors.left: root.stage !== "result"
    anchors.right: root.stage !== "result"
    margins.bottom: root.stage === "result" ? plugin.s(24) : 0
    implicitWidth: plugin.s(596)
    implicitHeight: plugin.s(430)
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
        Qt.callLater(function() { editor.forceActiveFocus(); });
    }
    function newChat() {
        if (!state || state.busy || state.listening) return;
        state.reset();
        editor.text = "";
        stage = "orb";
        Qt.callLater(function() { editor.forceActiveFocus(); });
    }
    function closeAssistant() {
        if (state) state.cancelVoice();
        root.close();
    }

    Connections {
        target: root.state
        function onDraftChanged() {
            if (root.state && editor.text !== root.state.draft) editor.text = root.state.draft;
        }
        function onBusyChanged() {
            if (root.state && root.state.busy) root.stage = "result";
        }
        function onListeningChanged() {
            if (root.state && !root.state.listening && root.state.draft) root.openInput();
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
        anchors.bottomMargin: root.stage === "input" ? plugin.s(6) : root.stage === "orb" ? plugin.s(24) : 0
        width: root.stage === "orb" ? plugin.s(126) : root.stage === "input" ? plugin.s(596) : plugin.s(560)
        height: root.stage === "orb" ? plugin.s(110) : root.stage === "input" ? plugin.s(root.state && root.state.imagePath ? 190 : 130) : plugin.s(420)
        clip: true
        // Consume clicks inside the orb/pill; the backdrop dismisses outside clicks.
        MouseArea {
            anchors.fill: parent
            enabled: root.stage !== "result"
        }
        // Let typing in the focused result card reopen the input immediately.
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
            const modifiers = Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier;
            if (root.stage !== "result" || !root.state || root.state.busy || root.state.listening ||
                (event.modifiers & modifiers) || !event.text || event.text.charCodeAt(0) < 32) return;
            root.stage = "input";
            editor.text = event.text;
            editor.cursorPosition = editor.text.length;
            Qt.callLater(function() { editor.forceActiveFocus(); });
            event.accepted = true;
        }
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }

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
                anchors.topMargin: 0
                width: Math.min(parent.width, plugin.s(520))
                height: statusLabel.implicitHeight + plugin.s(10)
                visible: statusLabel.text.length > 0
                baseColor: plugin.theme.base
                PluginText {
                    id: statusLabel
                    anchors.fill: parent
                    anchors.margins: plugin.s(5)
                    text: root.state && root.state.listening ? plugin.t("uiRecording", "Recording for up to 8 seconds…") :
                          root.state && root.state.status !== "Ready" ? root.state.status : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: plugin.s(12)
                }
            }
            PluginCard {
                id: pill
                anchors.bottom: parent.bottom
                anchors.bottomMargin: plugin.s(18)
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
                            icon: String.fromCharCode(0xf130)
                            enabled: root.state && !root.state.busy && !root.state.listening
                            Accessible.name: plugin.t("uiDictate", "Dictate")
                            onClicked: root.state.startVoice()
                        }
                        PluginIconButton {
                            icon: "\uf030"
                            enabled: root.state && !root.state.busy && !root.state.listening && !root.state.imageBusy
                            Accessible.name: plugin.t("uiCaptureScreen", "Capture screen")
                            onClicked: {
                                if (root.state.captureScreen()) root.closeAssistant();
                            }
                        }
                        PluginIconButton {
                            icon: "\uf0c6"
                            enabled: root.state && !root.state.busy && !root.state.listening && !root.state.imageBusy
                            Accessible.name: plugin.t("uiAttachImage", "Attach image")
                            onClicked: filePicker.open()
                        }
                    }
                    PluginIconButton {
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
                anchors.margins: -plugin.s(18)
                z: 2
                outset: plugin.s(18)
                inset: plugin.s(4)
                unit: plugin.s(18) / 18
                cornerRadius: root.state && root.state.imagePath ? pill.radius : -1
                active: plugin.setting("rainbowInput", true) && editor.text.length > 0
            }
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "result"
            PluginCard {
                anchors.fill: parent
                baseColor: plugin.theme.base
            }
            OrbVisual {
                id: smallOrb
                x: plugin.s(14)
                y: plugin.s(10)
                width: plugin.s(48)
                height: width
                animated: !!(root.state && root.state.busy)
            }
            PluginText {
                anchors.left: smallOrb.right
                anchors.leftMargin: plugin.s(6)
                anchors.verticalCenter: smallOrb.verticalCenter
                text: root.state && root.state.busy ? plugin.t("uiThinking", "Thinking…") : plugin.t("uiOrbAssistant", "Orb Assistant")
                font.pixelSize: plugin.s(18)
                font.bold: true
            }
            PluginIconButton {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: plugin.s(16)
                y: plugin.s(14)
                icon: "\uf00d"
                Accessible.name: plugin.t("uiClose", "Close")
                onClicked: root.closeAssistant()
            }
            PluginIconButton {
                anchors.right: closeButton.left
                anchors.rightMargin: plugin.s(8)
                y: plugin.s(14)
                icon: "\uf067"
                enabled: root.state && !root.state.busy && !root.state.listening
                Accessible.name: plugin.t("uiNewChat", "New chat")
                onClicked: root.newChat()
            }
            PluginCard {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: plugin.s(20)
                anchors.rightMargin: plugin.s(20)
                anchors.topMargin: plugin.s(68)
                anchors.bottom: followup.top
                anchors.bottomMargin: plugin.s(12)
                baseColor: plugin.theme.surface0
                clip: true
                Flickable {
                    id: feed
                    anchors.fill: parent
                    anchors.margins: plugin.s(14)
                    contentWidth: width
                    contentHeight: feedColumn.height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    Column {
                        id: feedColumn
                        width: feed.width
                        spacing: plugin.s(14)
                        onHeightChanged: Qt.callLater(function() {
                            feed.contentY = Math.max(0, feed.contentHeight - feed.height);
                        })
                        Repeater {
                            model: root.state ? root.state.messages : []
                            delegate: Column {
                                required property var modelData
                                width: feed.width
                                spacing: plugin.s(4)
                                PluginText {
                                    text: modelData.role === "user" ? plugin.t("uiYou", "You") : plugin.t("uiAssistant", "Assistant")
                                    font.bold: true
                                    color: plugin.theme.mauve
                                }
                                TextEdit {
                                    width: parent.width
                                    text: modelData.text
                                    textFormat: TextEdit.PlainText
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.Wrap
                                    font.family: plugin.theme.fontFamily
                                    font.pixelSize: plugin.s(14)
                                    color: plugin.theme.text
                                }
                            }
                        }
                        PluginText {
                            width: parent.width
                            visible: root.state && root.state.status !== "Ready"
                            textFormat: Text.PlainText
                            text: root.state ? root.state.status : ""
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
            PluginButton {
                id: followup
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: plugin.s(20)
                text: plugin.t("uiAskAFollowUp", "Ask a follow-up")
                enabled: root.state && !root.state.busy
                onClicked: root.openInput()
            }
        }

        TextInput {
            id: editor
            z: 5
            x: root.stage === "input" ? (surface.width - plugin.s(560)) / 2 + plugin.s(120) : 0
            y: root.stage === "input" ? surface.height - plugin.s(18 + 70) + (plugin.s(70) - height) / 2 : 0
            width: root.stage === "input" ? plugin.s(374) : 1
            height: plugin.s(28)
            opacity: root.stage === "input" ? 1 : 0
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
                if (text.length > 0 && root.stage !== "input") root.stage = "input";
            }
            onAccepted: root.send()
            PluginText {
                anchors.fill: parent
                text: plugin.t("uiAskAnything", "Ask anything…")
                color: plugin.theme.subtext0
                font: editor.font
                verticalAlignment: Text.AlignVCenter
                visible: root.stage === "input" && !editor.text
            }
        }
    }
    Dialogs.FileDialog {
        id: filePicker
        title: plugin.t("uiAttachImage", "Attach image")
        fileMode: Dialogs.FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onRejected: Qt.callLater(function() { editor.forceActiveFocus(); })
        onAccepted: {
            const paths = [];
            for (let i = 0; i < selectedFiles.length; ++i) {
                const url = selectedFiles[i].toString();
                if (url.startsWith("file:///")) paths.push(decodeURIComponent(url.slice(7)));
            }
            if (root.state) root.state.importImages(paths);
            Qt.callLater(function() { editor.forceActiveFocus(); });
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.closeAssistant() }
    Component.onCompleted: {
        if (plugin.windows.isOpen("idle-orb")) plugin.windows.close("idle-orb");
        if (state && state.returnToInput) {
            state.returnToInput = false;
            openInput();
        } else if (state && (state.busy || state.messages.length > 0)) {
            stage = "result";
            Qt.callLater(function() { editor.forceActiveFocus(); });
        } else {
            if (state) editor.text = state.draft;
            Qt.callLater(function() { editor.forceActiveFocus(); });
        }
    }
    Component.onDestruction: { if (state) state.cancelVoice(); }
}
