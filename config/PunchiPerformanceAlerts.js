// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Display preferences only. These values do not control hardware or cooling.
const defaults = {
    cpuTemp: [75, 85, 95], gpuTemp: [70, 80, 90],
    memory: [75, 85, 95], disk: [80, 90, 95]
}

function maximum(key) {
    return key === "cpuTemp" || key === "gpuTemp" ? 120 : 100
}

function valid(data) {
    if (!data || typeof data !== "object" || Array.isArray(data)) return false
    for (const key of Object.keys(data)) {
        const v = data[key]
        if (key === "enabled" || key === "animate") {
            if (typeof v !== "boolean") return false
        } else {
            if (!Object.prototype.hasOwnProperty.call(defaults, key)) return false
            if (v === false) continue
            if (!Array.isArray(v) || v.length !== 3 || !v.every(Number.isInteger)
                    || !(v[0] >= 1 && v[0] < v[1] && v[1] < v[2] && v[2] <= maximum(key)))
                return false
        }
    }
    return true
}

// Replay only the bounded, monotonic sample window. Require two seconds
// above a noncritical threshold and a two-unit recovery margin.
function severity(samples, key, preferences) {
    if (preferences.enabled === false || preferences[key] === false) return 0
    const limits = preferences[key] ?? defaults[key]
    const since = [-1, -1]
    let previous = -1
    let level = 0
    for (const sample of samples) {
        const value = sample[key]
        const validReading = Number.isFinite(value) && value >= 0 && value <= maximum(key)
        if (!validReading || previous - sample.age > 3500) {
            level = 0
            since[0] = since[1] = -1
        }
        previous = sample.age
        if (!validReading) continue
        while (level && value < Math.max(0.5, limits[level - 1] - 2)) --level
        for (let i = 0; i < 2; ++i) {
            if (value < limits[i]) since[i] = -1
            else if (since[i] < 0) since[i] = sample.age
            else if (since[i] - sample.age >= 2000) level = Math.max(level, i + 1)
        }
        if (value >= limits[2]) level = 3
    }
    return level
}
