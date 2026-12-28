import QtQuick

Canvas {
    id: root
    property string icon: "send"
    property color ink: "#edf2ff"
    onIconChanged: requestPaint()
    onInkChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.save();
        c.scale(width / 24, height / 24);
        c.strokeStyle = ink;
        c.fillStyle = ink;
        c.lineWidth = 1.8;
        c.lineCap = "round";
        c.lineJoin = "round";
        c.beginPath();
        if (icon === "mic") {
            c.moveTo(12, 3); c.quadraticCurveTo(15, 3, 15, 6);
            c.lineTo(15, 11); c.quadraticCurveTo(15, 14, 12, 14);
            c.quadraticCurveTo(9, 14, 9, 11); c.lineTo(9, 6);
            c.quadraticCurveTo(9, 3, 12, 3);
            c.stroke();
            c.beginPath(); c.moveTo(6, 11); c.quadraticCurveTo(6, 18, 12, 18);
            c.quadraticCurveTo(18, 18, 18, 11); c.moveTo(12, 18); c.lineTo(12, 21);
        } else if (icon === "send") {
            c.moveTo(12, 20); c.lineTo(12, 5); c.moveTo(6, 11); c.lineTo(12, 5); c.lineTo(18, 11);
        } else if (icon === "close") {
            c.moveTo(6, 6); c.lineTo(18, 18); c.moveTo(18, 6); c.lineTo(6, 18);
        } else if (icon === "plus") {
            c.moveTo(12, 5); c.lineTo(12, 19); c.moveTo(5, 12); c.lineTo(19, 12);
        } else if (icon === "edit") {
            c.moveTo(4, 20); c.lineTo(5, 15); c.lineTo(16, 4); c.lineTo(20, 8);
            c.lineTo(9, 19); c.closePath(); c.moveTo(14, 6); c.lineTo(18, 10);
        }
        c.stroke();
        c.restore();
    }
}
