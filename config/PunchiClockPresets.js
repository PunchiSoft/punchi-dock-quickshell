// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Stable identifiers for the clock preferences. A profile stores these values;
// the settings labels and the rendered text live in the view layer. New
// identifiers must be added here, in the profile validation and in the settings
// selector together.

const timeSystem = "system"
const time24 = "24h"
const time24Seconds = "24h-seconds"
const dateSystem = "system"
const dateNumericShort = "numeric-short"
const dateNumericLong = "numeric-long"
const dateNamedShort = "named-short"
const dateNamedAbbreviated = "named-abbreviated"
const dateNamedLong = "named-long"
const dateHidden = "hidden"

const timePresets = [timeSystem, time24, time24Seconds]
const datePresets = [dateSystem, dateNumericShort, dateNumericLong,
    dateNamedAbbreviated, dateNamedShort, dateNamedLong, dateHidden]

function validTimePreset(value) {
    return typeof value === "string" && timePresets.indexOf(value) >= 0
}

function validDatePreset(value) {
    return typeof value === "string" && datePresets.indexOf(value) >= 0
}

function showsSeconds(timePreset) {
    return timePreset === time24Seconds
}

function hasDate(datePreset) {
    return datePreset !== dateHidden
}

// The compact form used when the selected date does not fit in the bar. A
// named date falls back to the named form with a short year, and then to the
// numeric short form. The numeric long form falls back to the numeric short
// form. A form that is already the shortest one falls directly to time only.
function briefDatePreset(datePreset) {
    if (datePreset === dateNamedLong) return dateNamedShort
    if (datePreset === dateNamedShort) return dateNamedAbbreviated
    if (datePreset === dateNamedAbbreviated) return dateNumericShort
    if (datePreset === dateNumericLong) return dateNumericShort
    return ""
}
