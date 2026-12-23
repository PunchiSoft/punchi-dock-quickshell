// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// The two selectable window-preview geometries. The default grows both axes,
// like the recent dock prototype; the alternative keeps the magnified icon
// height and grows only in width. Pure functions keep the policy testable
// without loading a dock or a capture provider.
const geometries = ["both", "width", "off"]
const minimumAspect = 1.1
const maximumAspect = 2.4
const fallbackAspect = 16 / 9

function validGeometry(value) {
    return geometries.indexOf(value) >= 0
}

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value))
}

function boundedAspect(value) {
    return Number.isFinite(value) && value > 0
        ? clamp(value, minimumAspect, maximumAspect) : fallbackAspect
}

// `available` is the screen rectangle in the same local coordinate space as
// `start`; `start` is the rendered icon rectangle at the moment the morph
// begins. Returns null when the usable frame would be smaller than the theme
// minimum, so the caller keeps the normal icon.
function targetRect(start, sourceAspect, available, edge, geometry, metrics, reserveBottom) {
    if (!start || !available || !metrics || !validGeometry(geometry) || geometry === "off") return null
    if (!(start.width > 0) || !(start.height > 0)
            || !(available.width > 0) || !(available.height > 0)) return null
    const extraBottom = Number.isFinite(reserveBottom) && reserveBottom > 0 ? reserveBottom : 0
    const aspect = boundedAspect(sourceAspect)
    const maximumWidth = Math.min(metrics.preferredWidth,
        metrics.maximumWidth, available.width)
    const verticalLimit = (edge === "top"
        ? available.y + available.height - start.y
        : start.y + start.height - available.y) - extraBottom
    if (!(maximumWidth > 0) || !(verticalLimit > 0)) return null

    let width = maximumWidth
    let height = width / aspect
    if (geometry === "both") {
        const heightLimitedWidth = verticalLimit * aspect
        if (heightLimitedWidth < width) {
            width = heightLimitedWidth
            height = width / aspect
        }
    } else {
        // Freeze the icon's magnified visual height and let the frame follow the
        // captured aspect. The frame is narrower than the default, but the whole
        // window remains visible without a letterboxed strip.
        height = Math.max(0, start.height - extraBottom)
        width = Math.min(maximumWidth, Math.max(start.width, height * aspect))
        if (width < start.width) return null
    }
    if (geometry === "both"
            && (width < metrics.minimumWidth || height < metrics.minimumHeight)) return null
    // Multi-window carousels need room for side arrows, close button, and the
    // bottom indicator strip without overlapping hit areas (A16).
    if (extraBottom > 0) {
        const minGroupWidth = metrics.minimumGroupWidth > 0 ? metrics.minimumGroupWidth : 128
        const minGroupHeight = metrics.minimumGroupHeight > 0 ? metrics.minimumGroupHeight : 64
        if (width < minGroupWidth || height < minGroupHeight) return null
    }

    const center = start.x + start.width / 2
    const totalHeight = height + extraBottom
    const x = clamp(center - width / 2,
        available.x, available.x + available.width - width)
    const y = edge === "top" ? start.y : start.y + start.height - totalHeight
    return {
        x: x,
        y: clamp(y, available.y, available.y + available.height - totalHeight),
        width: width,
        height: totalHeight
    }
}

// Space a target frame takes on each side of the icon centre. The dock grows by
// their sum and moves its own origin by the left amount, so the hovered icon
// keeps its screen position while the neighbours yield exactly the frame's
// width.
function sideExtra(start, target, progress) {
    if (!start || !target) return {left: 0, right: 0}
    const amount = clamp(progress, 0, 1)
    const center = start.x + start.width / 2
    return {
        left: Math.max(0, center - start.width / 2 - target.x) * amount,
        right: Math.max(0, target.x + target.width - (center + start.width / 2)) * amount
    }
}
