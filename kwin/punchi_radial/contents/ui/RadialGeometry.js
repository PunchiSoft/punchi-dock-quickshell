// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

var MAX_DOTS = 9

function clamp(value, lo, hi) {
    return Math.max(lo, Math.min(hi, value))
}

// Balanced pagination: for N > 0 and capacity C, P = ceil(N/C), q = floor(N/P), r = N % P.
// Page p (0-based) starts at p*q + min(p, r) with q + (p < r ? 1 : 0) entries.
function pageLayout(totalCount, capacity) {
    var n = Math.max(0, Math.floor(Number(totalCount) || 0))
    var c = Math.max(1, Math.floor(Number(capacity) || 8))
    if (n === 0)
        return { total: 0, capacity: c, pageCount: 0, q: 0, r: 0 }
    var p = Math.ceil(n / c)
    var q = Math.floor(n / p)
    var r = n % p
    return { total: n, capacity: c, pageCount: p, q: q, r: r }
}

function pageRange(totalCount, capacity, pageIndex) {
    var layout = pageLayout(totalCount, capacity)
    if (layout.pageCount === 0)
        return { start: 0, count: 0, pageIndex: 0, pageCount: 0 }
    var p = clamp(Math.floor(Number(pageIndex) || 0), 0, layout.pageCount - 1)
    var start = p * layout.q + Math.min(p, layout.r)
    var count = layout.q + (p < layout.r ? 1 : 0)
    return { start: start, count: count, pageIndex: p, pageCount: layout.pageCount }
}

function pageForGlobalIndex(totalCount, capacity, globalIndex) {
    var layout = pageLayout(totalCount, capacity)
    if (layout.pageCount === 0)
        return { pageIndex: 0, localIndex: -1, start: 0, count: 0, pageCount: 0 }
    var idx = clamp(Math.floor(Number(globalIndex) || 0), 0, layout.total - 1)
    var largePageSize = layout.q + 1
    var largeBoundary = layout.r * largePageSize
    var p
    if (idx < largeBoundary) {
        p = Math.floor(idx / largePageSize)
    } else {
        p = layout.r + Math.floor((idx - largeBoundary) / layout.q)
    }
    var range = pageRange(layout.total, layout.capacity, p)
    return {
        pageIndex: range.pageIndex,
        localIndex: idx - range.start,
        start: range.start,
        count: range.count,
        pageCount: range.pageCount
    }
}

function globalIndexForSlot(totalCount, capacity, pageIndex, localIndex) {
    var range = pageRange(totalCount, capacity, pageIndex)
    var slot = Math.floor(Number(localIndex))
    if (range.count <= 0 || slot < 0 || slot >= range.count)
        return -1
    return range.start + slot
}

// First sector sits at 12 o'clock (-pi/2), increasing clockwise.
function sectorGeometry(slotIndex, sectorCount) {
    var count = Math.max(1, Math.floor(Number(sectorCount) || 1))
    var idx = clamp(Math.floor(Number(slotIndex) || 0), 0, count - 1)
    var step = (2 * Math.PI) / count
    var centerAngle = -Math.PI / 2 + idx * step
    return {
        slotIndex: idx,
        sectorCount: count,
        stepAngle: step,
        centerAngle: centerAngle,
        startAngle: centerAngle - step / 2,
        endAngle: centerAngle + step / 2,
        ux: Math.cos(centerAngle),
        uy: Math.sin(centerAngle)
    }
}

// Rest angle that places local slot s at twelve o'clock. n is the page's sector
// count, never the capacity setting. Zero for an empty or single-sector page.
function restAngleForSlot(slotIndex, sectorCount) {
    var n = Math.floor(Number(sectorCount) || 0)
    if (n <= 1)
        return 0
    var s = Math.floor(Number(slotIndex) || 0)
    if (s < 0 || s >= n)
        return 0
    return -s * (2 * Math.PI) / n
}

