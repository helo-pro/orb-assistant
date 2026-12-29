import QtQuick
import QtQuick.Effects
import Quickshell
import qs.sdk

// Present the captured screen, then send its thumbnail into the input pill.
PluginWindow {
    id: root
    property var state: plugin ? plugin.main : null
    property real progress: 0
    property real flight: 0
    property real settle: 0
    layer: "overlay"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    keyboardFocus: false
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    function mix(a, b, t) { return a + (b - a) * t; }
    function curve(a, control, b, t) {
        const u = 1 - t;
        return u * u * a + 2 * u * t * control + t * t * b;
    }

    NumberAnimation on progress {
        from: 0
        to: 1
        duration: 1100
        easing.type: Easing.Linear
        onFinished: settleAnimation.start()
    }
    NumberAnimation {
        id: settleAnimation
        target: root
        property: "settle"
        from: 0
        to: 1
        duration: 500
        easing.type: Easing.InOutCubic
        onFinished: {
            if (root.state) root.state.reopenAfterCapture();
            flightAnimation.start();
        }
    }
    NumberAnimation {
        id: flightAnimation
        target: root
        property: "flight"
        from: 0
        to: 1
        duration: 1100
        easing.type: Easing.InOutCubic
        onFinished: root.close()
    }

    Item {
        id: flyingImage
        readonly property real targetX: (root.width - plugin.s(560)) / 2 + plugin.s(18)
            + plugin.s(root.state && root.state.voiceMode ? 0 : Math.min(Math.max(0, root.state ? root.state.imagePaths.length - 1 : 0) * 102, 430))
        readonly property real targetY: root.height - plugin.s(root.state && root.state.voiceMode ? 24 + 18 + 70 - 7 : 24 + 142 - 9)
        readonly property real settledWidth: root.width * 0.88
        readonly property real settledHeight: root.height * 0.88
        readonly property real startCenterX: root.width / 2
        readonly property real startCenterY: root.height / 2
        readonly property real endCenterX: targetX + plugin.s(94) / 2
        readonly property real endCenterY: targetY + plugin.s(56) / 2
        readonly property real centerX: root.curve(startCenterX, root.width * 0.42, endCenterX, root.flight)
        readonly property real centerY: root.curve(startCenterY, root.height * 0.46, endCenterY, root.flight)
        width: root.mix(root.mix(root.width, settledWidth, root.settle), plugin.s(94), root.flight)
        height: root.mix(root.mix(root.height, settledHeight, root.settle), plugin.s(56), root.flight)
        x: centerX - width / 2
        y: centerY - height / 2
        opacity: Math.min(1, Math.max(0, (root.progress - 0.62) / 0.18))
               * (1 - Math.max(0, (root.flight - 0.85) / 0.15))

        Image {
            id: screenshot
            anchors.fill: parent
            source: root.state && root.state.imagePath
                    ? "file://" + encodeURIComponent(root.state.imagePath).replace(/%2F/g, "/") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
            cache: false
        }
        Rectangle {
            id: flightMask
            anchors.fill: parent
            radius: plugin.s(16) * root.settle + plugin.s(8) * root.flight
            color: "white"
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: screenshot
            maskEnabled: true
            maskSource: flightMask
        }
    }

    Item {
        id: effectArea
        anchors.fill: parent
        readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software

        ShaderEffect {
            anchors.fill: parent
            visible: !effectArea.software && root.flight === 0
            property vector2d resolution: Qt.vector2d(width, height)
            property real progress: root.progress
            fragmentShader: Qt.resolvedUrl("CaptureWave.frag.qsb")
        }

        Canvas {
            id: fallback
            anchors.fill: parent
            visible: effectArea.software && root.flight === 0
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (width <= 0 || height <= 0) return;
                const x = width / 2, y = height;
                const band = Math.min(width, height) * 0.225;
                const reach = Math.sqrt(x * x + height * height);
                const radius = root.progress * (reach + band * 1.5);
                const outer = radius + band * 1.5;
                const fade = Math.min(1, root.progress / 0.06, (1 - root.progress) / 0.04);
                const colors = c.createLinearGradient(0, 0, width, 0);
                ["#ff416a", "#ff9e35", "#ffe246", "#4ade80", "#34c7ff", "#5370ff", "#b951ff"]
                    .forEach(function(color, i) { colors.addColorStop(i / 6, color); });
                c.fillStyle = colors;
                c.fillRect(0, 0, width, height);
                c.globalCompositeOperation = "destination-in";
                const mask = c.createRadialGradient(x, y, 0, x, y, outer);
                for (let i = 0; i <= 48; ++i) {
                    const t = i / 48;
                    const d = (t * outer - radius) / band;
                    const alpha = 0.31 * Math.exp(-2 * d * d) * Math.max(0, fade);
                    mask.addColorStop(t, "rgba(255,255,255," + (i === 48 ? 0 : alpha) + ")");
                }
                c.fillStyle = mask;
                c.fillRect(0, 0, width, height);
                c.globalCompositeOperation = "source-over";
            }
        }
        onWidthChanged: if (software) fallback.requestPaint()
    }
    onProgressChanged: if (effectArea.software) fallback.requestPaint()
}
