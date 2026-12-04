// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library
.import "PunchiControlCenterItems.js" as LegacyItems

const ids = LegacyItems.ids.concat(["clipboard"])
const modes = ["auto", "shown", "hidden"]

function valid(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
        && Object.keys(value).every(id => ids.indexOf(id) >= 0 && modes.indexOf(value[id]) >= 0)
}
function mode(value, id) { return valid(value) && value[id] !== undefined ? value[id] : "auto" }
function migrate(legacy) {
    const result = {}
    if (LegacyItems.valid(legacy))
        for (const id of Object.keys(legacy)) result[id] = legacy[id] === "disabled" ? "hidden" : legacy[id]
    return result
}
function inPanel(value, showAll, id, relevant) {
    const selected = mode(value, id)
    return showAll || selected === "shown" || (selected === "auto" && relevant)
}
function capacity(width, buttonWidth, spacing) {
    return Math.max(0, Math.floor(Math.max(0, width) / Math.max(1, buttonWidth + spacing)))
}

function symbolicIcon(name) {
    return name.endsWith("-symbolic") ? name : name + "-symbolic"
}

// Only contextual controls currently use exclusive Automatic placement.
function centreOmissions(value, visibleIds) {
    const result = {}
    for (const id of ["media", "dnd", "storage", "clipboard", "energy"])
        if (mode(value,id) === "auto" && visibleIds.indexOf(id) >= 0) result[id] = true
    return result
}
