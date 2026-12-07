// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

function defaultLocation() {
    return {
        configured: false,
        name: "",
        admin1: "",
        country: "",
        displayName: "",
        latitude: 0,
        longitude: 0
    }
}

function validUnit(value) {
    return ["system", "celsius", "fahrenheit"].indexOf(value) >= 0
}

function cleanText(raw, maximum) {
    if (typeof raw !== "string") return ""
    let out = ""
    for (let i = 0; i < raw.length; ++i) {
        const code = raw.charCodeAt(i)
        if (code < 0x20 || code === 0x7f) continue
        out += raw.charAt(i)
        if (out.length >= maximum) break
    }
    return out.trim()
}

function validStringField(value, maximum) {
    if (typeof value !== "string" || value.length > maximum) return false
    return !/[\u0000-\u001f\u007f]/.test(value)
}

function formatDisplay(name, admin1, country) {
    const parts = []
    if (name.length > 0) parts.push(name)
    if (admin1.length > 0 && admin1.toLowerCase() !== name.toLowerCase())
        parts.push(admin1)
    else if (country.length > 0 && country.toLowerCase() !== name.toLowerCase())
        parts.push(country)
    return parts.join(", ")
}

function validLocation(value) {
    if (value === null || typeof value !== "object" || Array.isArray(value)) return false
    const allowed = ["configured", "name", "admin1", "country", "displayName", "latitude", "longitude"]
    for (const key of Object.keys(value)) {
        if (allowed.indexOf(key) < 0) return false
    }
    if (typeof value.configured !== "boolean") return false
    const stringFields = ["name", "admin1", "country", "displayName"]
    for (const field of stringFields) {
        if (Object.prototype.hasOwnProperty.call(value, field)
                && !validStringField(value[field], 96)) {
            return false
        }
    }
    const lat = Number(value.latitude)
    const lon = Number(value.longitude)
    if (!Number.isFinite(lat) || lat < -90 || lat > 90) return false
    if (!Number.isFinite(lon) || lon < -180 || lon > 180) return false
    if (value.configured && cleanText(value.name || "", 96).length === 0) return false
    return true
}

function normalizeLocation(value) {
    if (!validLocation(value) || value.configured !== true)
        return defaultLocation()
    const name = cleanText(value.name, 80)
    const admin1 = cleanText(value.admin1 || "", 80)
    const country = cleanText(value.country || "", 64)
    const displayName = cleanText(value.displayName || "", 96)
        || formatDisplay(name, admin1, country)
    return {
        configured: name.length > 0,
        name: name,
        admin1: admin1,
        country: country,
        displayName: displayName,
        latitude: Number(value.latitude),
        longitude: Number(value.longitude)
    }
}
