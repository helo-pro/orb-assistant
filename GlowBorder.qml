import QtQuick

// GPU rendering of the original Canvas glow stamps.
Item {
    id: root
    property bool active: false
    property bool moving: true
    property bool thinking: false
    property int cycleDuration: 7500
    property real phase: 0
    property real outset: 44
    property real inset: 4
    property real unit: 1
    property real cornerRadius: -1
    opacity: active ? 1 : 0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    NumberAnimation on phase {
        from: 0; to: Math.PI * 2
        duration: root.thinking ? 3500 : root.cycleDuration
        loops: Animation.Infinite
        running: root.moving && root.visible && root.width > 0 && root.height > 0
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.visible
        property vector2d resolution: Qt.vector2d(width, height)
        property real pad: root.outset + root.inset
        property real corner: root.cornerRadius
        property real spread: root.outset
        property real phase: root.phase
        fragmentShader: Qt.resolvedUrl("GlowBorder.frag.qsb")
    }
}
