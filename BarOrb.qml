import QtQuick
import qs.sdk

BarFace {
    id: root
    tooltip: plugin.t("uiOrbAssistantRightClickForSetup", "Orb Assistant · right-click for setup")
    onClicked: if (!root.isPreview) plugin.windows.toggle("assistant")
    onRightClicked: if (!root.isPreview) plugin.windows.open("setup")
    OrbVisual {
        width: root.s(24)
        height: width
        animated: false
    }
}
