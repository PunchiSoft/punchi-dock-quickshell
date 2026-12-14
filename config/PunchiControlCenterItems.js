// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const ids = ["wifi", "bluetooth", "dnd", "brightness", "volume", "media", "storage", "clipboard", "energy", "desktopPeek", "display", "airplane", "hotspot"]
const modes = ["auto", "shown", "disabled"]
const maximumQuickApps = 10

function validQuickAppId(id) {
    return typeof id === "string" && id.length > 0 && id.length <= 255
        && /^[A-Za-z0-9_][A-Za-z0-9_.-]*\.desktop$/.test(id)
}

function validQuickApps(list) {
    return Array.isArray(list) && list.length <= maximumQuickApps
        && list.every(id => validQuickAppId(id)) && new Set(list).size === list.length
}

function normalizeQuickApps(list) {
    if (!Array.isArray(list)) return []
    const out = []
    for (let i = 0; i < list.length && out.length < maximumQuickApps; ++i) {
        const id = String(list[i] || "").trim()
        if (validQuickAppId(id) && out.indexOf(id) < 0)
            out.push(id)
    }
    return out
}

function valid(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false
    return Object.keys(value).every(id => ids.indexOf(id) >= 0
        && modes.indexOf(value[id]) >= 0)
}

function mode(value, id) {
    return valid(value) && value[id] !== undefined ? value[id] : "auto"
}

function visible(value, showAll, id, relevant) {
    const selected = mode(value, id)
    return selected !== "disabled" && (showAll || selected === "shown" || relevant)
}

function forced(value, showAll, id) {
    return mode(value, id) !== "disabled" && (showAll || mode(value, id) === "shown")
}
