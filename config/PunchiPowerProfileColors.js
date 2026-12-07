// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Semantic color token identifiers configurable for Power Save, Balanced,
// and Performance profiles across Dashboard and Control Centre Energy tiles.
const colorIds = ["normal", "blue", "red", "amber", "green"]

function validColor(value) {
    return colorIds.indexOf(value) >= 0
}

function defaultColorForProfile(profileId) {
    if (profileId === "power-saver") return "blue"
    if (profileId === "performance") return "red"
    return "normal"
}

function colorIdForProfile(profileId, enabled, saverColor, balancedColor, performanceColor) {
    if (!enabled) return "normal"
    if (profileId === "power-saver")
        return validColor(saverColor) ? saverColor : "blue"
    if (profileId === "balanced")
        return validColor(balancedColor) ? balancedColor : "normal"
    if (profileId === "performance")
        return validColor(performanceColor) ? performanceColor : "red"
    return "normal"
}

function hasTint(colorId) {
    return colorId !== "normal" && validColor(colorId)
}

function resolveThemeColor(colorId, theme) {
    if (!theme) return "transparent"
    switch (colorId) {
    case "blue": return theme.highlightColor
    case "red": return theme.negativeTextColor
    case "amber": return theme.neutralTextColor
    case "green": return theme.positiveTextColor
    default: return theme.textColor
    }
}
