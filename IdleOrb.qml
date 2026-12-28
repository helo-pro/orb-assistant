import QtQuick
import qs.sdk

PluginWindow {
    id: root
    layer: "overlay"
    anchors.bottom: true
    margins.bottom: plugin.s(24)
    implicitWidth: plugin.s(126)
    implicitHeight: plugin.s(110)
    keyboardFocus: false

    OrbVisual {
        anchors.centerIn: parent
        width: plugin.s(108)
        height: width
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) plugin.windows.open("setup");
            else {
                plugin.windows.open("assistant");
                root.close();
            }
        }
    }
}
