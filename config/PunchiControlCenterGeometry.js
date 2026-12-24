// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// One source for the control-centre size profiles, the Auto fractions and the
// custom range. The settings UI, the profile validator and the top-panel view
// all read these limits instead of repeating numbers.
.import "PunchiDefaultProfile.js" as PunchiDefaultProfile

// The stored mode is always the last explicit profile; "custom" is an effective
// mode derived from controlCenterCustom and never a stored selector value.
const layouts = ["compact", "split"]
const secondaryWidthUnits = 18

function validLayout(value) { return layouts.indexOf(value) >= 0 }

const modes = ["auto", "small", "medium", "large", "full"]
const profiles = {
    small: {widthUnits: 17, maximumHeightUnits: 16, singleColumn: true},
    medium: {widthUnits: 21, maximumHeightUnits: 24, singleColumn: false},
    large: {widthUnits: 26, maximumHeightUnits: 32, singleColumn: false},
    full: {widthUnits: 21, maximumHeightUnits: Infinity, singleColumn: false},
    custom: {widthUnits: 21, maximumHeightUnits: Infinity, singleColumn: false}
}
// Auto picks the largest profile whose width fits one third of the available
// width and whose whole popup (content plus tail/insets and the anchor gap)
// fits two thirds of the height under the anchor.
const auto = {widthFraction: 1 / 3, heightFraction: 2 / 3}
const custom = {baseWidthUnits: 21}
const scaleRange = PunchiDefaultProfile.limits.controlCenterScale

// Usable rectangle for the popup: the screen minus the reserved edges, with the
// top edge kept separate so a caller never subtracts the top-panel anchor twice.
function workArea(width, height, left, right, bottom, top) {
    const safeTop = Math.max(0, top || 0)
    return {
        x: Math.max(0, left || 0),
        y: safeTop,
        width: Math.max(0, width - Math.max(0, left || 0) - Math.max(0, right || 0)),
        height: Math.max(0, height - safeTop - Math.max(0, bottom || 0))
    }
}

function validMode(mode) {
    return modes.indexOf(mode) >= 0
}

function effectiveMode(mode, customActive) {
    if (customActive) return "custom"
    return validMode(mode) ? mode : "auto"
}

function clampScale(value) {
    const number = Number.isFinite(value) ? Math.round(value) : scaleRange.minimum
    return Math.max(scaleRange.minimum, Math.min(scaleRange.maximum, number))
}

function chooseAuto(availableWidth, availableBelowAnchor, gridUnit, chromeHeight, anchorGap) {
    const width = Math.max(0, availableWidth)
    const below = Math.max(0, availableBelowAnchor)
    const chrome = Math.max(0, chromeHeight) + Math.max(0, anchorGap)
    for (const candidate of ["large", "medium", "small"]) {
        const profile = profiles[candidate]
        const profileWidth = profile.widthUnits * gridUnit
        const profileHeight = profile.maximumHeightUnits * gridUnit + chrome
        if (profileWidth <= width * auto.widthFraction
                && profileHeight <= below * auto.heightFraction)
            return candidate
    }
    return "small"
}

// Resolve a stored mode into the popup width, the card's maximum height, the
// fill rule and the connectivity layout. `availableBelowAnchor` is the space
// between the trigger bottom and the usable bottom edge, margins included;
// `chromeHeight` is the tail plus the popup's two insets, and `anchorGap` is the
// space between the anchor and the popup. Each is subtracted once here.
// `headerReserve` is optional space inside the popup body above the scrollable
// card (for example `controlCenterHeader`), subtracted from `contentHeight`
// without altering the documented tail+insets Auto threshold.
function resolve(mode, customActive, scale, availableWidth, availableBelowAnchor,
                 gridUnit, chromeHeight, anchorGap, layout, columnGap, headerReserve) {
    const effective = effectiveMode(mode, customActive)
    const contentHeight = Math.max(0, Math.max(0, availableBelowAnchor)
        - Math.max(0, anchorGap) - Math.max(0, chromeHeight)
        - Math.max(0, headerReserve || 0))
    let resolvedMode = effective
    let profile = profiles[effective] || profiles.small
    if (effective === "auto") {
        resolvedMode = chooseAuto(availableWidth, availableBelowAnchor, gridUnit,
            chromeHeight, anchorGap)
        profile = profiles[resolvedMode]
    }
    const profileWidthUnits = effective === "custom"
        ? custom.baseWidthUnits * clampScale(scale) / 100 : profile.widthUnits
    const popupWidth = Math.max(0, Math.min(profileWidthUnits * gridUnit,
        Math.max(0, availableWidth)))
    const gap = Math.max(0, columnGap || 0)
    const secondaryWidth = secondaryWidthUnits * gridUnit
    // Design B ("split") now hosts the integrated Notifications section
    // vertically beneath the controls in one unified card (same width as A).
    const split = layout === "split"
    let maximumContentHeight = contentHeight
    if (effective !== "full" && effective !== "custom")
        maximumContentHeight = Math.min(profile.maximumHeightUnits * gridUnit, contentHeight)
    return {
        mode: effective,
        resolvedMode: resolvedMode,
        popupWidth: popupWidth,
        primaryWidth: popupWidth,
        secondaryWidth: secondaryWidth,
        split: split,
        maximumContentHeight: maximumContentHeight,
        fillHeight: effective === "full",
        singleColumn: resolvedMode === "small",
        availableContentHeight: contentHeight,
        customScale: clampScale(scale)
    }
}
