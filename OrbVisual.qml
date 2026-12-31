import QtQuick

Item {
    id: root
    property bool animated: true
    property real audioLevel: 0
    property bool reactive: false
    Behavior on audioLevel { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    onAudioLevelChanged: { if (canvas) canvas.requestPaint(); }
    property real phase: 0

    NumberAnimation on phase {
        from: 0
        to: Math.PI * 2
        duration: 9000
        loops: Animation.Infinite
        running: root.animated && root.visible
    }
    Timer {
        interval: 66
        repeat: true
        running: root.animated && root.visible
        onTriggered: canvas.requestPaint()
    }

    Canvas {
        id: canvas
        // Keep the original drawing and move Canvas rasterization off the UI thread.
        renderStrategy: Canvas.Threaded
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const x = width / 2, y = height / 2, r = Math.min(x, y) * 0.76;
            if (r <= 0) return;
            let halo = c.createRadialGradient(x, y, r * 0.78, x, y, r * 1.28);
            halo.addColorStop(0, "rgba(42,238,183," + (0.38 + 0.28 * root.audioLevel) + ")");
            halo.addColorStop(0.55, "rgba(54,139,255,0.20)");
            halo.addColorStop(1, "rgba(69,88,255,0)");
            c.fillStyle = halo;
            c.beginPath(); c.arc(x, y, r * 1.28, 0, Math.PI * 2); c.fill();

            c.save();
            c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.clip();
            c.translate(x - r, y - r);
            c.scale(r / 100, r / 100);
            let sky = c.createLinearGradient(0, 0, 0, 200);
            sky.addColorStop(0, "#060c28");
            sky.addColorStop(0.43, "#17234d");
            sky.addColorStop(0.75, "#24526a");
            sky.addColorStop(1, "#111b35");
            c.fillStyle = sky; c.fillRect(0, 0, 200, 200);

            // Fixed stars behind moving curtains of light.
            for (let i = 0; i < 42; ++i) {
                const sx = (i * 73 + 19) % 199;
                const sy = (i * 47 + 11) % 121;
                c.fillStyle = "rgba(210,239,255," + (0.35 + (i % 4) * 0.15) + ")";
                c.beginPath(); c.arc(sx, sy, i % 7 === 0 ? 1.5 : 0.75, 0, Math.PI * 2); c.fill();
            }
            // Northern lights form tall, drifting curtains above the ice.
            for (let band = 0; band < 2; ++band) {
                for (let i = 0; i < 60; ++i) {
                    const xx = i * (200 / 60);
                    const p = root.phase + band * 1.8;
                    const foot = 82 + band * 25 + 17 * Math.sin(xx / 36 + p)
                                 + 7 * Math.sin(xx / 19 - p);
                    const tall = 47 + 14 * Math.sin(xx / 13 + p * 2)
                                 + 9 * Math.sin(xx / 5.5 - p) + 22 * root.audioLevel;
                    const light = c.createLinearGradient(0, foot - tall, 0, foot + 13);
                    light.addColorStop(0, "rgba(80,91,255,0)");
                    light.addColorStop(0.32, band ? "rgba(161,91,255,0.20)" : "rgba(38,181,250,0.22)");
                    light.addColorStop(0.72, band ? "rgba(111,112,255,0.56)" : "rgba(39,250,177,0.69)");
                    light.addColorStop(0.84, band ? "rgba(193,111,255,0.76)" : "rgba(108,255,185,0.88)");
                    light.addColorStop(1, "rgba(45,216,208,0)");
                    c.fillStyle = light;
                    c.fillRect(xx, foot - tall, 3.6, tall + 13);
                }
            }
            // Distant and foreground snow-covered mountains.
            function ridge(points, color) {
                c.fillStyle = color; c.beginPath();
                c.moveTo(points[0][0], points[0][1]);
                for (let i = 1; i < points.length; ++i) c.lineTo(points[i][0], points[i][1]);
                c.lineTo(205, 205); c.lineTo(-5, 205); c.closePath(); c.fill();
            }
            ridge([[-5,153],[21,125],[39,139],[66,112],[90,140],[115,121],[143,144],[170,117],[205,148]], "#253b58");
            ridge([[-5,166],[23,142],[42,156],[72,128],[99,155],[126,137],[151,157],[174,138],[205,161]], "#162940");
            c.fillStyle = "#9bc6d7";
            for (const peak of [[23,142],[72,128],[126,137],[174,138]]) {
                c.beginPath(); c.moveTo(peak[0], peak[1]);
                c.lineTo(peak[0] - 12, peak[1] + 13);
                c.lineTo(peak[0] - 3, peak[1] + 9);
                c.lineTo(peak[0] + 2, peak[1] + 13);
                c.lineTo(peak[0] + 9, peak[1] + 10);
                c.closePath(); c.fill();
            }
            ridge([[-5,180],[25,163],[48,171],[77,154],[106,175],[137,160],[162,174],[184,159],[205,171]], "#101d33");
            // Diffuse colour drifts over the landscape and responds to live audio.
            const tones = [[70,241,180], [107,117,255], [211,93,255], [66,182,255]];
            for (let i = 0; i < tones.length; ++i) {
                const p = root.phase + i * 1.6;
                const xx = 100 + 71 * Math.sin(p * 0.99 + i * 2);
                const yy = 93 + 55 * Math.cos(p + i);
                const radius = 35 + 8 * Math.sin(p * 2) + (root.reactive ? 32 * root.audioLevel : 0);
                const rgb = tones[i].join(",");
                const glow = c.createRadialGradient(xx, yy, 0, xx, yy, radius);
                glow.addColorStop(0, "rgba(" + rgb + "," + (0.16 + (root.reactive ? 0.42 * root.audioLevel : 0)) + ")");
                glow.addColorStop(1, "rgba(" + rgb + ",0)");
                c.fillStyle = glow; c.fillRect(xx-radius, yy-radius, radius*2, radius*2);
            }
            c.restore();

        }
    }
    GlowBorder {
        anchors.fill: parent
        outset: root.width * 0.10
        inset: root.width * 0.02
        unit: Math.max(0.5, root.width / 108)
        cornerRadius: root.width * 0.38
        active: root.width >= 40
        moving: root.animated && root.visible
    }

}
