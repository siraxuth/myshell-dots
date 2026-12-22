import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Audio visualizer (cava). No background; styles: bars (straight bars like cava in a terminal), mirror, wave, dots.
// colors: accent (your theme color), gradient (it shifts along the bars), rainbow, mono (white, or black on a light wallpaper).
// flip: grow downwards instead of upwards.
Item {
    id: vz
    property bool running: true
    property string style: "bars"
    property string colorMode: "accent"
    property bool flip: false
    property var pal: null            // the widget's palette: tells if the wallpaper behind is light
    property var bars: []
    property bool editing: false
    property int count: 64
    property real thickness: 0.68
    property real rounding: 0
    property real softness: 0
    readonly property real pitch: width / count
    readonly property real bw: Math.max(1, pitch * thickness)

    onCountChanged: cv.requestPaint()
    onThicknessChanged: cv.requestPaint()
    onRoundingChanged: cv.requestPaint()
    onEditingChanged: cv.requestPaint()
    onRunningChanged: cv.requestPaint()

    readonly property bool lightBg: pal ? pal.light : false
    readonly property color acc: Look.accent
    readonly property real hue: acc.hslHue < 0 ? 0 : acc.hslHue
    readonly property real sat: acc.hslSaturation < 0.08 ? acc.hslSaturation : Math.max(0.5, Math.min(0.95, acc.hslSaturation))
    readonly property real tone: lightBg ? 0.38 : 0.72
    // the color of bar i (0..count-1)
    function colorAt(i) {
        const t = count > 1 ? i / (count - 1) : 0
        switch (colorMode) {
        case "gradient": return Qt.hsla((hue + 0.22 * t) % 1, Math.max(sat, 0.55), tone, 1)
        case "rainbow": return Qt.hsla(t * 0.85, 0.75, lightBg ? 0.42 : 0.68, 1)
        case "mono": return lightBg ? Qt.rgba(0.08, 0.08, 0.1, 1) : Qt.rgba(1, 1, 1, 1)
        default: return Qt.hsla(hue, sat, tone, 1)
        }
    }
    function css(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    onColorModeChanged: cv.requestPaint()
    onStyleChanged: cv.requestPaint()
    onFlipChanged: cv.requestPaint()
    onWidthChanged: cv.requestPaint()
    onHeightChanged: cv.requestPaint()
    onLightBgChanged: cv.requestPaint()
    onAccChanged: cv.requestPaint()

    Process {
        command: [Quickshell.env("HOME") + "/.local/bin/rice-cava"]
        running: vz.running && vz.visible
        stdout: SplitParser {
            onRead: function(line) {
                const p = line.split(";").filter(function(s) { return s.length > 0 }).map(Number)
                if (p.length > 0) {
                    // rises at once, falls softly
                    const o = vz.bars, q = []
                    for (let i = 0; i < p.length; i++) { const a = o[i] !== undefined ? o[i] : 0; q.push(p[i] >= a ? p[i] : a * 0.8 + p[i] * 0.2) }
                    vz.bars = q
                    cv.requestPaint()
                }
            }
        }
    }

    // everything is drawn here
    Canvas {
        id: cv
        anchors.fill: parent
        layer.enabled: vz.softness > 0 && !Look.lite && (vz.running || vz.editing)
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 24
            blur: vz.softness * vz.softness
        }
        onVisibleChanged: requestPaint()
        function block(c, x, y, w, h) {
            const r = vz.rounding * Math.min(w, h) / 2
            if (r < 0.5) { c.fillRect(x, y, w, h); return }
            c.beginPath()
            c.moveTo(x + r, y)
            c.arcTo(x + w, y, x + w, y + h, r)
            c.arcTo(x + w, y + h, x, y + h, r)
            c.arcTo(x, y + h, x, y, r)
            c.arcTo(x, y, x + w, y, r)
            c.closePath()
            c.fill()
        }
        function trace(c, pts) {
            c.moveTo(pts[0][0], pts[0][1])
            for (let i = 1; i < pts.length - 1; i++) {
                const a = pts[i-1], b = pts[i], d = pts[i+1]
                const k = vz.rounding / 2
                c.lineTo(b[0] + (a[0]-b[0])*k, b[1] + (a[1]-b[1])*k)
                if (k) c.quadraticCurveTo(b[0], b[1], b[0] + (d[0]-b[0])*k, b[1] + (d[1]-b[1])*k)
            }
            c.lineTo(pts[pts.length-1][0], pts[pts.length-1][1])
        }
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const n = vz.count, W = width, H = height
            const samples = vz.running ? vz.bars : []
            if (!W || !H || (!samples.length && !vz.editing)) return
            // Group the full spectrum so reducing the bar count keeps the treble.
            const b = []
            let peak = 0
            for (let i = 0; i < n; i++) {
                const lo = Math.floor(i * samples.length / n)
                const hi = Math.max(lo + 1, Math.floor((i + 1) * samples.length / n))
                let v = 0
                for (let j = lo; j < hi; j++) v = Math.max(v, samples[j] || 0)
                b.push(v)
                peak = Math.max(peak, v)
            }
            if (vz.editing && peak < 1)
                for (let i = 0; i < n; i++) b[i] = 40 + 21 * Math.sin(i * 14 / n) + 13 * Math.cos(i * 31 / n)
            if (vz.style === "bars" || vz.style === "mirror") {
                // straight bars with flat tops, like cava in a terminal: one soft fade over the whole height,
                // a little dimmer at the base, brightest in the middle, fading toward the tip
                const mir = vz.style === "mirror"
                const span = mir ? H / 2 : H
                for (let i = 0; i < n; i++) {
                    const v = Math.max(0, Math.min(1, (b[i] || 0) / 100))
                    const h = Math.max(2, Math.round(v * span))
                    const x = Math.round((i + 0.5) * vz.pitch - vz.bw / 2)
                    const w = Math.max(1, Math.round(vz.bw))
                    const col = vz.colorAt(i)
                    if (mir) {
                        const mirror = c.createLinearGradient(0, 0, 0, H)
                        mirror.addColorStop(0, vz.css(col, 0.3))
                        mirror.addColorStop(0.5, vz.css(col, 1))
                        mirror.addColorStop(1, vz.css(col, 0.3))
                        c.fillStyle = mirror
                        cv.block(c, x, H / 2 - h, w, 2 * h)
                    } else {
                        const g = c.createLinearGradient(0, vz.flip ? 0 : H, 0, vz.flip ? H : 0)
                        g.addColorStop(0, vz.css(col, 0.82))
                        g.addColorStop(0.5, vz.css(col, 1))
                        g.addColorStop(1, vz.css(col, 0.3))
                        c.fillStyle = g
                        cv.block(c, x, vz.flip ? 0 : H - h, w, h)
                    }
                }
            } else if (vz.style === "wave") {
                const pts = []
                for (let i = 0; i < n; i++) {
                    const v = (b[i] || 0) / 100
                    const x = i * W / (n - 1)
                    pts.push([x, vz.flip ? v * H * 0.95 : H - v * H * 0.95])
                }
                const base = vz.flip ? 0 : H
                // the fill fades toward the base; the colors run along the wave
                const fill = c.createLinearGradient(0, 0, W, 0)
                const line = c.createLinearGradient(0, 0, W, 0)
                for (let s = 0; s <= 8; s++) {
                    const col = vz.colorAt(Math.round(s / 8 * (n - 1)))
                    fill.addColorStop(s / 8, vz.css(col, 0.30))
                    line.addColorStop(s / 8, vz.css(col, 0.95))
                }
                c.beginPath()
                cv.trace(c, pts)
                c.lineTo(W, base)
                c.lineTo(0, base)
                c.closePath()
                c.fillStyle = fill
                c.fill()
                c.beginPath()
                cv.trace(c, pts)
                c.lineWidth = 1 + 11 * Math.pow(vz.thickness, 4)
                c.lineJoin = "round"
                c.lineCap = "round"
                c.strokeStyle = line
                c.stroke()
            } else {
                const d = Math.max(1, Math.min(vz.bw, 16 * vz.thickness, H))
                const step = d + 3
                for (let i = 0; i < n; i++) {
                    const v = (b[i] || 0) / 100
                    const k = Math.max(1, Math.round(v * H / step))
                    const x = (i + 0.5) * vz.pitch
                    const col = vz.colorAt(i)
                    for (let j = 0; j < k; j++) {
                        const y = vz.flip ? d / 2 + j * step : H - d / 2 - j * step
                        c.fillStyle = vz.css(col, (0.35 + 0.6 * (1 - j / Math.max(1, k))).toFixed(2))
                        cv.block(c, x - d / 2, y - d / 2, d, d)
                    }
                }
            }
        }
    }
}
