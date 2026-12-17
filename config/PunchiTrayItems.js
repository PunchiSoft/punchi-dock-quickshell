// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const modes = ["auto", "shown", "hidden"]
const maximumEntries = 128
const maximumKeyLength = 128
const genericItemIdPattern = /^(?:chrome_status_icon_\d+|appindicator\d*)$/i
const ephemeralBusNamePattern = /^:\d+\.\d+$/

function unsafeKey(key) {
    return key === "__proto__" || key === "constructor" || key === "prototype"
}

function isGenericItemId(value) {
    return genericItemIdPattern.test(value)
}

function stableTitleLabel(title, toolTipTitle) {
    const rawTitle = typeof title === "string" ? title.trim() : ""
    if (rawTitle.length > 0 && !ephemeralBusNamePattern.test(rawTitle))
        return rawTitle
    const rawToolTip = typeof toolTipTitle === "string" ? toolTipTitle.trim() : ""
    if (rawToolTip.length > 0 && !ephemeralBusNamePattern.test(rawToolTip))
        return rawToolTip
    return ""
}

function normalizeKey(itemId, title, toolTipTitle) {
    const rawId = typeof itemId === "string" ? itemId.trim() : ""
    const fallbackTitle = stableTitleLabel(title, toolTipTitle)
    const preferred = rawId.length > 0 && (!isGenericItemId(rawId) || fallbackTitle.length === 0)
        ? rawId : fallbackTitle
    let key = preferred
        .replace(/[\u0000-\u001f\u007f]/g, "")
        .trim()
        .toLowerCase()
    if (key.endsWith("_org.kde.discovernotifier"))
        key = "org.kde.discovernotifier"
    if (key.length > maximumKeyLength)
        key = key.slice(0, maximumKeyLength)
    return unsafeKey(key) ? "" : key
}

function validKey(key) {
    if (typeof key !== "string" || key.length === 0 || key.length > maximumKeyLength)
        return false
    if (unsafeKey(key) || /[\u0000-\u001f\u007f]/.test(key))
        return false
    return key === key.trim().toLowerCase()
}

function valid(value) {
    if (value === null || typeof value !== "object" || Array.isArray(value))
        return false
    const keys = Object.keys(value)
    if (keys.length > maximumEntries)
        return false
    for (let i = 0; i < keys.length; ++i) {
        const key = keys[i]
        if (!validKey(key) || modes.indexOf(value[key]) < 0)
            return false
    }
    return true
}

function normalize(value) {
    const result = {}
    if (value === null || typeof value !== "object" || Array.isArray(value))
        return result
    const keys = Object.keys(value)
    let count = 0
    for (let i = 0; i < keys.length && count < maximumEntries; ++i) {
        const rawKey = keys[i]
        const key = normalizeKey(rawKey, "")
        const modeValue = value[rawKey]
        if (key.length === 0 || modes.indexOf(modeValue) < 0 || modeValue === "auto")
            continue
        if (!Object.prototype.hasOwnProperty.call(result, key)) {
            result[key] = modeValue
            ++count
        }
    }
    return result
}

function mode(modesMap, key) {
    if (!validKey(key) || !valid(modesMap))
        return "auto"
    const selected = Object.prototype.hasOwnProperty.call(modesMap, key) ? modesMap[key] : undefined
    return modes.indexOf(selected) >= 0 ? selected : "auto"
}

function isPassiveStatus(status) {
    return String(status || "Active").trim().toLowerCase() === "passive"
}

function isVisibleInBar(modesMap, key, status) {
    const selected = mode(modesMap, key)
    if (selected === "shown")
        return true
    if (selected === "hidden")
        return false
    return !isPassiveStatus(status)
}
