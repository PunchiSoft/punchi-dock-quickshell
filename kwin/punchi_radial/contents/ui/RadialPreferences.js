// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

var SCHEMA_VERSION = 1

var VALID_SIZES = ["small", "normal", "large"]
var VALID_CAPACITIES = [6, 8, 10]
var VALID_HOVER_ANIMATIONS = ["none", "individual", "pulse", "bounce", "radialHop"]
var VALID_RING_MODES = ["fixed", "rotating"]

var DEFAULTS = {
    version: SCHEMA_VERSION,
    size: "normal",
    capacity: 8,
    hoverAnimation: "radialHop",
    showApplicationName: true,
    showWindowTitle: true,
    showPageDots: true,
    animatePageTransitions: true,
    animateCenterTransitions: true,
    ringMode: "fixed"
}

function normalizeString(value, allowed, fallback) {
    if (typeof value !== "string")
        return fallback
    var trimmed = value.trim()
    return allowed.indexOf(trimmed) >= 0 ? trimmed : fallback
}

function normalizeCapacity(value) {
    var num = Number(value)
    if (!Number.isInteger(num))
        return DEFAULTS.capacity
    return VALID_CAPACITIES.indexOf(num) >= 0 ? num : DEFAULTS.capacity
}

function normalizeBool(value, fallback) {
    if (typeof value === "boolean")
        return value
    if (typeof value === "string") {
        var lower = value.trim().toLowerCase()
        if (lower === "true" || lower === "1")
            return true
        if (lower === "false" || lower === "0")
            return false
    }
    return fallback
}

function normalizePreferences(raw) {
    if (!raw || typeof raw !== "object") {
        return {
            version: DEFAULTS.version,
            size: DEFAULTS.size,
            capacity: DEFAULTS.capacity,
            hoverAnimation: DEFAULTS.hoverAnimation,
            showApplicationName: DEFAULTS.showApplicationName,
            showWindowTitle: DEFAULTS.showWindowTitle,
            showPageDots: DEFAULTS.showPageDots,
            animatePageTransitions: DEFAULTS.animatePageTransitions,
            animateCenterTransitions: DEFAULTS.animateCenterTransitions,
            ringMode: DEFAULTS.ringMode
        }
    }
    var ver = Number(raw.version)
    if (!Number.isInteger(ver) || ver < 1 || ver > SCHEMA_VERSION) {
        // Reject future or corrupt schema versions safely by falling back to defaults.
        return normalizePreferences(null)
    }
    return {
        version: ver,
        size: normalizeString(raw.size, VALID_SIZES, DEFAULTS.size),
        capacity: normalizeCapacity(raw.capacity),
        hoverAnimation: normalizeString(raw.hoverAnimation, VALID_HOVER_ANIMATIONS, DEFAULTS.hoverAnimation),
        showApplicationName: normalizeBool(raw.showApplicationName, DEFAULTS.showApplicationName),
        showWindowTitle: normalizeBool(raw.showWindowTitle, DEFAULTS.showWindowTitle),
        showPageDots: normalizeBool(raw.showPageDots, DEFAULTS.showPageDots),
        animatePageTransitions: normalizeBool(raw.animatePageTransitions, DEFAULTS.animatePageTransitions),
        animateCenterTransitions: normalizeBool(raw.animateCenterTransitions, DEFAULTS.animateCenterTransitions),
        ringMode: normalizeString(raw.ringMode, VALID_RING_MODES, DEFAULTS.ringMode)
    }
}