// Nearest 2π-equivalent of restAngle to the displayed angle. An exact half-turn
// uses tieSign: positive is clockwise (Qt-positive), negative is counterclockwise.
function nearestEquivalentAngle(displayed, restAngle, tieSign) {
    var twoPi = 2 * Math.PI
    var pi = Math.PI
    var from = Number(displayed)
    var rest = Number(restAngle)
    if (!Number.isFinite(from))
        from = 0
    if (!Number.isFinite(rest))
        rest = 0
    var nearest = rest + Math.round((from - rest) / twoPi) * twoPi
    var delta = nearest - from
    if (Math.abs(Math.abs(delta) - pi) <= 1e-6)
        return from + (Number(tieSign) < 0 ? -pi : pi)
    return nearest
}

// Pure hit test against the fixed ring geometry (independent of animated icon hop).
// rotation is the displayed ring angle in radians; omitted or zero keeps the
// original path. Returns -1 inside the central dead zone or outside the outer ring.
function hitTestSector(x, y, cx, cy, innerRadius, outerRadius, sectorCount, rotation) {
    var count = Math.floor(Number(sectorCount) || 0)
    if (count <= 0 || outerRadius <= innerRadius || innerRadius < 0)
        return -1
    var rot = Number(rotation)
    if (Number.isFinite(rot) && rot !== 0) {
        var c = Math.cos(rot)
        var s = Math.sin(rot)
        var dx0 = x - cx
        var dy0 = y - cy
        x = cx + c * dx0 + s * dy0
        y = cy - s * dx0 + c * dy0
    }
    var dx = x - cx
    var dy = y - cy
    var dist = Math.hypot(dx, dy)
    if (dist < innerRadius || dist > outerRadius)
        return -1
    if (count === 1)
        return 0
    var step = (2 * Math.PI) / count
    var origin = -Math.PI / 2 - step / 2
    var theta = Math.atan2(dy, dx)
    var shifted = theta - origin
    var twoPi = 2 * Math.PI
    shifted = ((shifted % twoPi) + twoPi) % twoPi
    var slot = Math.floor(shifted / step)
    return slot >= count ? 0 : slot
}

// Compute logical ring metrics bounded to screenGeometry so the ring never clips
// even on narrow/portrait screens, enlarged text, or maximum radial hop.
function computeMetrics(screenWidth, screenHeight, gridUnit, sizeMode) {
    var gu = Math.max(12, Number(gridUnit) || 18)
    var minScreen = Math.max(240, Math.min(Number(screenWidth) || 1280, Number(screenHeight) || 720))
    var targetOuter
    var iconRatio
    if (sizeMode === "small") {
        targetOuter = gu * 11.2
        iconRatio = 2.6
    } else if (sizeMode === "large") {
        targetOuter = gu * 16.0
        iconRatio = 3.8
    } else {
        targetOuter = gu * 13.6
        iconRatio = 3.2
    }
    var hopDistance = Math.round(gu * 0.3)
    var outerMargin = Math.max(hopDistance + Math.round(gu * 0.75), Math.round(gu * 1.1))
    var maxOuter = Math.max(gu * 7.5, Math.floor(minScreen * 0.44) - outerMargin)
    var outerRadius = Math.round(Math.min(targetOuter, maxOuter))
    var innerRadius = Math.round(outerRadius * 0.46)
    var bandWidth = outerRadius - innerRadius
    var iconSize = Math.round(clamp(gu * iconRatio, gu * 1.8, bandWidth * 0.58))
    var iconRadius = Math.round(innerRadius + bandWidth * 0.48)
    var closeSize = Math.round(clamp(gu * 1.25, 20, 28))
    var closeRadius = Math.round(outerRadius - closeSize * 0.55 - 4)
    var canvasSide = Math.round((outerRadius + outerMargin) * 2)
    return {
        outerRadius: outerRadius,
        innerRadius: innerRadius,
        iconRadius: iconRadius,
        closeRadius: closeRadius,
        closeSize: closeSize,
        iconSize: iconSize,
        hopDistance: hopDistance,
        outerMargin: outerMargin,
        canvasSide: canvasSide,
        center: Math.round(canvasSide / 2)
    }
}

