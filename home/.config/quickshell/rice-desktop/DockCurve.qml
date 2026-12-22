import QtQuick

// Local coordinates always describe the lower screen edge.
Canvas {
    id: shape
    property color fill: "#15161e"
    property string edge: "bottom"
    property real sweep: 28
    property real inset: 0
    onFillChanged: requestPaint()
    onEdgeChanged: requestPaint()
    onSweepChanged: requestPaint()
    onInsetChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const vertical = edge === "left" || edge === "right"
        const w = vertical ? height : width
        const depth = vertical ? width : height
        const h = depth - Math.min(inset, depth / 3)
        if (w <= 0 || h <= 0) return
        if (edge === "top") { ctx.translate(0,height); ctx.scale(1,-1) }
        if (edge === "left") { ctx.translate(width,0); ctx.rotate(Math.PI/2) }
        if (edge === "right") { ctx.translate(0,height); ctx.rotate(-Math.PI/2) }
        const s = Math.min(w/4,sweep)
        const r = Math.min(21,h*.46,w/4)
        ctx.beginPath()
        ctx.moveTo(0,h)
        ctx.bezierCurveTo(s*.76,h,s*.79,h*.64,s,h*.39)
        ctx.bezierCurveTo(s+5,4,s+r*.5,0,s+r,0)
        ctx.lineTo(w-s-r,0)
        ctx.bezierCurveTo(w-s-r*.5,0,w-s-5,4,w-s,h*.39)
        ctx.bezierCurveTo(w-s*.79,h*.64,w-s*.76,h,w,h)
        // Transparent surfaces must not tint the same strip twice.
        if (fill.a >= 0.999) {
            ctx.lineTo(w,depth)
            ctx.lineTo(0,depth)
        }
        ctx.closePath()
        ctx.fillStyle=fill
        ctx.fill()
    }
}
