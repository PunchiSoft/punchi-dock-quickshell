// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Pure helpers for physical audio output transport classification,
// virtual/DSP node exclusion, and list normalization.

function isVirtualOrDspNode(name, props) {
    const lower = String(name || "").trim().toLowerCase()
    if (!lower) return true
    if (lower.startsWith("punchi.") || lower === "auto_null"
            || lower.indexOf("null-sink") >= 0 || lower.indexOf("dummy") >= 0)
        return true
    if (props && typeof props === "object") {
        if (String(props["node.virtual"] || "").toLowerCase() === "true")
            return true
        if (String(props["media.role"] || "").toUpperCase() === "DSP")
            return true
    }
    return false
}

function iconNameForTransport(transport, muted, percent, fallbackIcon) {
    if (muted || percent <= 0)
        return "audio-volume-muted"
    const t = String(transport || "").toLowerCase()
    if (t === "jack" || t === "bluetooth")
        return "audio-headphones"
    if (t === "usb")
        return "audio-headset"
    if (t === "hdmi")
        return "video-display"
    const fb = String(fallbackIcon || "").toLowerCase()
    if (fb.indexOf("headset") >= 0) return "audio-headset"
    if (fb.indexOf("headphone") >= 0) return "audio-headphones"
    if (fb.indexOf("display") >= 0) return "video-display"
    return percent < 34 ? "audio-volume-low"
        : percent < 67 ? "audio-volume-medium" : "audio-volume-high"
}

function transportLabel(transport) {
    switch (String(transport || "").toLowerCase()) {
    case "jack": return "3.5 mm"
    case "speaker": return "Internal"
    case "hdmi": return "HDMI"
    case "usb": return "USB"
    case "bluetooth": return "Bluetooth"
    default: return "Audio"
    }
}

function toList(value) {
    if (Array.isArray(value))
        return value
    if (!value || typeof value !== "object" || typeof value.length !== "number")
        return []
    const out = []
    for (let i = 0; i < value.length; ++i)
        out.push(value[i])
    return out
}

function hasDuplicateFriendlyName(list, name) {
    const items = toList(list)
    if (items.length === 0 || !name) return false
    let count = 0
    for (let i = 0; i < items.length; ++i) {
        if (items[i] && items[i].friendlyName === name)
            ++count
        if (count > 1) return true
    }
    return false
}
