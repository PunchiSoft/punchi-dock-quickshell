// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library
.import "PunchiControlCenterItems.js" as LegacyItems

const ids = [...LegacyItems.ids.filter(id => id !== "dnd" && id !== "airplane" && id !== "hotspot"), "keyboard", "keylocks", "kdeconnect", "vault", "camera", "printers"]
const settingsIds = [...ids, "dnd", "notifications"]
const modes = ["auto", "shown", "hidden"]

function valid(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
        && Object.keys(value).every(id => settingsIds.indexOf(id) >= 0 && modes.indexOf(value[id]) >= 0)
}
function mode(value, id) { return valid(value) && value[id] !== undefined ? value[id] : "auto" }
function migrate(legacy) {
    const result = {}
    if (LegacyItems.valid(legacy))
        for (const id of Object.keys(legacy)) result[id] = legacy[id] === "disabled" ? "hidden" : legacy[id]
    return result
}
function inPanel(value, showAll, id, relevant) {
    if (id === "dnd") return false
    const selected = mode(value, id)
    return showAll || selected === "shown" || (selected === "auto" && relevant)
}
function capacity(width, buttonWidth, spacing) {
    return Math.max(0, Math.floor(Math.max(0, width) / Math.max(1, buttonWidth + spacing)))
}

function symbolicIcon(name) {
    return name.endsWith("-symbolic") ? name : name + "-symbolic"
}

// Only contextual media uses exclusive Automatic placement so a split control
// centre does not reserve an empty media column when media is shown on the
// panel; pinned action tiles remain anchored in Control Centre.
function centreOmissions(value, visibleIds) {
    const result = {}
    if (mode(value, "media") === "auto" && visibleIds.indexOf("media") >= 0)
        result.media = true
    return result
}
