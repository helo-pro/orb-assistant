import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.sdk

PluginWindow {
    id: root
    property var state: plugin ? plugin.main : null
    property string stage: "orb"
    layer: "overlay"
    anchors.bottom: true
    margins.bottom: root.stage === "input" ? plugin.s(6) : plugin.s(24)
    implicitWidth: plugin.s(596)
    implicitHeight: plugin.s(430)
    mask: Region { item: surface }
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function openInput() {
        stage = "input";
        editor.forceActiveFocus();
    }
    function send() {
        if (!state || state.busy || state.listening || !editor.text.trim()) return;
        const prompt = editor.text;
        stage = "result";
        state.ask(prompt);
        editor.forceActiveFocus();
    }
    function newChat() {
        if (!state || state.busy || state.listening) return;
        state.reset();
        editor.text = "";
        stage = "orb";
        editor.forceActiveFocus();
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

    component RoundAction: Rectangle {
        id: button
        property string icon: "send"
        property string hint: ""
        property bool available: true
        property bool accent: false
        signal triggered()
        width: plugin.s(40)
        height: width
        radius: width / 2
        color: accent ? "#5578ed" : hit.containsMouse ? "#39415b" : "#292f45"
        opacity: available ? 1 : 0.5
        IconGlyph {
            anchors.centerIn: parent
            width: plugin.s(20)
            height: width
            icon: button.icon
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            enabled: button.available
            cursorShape: Qt.PointingHandCursor
            onClicked: button.triggered()
        }
        Accessible.name: hint
    }

    Item {
        id: surface
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: root.stage === "orb" ? plugin.s(126) : root.stage === "input" ? plugin.s(596) : plugin.s(560)
        height: root.stage === "orb" ? plugin.s(110) : root.stage === "input" ? plugin.s(130) : plugin.s(420)
        clip: true
        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }
        Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }

        Item {
            anchors.fill: parent
            visible: root.stage === "orb"
            OrbVisual {
                anchors.centerIn: parent
                width: plugin.s(108)
                height: width
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openInput()
            }
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "input"

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                textFormat: Text.PlainText
                text: root.state && root.state.listening ? "Recording and transcribing…" :
                      root.state && root.state.status !== "Ready" ? root.state.status : ""
                color: "#c1cbe5"
                font.pixelSize: plugin.s(12)
            }
            Item {
                id: pill
                anchors.bottom: parent.bottom
                anchors.bottomMargin: plugin.s(18)
                anchors.horizontalCenter: parent.horizontalCenter
                width: plugin.s(560)
                height: plugin.s(70)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: height / 2
                    color: "#171c2c"
                    border.color: "#414b66"
                }
                GlowBorder {
                    anchors.fill: parent
                    anchors.margins: -plugin.s(18)
                    outset: plugin.s(18)
                    inset: plugin.s(4)
                    unit: plugin.s(18) / 18
                    active: editor.text.length > 0
                }
                RoundAction {
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(14)
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "mic"
                    hint: "Dictate"
                    available: root.state && !root.state.busy && !root.state.listening
                    onTriggered: { root.openInput(); root.state.startVoice(); }
                }
                RoundAction {
                    anchors.right: parent.right
                    anchors.rightMargin: plugin.s(14)
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "send"
                    hint: "Send"
                    accent: true
                    available: editor.text.trim().length > 0 && root.state && !root.state.busy && !root.state.listening
                    onTriggered: root.send()
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: root.stage === "result"
            Rectangle {
                anchors.fill: parent
                radius: plugin.s(24)
                color: "#171c2c"
                border.color: "#424b65"
            }
            OrbVisual {
                id: smallOrb
                x: plugin.s(14)
                y: plugin.s(10)
                width: plugin.s(48)
                height: width
                animated: !!(root.state && root.state.busy)
            }
            Text {
                anchors.left: smallOrb.right
                anchors.leftMargin: plugin.s(6)
                anchors.verticalCenter: smallOrb.verticalCenter
                text: root.state && root.state.busy ? plugin.t("uiThinking", "Thinking…") : plugin.t("uiOrbAssistant", "Orb Assistant")
                font.pixelSize: plugin.s(18)
                font.weight: Font.DemiBold
                color: "#f0f3ff"
            }
            RoundAction {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: plugin.s(16)
                y: plugin.s(14)
                icon: "close"
                hint: "Close"
                onTriggered: root.close()
            }
            RoundAction {
                anchors.right: closeButton.left
                anchors.rightMargin: plugin.s(8)
                y: plugin.s(14)
                icon: "plus"
                hint: "New chat"
                available: root.state && !root.state.busy && !root.state.listening
                onTriggered: root.newChat()
            }
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: plugin.s(20)
                anchors.rightMargin: plugin.s(20)
                anchors.topMargin: plugin.s(68)
                anchors.bottom: followup.top
                anchors.bottomMargin: plugin.s(12)
                radius: plugin.s(16)
                color: "#20263a"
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
                                Text {
                                    text: modelData.role === "user" ? plugin.t("uiYou", "You") : plugin.t("uiAssistant", "Assistant")
                                    font.pixelSize: plugin.s(11)
                                    font.weight: Font.DemiBold
                                    color: modelData.role === "user" ? "#aebfff" : "#88e3e8"
                                }
                                TextEdit {
                                    width: parent.width
                                    text: modelData.text
                                    textFormat: TextEdit.PlainText
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.Wrap
                                    font.pixelSize: plugin.s(14)
                                    color: "#edf1ff"
                                }
                            }
                        }
                        Text {
                            width: parent.width
                            visible: root.state && root.state.status !== "Ready"
                            textFormat: Text.PlainText
                            text: root.state ? root.state.status : ""
                            wrapMode: Text.WordWrap
                            font.pixelSize: plugin.s(13)
                            color: "#afbddb"
                        }
                    }
                }
            }
            Rectangle {
                id: followup
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: plugin.s(20)
                height: plugin.s(44)
                radius: height / 2
                color: followHit.containsMouse ? "#333c56" : "#272e43"
                IconGlyph {
                    anchors.left: parent.left
                    anchors.leftMargin: plugin.s(14)
                    anchors.verticalCenter: parent.verticalCenter
                    width: plugin.s(18)
                    height: width
                    icon: "edit"
                }
                Text {
                    anchors.centerIn: parent
                    text: plugin.t("uiAskAFollowUp", "Ask a follow-up")
                    font.pixelSize: plugin.s(13)
                    color: "#d3ddf8"
                }
                MouseArea {
                    id: followHit
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.state && !root.state.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openInput()
                }
            }
        }

        // Keep a focused input ready even while the orb is showing.
        TextInput {
            id: editor
            z: 5
            x: root.stage === "input" ? (surface.width - plugin.s(560)) / 2 + plugin.s(65) : 0
            y: root.stage === "input" ? surface.height - plugin.s(18 + 70) + (plugin.s(70) - height) / 2 : 0
            width: root.stage === "input" ? plugin.s(430) : 1
            height: plugin.s(28)
            opacity: root.stage === "input" ? 1 : 0
            color: "#f0f3ff"
            selectionColor: "#5476dd"
            font.pixelSize: plugin.s(16)
            verticalAlignment: TextInput.AlignVCenter
            selectByMouse: true
            readOnly: root.state && root.state.busy
            onTextChanged: {
                if (root.state && root.state.draft !== text) root.state.draft = text;
                if (text.length > 0 && root.stage !== "input") root.stage = "input";
            }
            onAccepted: root.send()
            Text {
                anchors.fill: parent
                text: plugin.t("uiAskAnything", "Ask anything…")
                color: "#929fbc"
                font: editor.font
                verticalAlignment: Text.AlignVCenter
                visible: root.stage === "input" && !editor.text
            }
        }
    }
    Shortcut {
        sequence: "Escape"
        onActivated: root.close()
    }
    Component.onCompleted: {
        if (plugin.windows.isOpen("idle-orb")) plugin.windows.close("idle-orb");
        if (state) editor.text = state.draft;
        Qt.callLater(function() { editor.forceActiveFocus(); });
    }
}
