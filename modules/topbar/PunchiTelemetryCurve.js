// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// A harmonic-mean slope is zero at a turn and bounded by twice either
// neighbouring secant. Each cubic therefore stays within its sample range.
function slope(a, b) {
    return a * b > 0 ? 2 * a * b / (a + b) : 0
}

function paths(samples, metric, width, height, windowMs, gapMs) {
    let stroke = ""
    let fill = ""
    let points = []
    function flush() {
        if (!points.length) return
        const first = points[0]
        let path = "M" + first.x + " " + first.y
        for (let i = 1; i < points.length; ++i) {
            const a = points[i - 1]
            const b = points[i]
            if (points.length === 2) {
                path += "L" + b.x + " " + b.y
                continue
            }
            const dx = (b.x - a.x) / 3
            const start = i === 1 ? b.rate : slope(a.rate, b.rate)
            const end = i + 1 === points.length ? b.rate : slope(b.rate, points[i + 1].rate)
            path += "C" + (a.x + dx) + " " + (a.y + dx * start)
                + " " + (b.x - dx) + " " + (b.y - dx * end) + " " + b.x + " " + b.y
        }
        stroke += path
        if (points.length > 1)
            fill += path + "L" + points[points.length - 1].x + " " + height + "L" + first.x + " " + height + "Z"
        points = []
    }
    for (const s of samples) {
        const value = s[metric]
        if (!Number.isFinite(value) || value < 0 || value > 100 || !Number.isFinite(s.age)
                || s.age < 0 || s.age > windowMs || width <= 0) {
            flush()
            continue
        }
        const x = width * (1 - s.age / windowMs)
        const y = height * (1 - value / 100)
        const last = points[points.length - 1]
        if (last && (last.age - s.age > gapMs || x <= last.x)) flush()
        points.push({x, y, age: s.age, rate: points.length ? (y - last.y) / (x - last.x) : 0})
    }
    flush()
    return { stroke, fill }
}
