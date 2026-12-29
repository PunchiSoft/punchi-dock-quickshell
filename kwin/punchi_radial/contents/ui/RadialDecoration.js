// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

var AURORAE_PREFIX = "__aurorae__svg__"

function parseAuroraeThemeName(library, theme) {
    var lib = String(library || "").trim()
    if (lib !== "org.kde.kwin.aurorae.v2" && lib !== "org.kde.kwin.aurorae")
        return ""
    var rawTheme = String(theme || "").trim()
    if (rawTheme.indexOf(AURORAE_PREFIX) !== 0)
        return ""
    var themeName = rawTheme.slice(AURORAE_PREFIX.length)
    if (themeName.length === 0 || themeName === "." || themeName === ".."
            || themeName.indexOf("/") >= 0 || themeName.indexOf("\\") >= 0) {
        return ""
    }
    return themeName
}

function urlToLocalPath(urlValue) {
    var raw = String(urlValue || "").trim()
    if (raw.length === 0)
        return ""
    if (raw.indexOf("file://") === 0) {
        try {
            return decodeURIComponent(raw.slice(7))
        } catch (err) {
            return ""
        }
    }
    return raw.charAt(0) === "/" ? raw : ""
}

function clampButtonDimension(value, fallback) {
    var fb = Number.isInteger(fallback) ? fallback : 16
    var num = Number(value)
    if (!Number.isFinite(num))
        return fb
    return Math.max(8, Math.min(64, Math.round(num)))
}
