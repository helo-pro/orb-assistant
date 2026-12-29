import QtQuick
import qs.sdk

PluginWindow {
    id: root
    layer: "top"
    anchors.bottom: true
    margins.bottom: plugin.s(24)
    implicitWidth: plugin.s(126)
    implicitHeight: plugin.s(110)
    keyboardFocus: false

    OrbVisual {
        anchors.centerIn: parent
        width: plugin.s(108)
        height: width
        animated: hoverArea.containsMouse
    }
    MouseArea {
        id: hoverArea
        hoverEnabled: true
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
