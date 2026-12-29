import QtQuick

Item {
    id: root
    property bool active: false
    property real phase: 0
    property real outset: 18
    property real inset: 4
    property real unit: 1
    property real cornerRadius: -1
    opacity: active ? 1 : 0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

    NumberAnimation on phase {
        from: 0
        to: 1
        duration: 2500
        loops: Animation.Infinite
        running: root.active || root.opacity > 0.001
    }
    Timer {
        interval: 40
        repeat: true
        running: root.active || root.opacity > 0.001
        onTriggered: canvas.requestPaint()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function colorAt(t, alpha) {
            const colors = [[66,133,255], [66,205,245], [58,216,144], [255,207,68], [255,87,111], [169,83,255]];
            let v = ((t % 1) + 1) % 1 * colors.length;
            let i = Math.floor(v), f = v - i, a = colors[i], b = colors[(i + 1) % colors.length];
            return "rgba(" + Math.round(a[0] + (b[0] - a[0]) * f) + "," +
                Math.round(a[1] + (b[1] - a[1]) * f) + "," +
                Math.round(a[2] + (b[2] - a[2]) * f) + "," + alpha + ")";
        }
        function strength(d) {
            return 0.62 * Math.exp(-0.5 * Math.pow(d / (5.5 * root.unit), 2));
        }
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const pad = root.outset + root.inset;
            const w = width - 2 * pad, h = height - 2 * pad, r = h / 2;
            const spread = root.outset;
            if (w < h || r <= 0) return;

            if (root.cornerRadius >= 0) {
                const radius = Math.min(root.cornerRadius, w / 2, h / 2);
                function roundedPath() {
                    c.beginPath();
                    c.moveTo(pad + radius, pad);
                    c.lineTo(pad + w - radius, pad);
                    c.quadraticCurveTo(pad + w, pad, pad + w, pad + radius);
                    c.lineTo(pad + w, pad + h - radius);
                    c.quadraticCurveTo(pad + w, pad + h, pad + w - radius, pad + h);
                    c.lineTo(pad + radius, pad + h);
                    c.quadraticCurveTo(pad, pad + h, pad, pad + h - radius);
                    c.lineTo(pad, pad + radius);
                    c.quadraticCurveTo(pad, pad, pad + radius, pad);
                    c.closePath();
                }
                for (let layer = 12; layer >= 1; --layer) {
                    const gradient = c.createLinearGradient(pad, 0, pad + w, 0);
                    for (let i = 0; i <= 12; ++i)
                        gradient.addColorStop(i / 12, colorAt(i / 12 - root.phase, layer === 1 ? 0.95 : 0.045));
                    c.strokeStyle = gradient;
                    c.lineWidth = layer === 1 ? 2.6 * root.unit : 2 * root.outset * layer / 12;
                    roundedPath();
                    c.stroke();
                }
                return;
            }

            // Paint a smooth alpha falloff around the capsule.
            function straightGlow(y) {
                const g = c.createLinearGradient(0, y - spread, 0, y + spread);
                for (let i = 0; i <= 12; ++i) {
                    let d = -spread + 2 * spread * i / 12;
                    g.addColorStop(i / 12, "rgba(255,255,255," + (i === 0 || i === 12 ? 0 : strength(d)) + ")");
                }
                c.fillStyle = g;
                c.fillRect(pad + r, y - spread, w - 2 * r, 2 * spread);
            }
            function endGlow(cx, left) {
                const outer = r + spread;
                const g = c.createRadialGradient(cx, pad + r, 0, cx, pad + r, outer);
                g.addColorStop(0, "rgba(255,255,255,0)");
                for (let i = 0; i <= 12; ++i) {
                    let d = -spread + 2 * spread * i / 12;
                    g.addColorStop(Math.max(0, (r + d) / outer),
                        "rgba(255,255,255," + (i === 0 || i === 12 ? 0 : strength(d)) + ")");
                }
                c.fillStyle = g;
                c.fillRect(left ? cx - outer : cx, pad + r - outer, outer, 2 * outer);
            }
            straightGlow(pad);
            straightGlow(pad + h);
            endGlow(pad + r, true);
            endGlow(pad + w - r, false);

            const colors = c.createLinearGradient(pad, 0, pad + w, 0);
            for (let i = 0; i <= 12; ++i)
                colors.addColorStop(i / 12, colorAt(i / 12 - root.phase, 1));
            c.globalCompositeOperation = "source-in";
            c.fillStyle = colors;
            c.fillRect(0, 0, width, height);
            c.globalCompositeOperation = "source-over";

            c.beginPath();
            c.moveTo(pad + r, pad);
            c.lineTo(pad + w - r, pad);
            c.arc(pad + w - r, pad + r, r, -Math.PI / 2, Math.PI / 2);
            c.lineTo(pad + r, pad + h);
            c.arc(pad + r, pad + r, r, Math.PI / 2, 3 * Math.PI / 2);
            c.closePath();
            c.strokeStyle = colors;
            c.lineWidth = 2.6 * root.unit;
            c.stroke();
        }
    }
}
