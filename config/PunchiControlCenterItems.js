// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const ids = ["wifi", "bluetooth", "dnd", "brightness", "volume", "media", "storage", "clipboard", "energy", "desktopPeek"]
const modes = ["auto", "shown", "disabled"]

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