// Build an SVG path string for one annular sector (or full ring when sectorCount === 1).
function sectorArcPath(cx, cy, innerRadius, outerRadius, slotIndex, sectorCount) {
    var count = Math.max(1, Math.floor(Number(sectorCount) || 1))
    if (count === 1) {
        // Full annulus: outer circle CW + inner circle CCW (even-odd fill).
        var rOut = outerRadius
        var rIn = innerRadius
        return "M " + (cx - rOut).toFixed(2) + " " + cy.toFixed(2)
            + " A " + rOut.toFixed(2) + " " + rOut.toFixed(2) + " 0 1 0 " + (cx + rOut).toFixed(2) + " " + cy.toFixed(2)
            + " A " + rOut.toFixed(2) + " " + rOut.toFixed(2) + " 0 1 0 " + (cx - rOut).toFixed(2) + " " + cy.toFixed(2)
            + " Z "
            + "M " + (cx - rIn).toFixed(2) + " " + cy.toFixed(2)
            + " A " + rIn.toFixed(2) + " " + rIn.toFixed(2) + " 0 1 1 " + (cx + rIn).toFixed(2) + " " + cy.toFixed(2)
            + " A " + rIn.toFixed(2) + " " + rIn.toFixed(2) + " 0 1 1 " + (cx - rIn).toFixed(2) + " " + cy.toFixed(2)
            + " Z"
    }
    var g = sectorGeometry(slotIndex, count)
    // Small angular inset gives crisp separation between adjacent sectors.
    var gap = count >= 8 ? 0.014 : 0.018
    var a0 = g.startAngle + gap
    var a1 = g.endAngle - gap
    var largeArc = (a1 - a0) > Math.PI ? 1 : 0
    var x0Out = cx + outerRadius * Math.cos(a0)
    var y0Out = cy + outerRadius * Math.sin(a0)
    var x1Out = cx + outerRadius * Math.cos(a1)
    var y1Out = cy + outerRadius * Math.sin(a1)
    var x1In = cx + innerRadius * Math.cos(a1)
    var y1In = cy + innerRadius * Math.sin(a1)
    var x0In = cx + innerRadius * Math.cos(a0)
    var y0In = cy + innerRadius * Math.sin(a0)
    return "M " + x0Out.toFixed(2) + " " + y0Out.toFixed(2)
        + " A " + outerRadius.toFixed(2) + " " + outerRadius.toFixed(2) + " 0 " + largeArc + " 1 " + x1Out.toFixed(2) + " " + y1Out.toFixed(2)
        + " L " + x1In.toFixed(2) + " " + y1In.toFixed(2)
        + " A " + innerRadius.toFixed(2) + " " + innerRadius.toFixed(2) + " 0 " + largeArc + " 0 " + x0In.toFixed(2) + " " + y0In.toFixed(2)
        + " Z"
}

// Capped sliding window of central page dots. Hidden (empty array) when pageCount <= 1.
function visibleDots(pageCount, activePage, maxDots) {
    var total = Math.max(0, Math.floor(Number(pageCount) || 0))
    if (total <= 1)
        return []
    var cap = Math.max(3, Math.floor(Number(maxDots) || MAX_DOTS))
    var active = clamp(Math.floor(Number(activePage) || 0), 0, total - 1)
    var windowSize = Math.min(total, cap)
    var start = clamp(active - Math.floor(windowSize / 2), 0, total - windowSize)
    var result = []
    for (var i = 0; i < windowSize; ++i) {
        var page = start + i
        var isEdgeClamped = (i === 0 && start > 0) || (i === windowSize - 1 && start + windowSize < total)
        result.push({
            page: page,
            active: page === active,
            compact: isEdgeClamped
        })
    }
    return result
}
