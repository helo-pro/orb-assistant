import QtQuick

Item {
    id: root
    property bool active: false
    property bool moving: true
    property bool thinking: false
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
        duration: root.thinking ? 3500 : 7500
        loops: Animation.Infinite
        running: root.moving && (root.active || root.opacity > 0.001)
    }
    Timer {
        interval: 50; repeat: true
        running: root.moving && (root.active || root.opacity > 0.001)
        onTriggered: canvas.requestPaint()
    }
    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        function pointAt(s, x, y, w, h, r) {
            const a=w-2*r, b=h-2*r, q=Math.PI*r/2;
            const lengths=[a,q,b,q,a,q,b,q];
            let d=s*(2*a+2*b+4*q), k=0;
            while (k<7 && d>lengths[k]) { d-=lengths[k]; ++k; }
            const f=lengths[k]>0 ? d/lengths[k] : 0;
            if (k===0) return [x+r+f*a,y];
            if (k===2) return [x+w,y+r+f*b];
            if (k===4) return [x+w-r-f*a,y+h];
            if (k===6) return [x,y+h-r-f*b];
            const centers=[[x+w-r,y+r],[x+w-r,y+h-r],[x+r,y+h-r],[x+r,y+r]];
            const n=(k-1)/2, ang=-Math.PI/2+n*Math.PI/2+f*Math.PI/2;
            return [centers[n][0]+r*Math.cos(ang),centers[n][1]+r*Math.sin(ang)];
        }
        function rgbAt(t) {
            const colors=[[77,119,255],[115,100,255],[198,85,248],[255,95,171],[224,110,230],[103,126,255]];
            const v=(((t%1)+1)%1)*colors.length, i=Math.floor(v), f=v-i;
            const a=colors[i], b=colors[(i+1)%colors.length];
            return [Math.round(a[0]+(b[0]-a[0])*f),Math.round(a[1]+(b[1]-a[1])*f),Math.round(a[2]+(b[2]-a[2])*f)].join(",");
        }
        onPaint: {
            const c=getContext("2d"); c.reset();
            const pad=root.outset+root.inset, w=width-2*pad, h=height-2*pad;
            if (w<=0 || h<=0) return;
            const r=Math.min(w/2,h/2,root.cornerRadius<0 ? h/2 : root.cornerRadius);
            const perimeter=2*(w+h-4*r)+2*Math.PI*r;
            const count=Math.max(48,Math.ceil(perimeter/7));
            const spread=root.outset;
            // Overlapping radial fades create a continuous glow on both sides of the edge.
            for (let i=0; i<count; ++i) {
                const t=i/count, p=pointAt(t,pad,pad,w,h,r);
                const drift=root.phase/(Math.PI*2)+0.10*Math.sin(t*Math.PI*4-root.phase);
                const rgb=rgbAt(t+drift);
                const radius=spread*(0.86+0.14*Math.sin(t*Math.PI*6+root.phase));
                const g=c.createRadialGradient(p[0],p[1],0,p[0],p[1],radius);
                g.addColorStop(0,"rgba("+rgb+",0.12)");
                g.addColorStop(0.28,"rgba("+rgb+",0.085)");
                g.addColorStop(0.62,"rgba("+rgb+",0.032)");
                g.addColorStop(1,"rgba("+rgb+",0)");
                c.fillStyle=g; c.fillRect(p[0]-radius,p[1]-radius,2*radius,2*radius);
            }
        }
    }
}
