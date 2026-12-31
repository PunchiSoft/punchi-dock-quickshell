// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Pure policy, preset math, headroom preamp calculation, and profile
// validation for the 6-band Dashboard playback equalizer.

const minGainDb = -12.0
const maxGainDb = 12.0
const stepDb = 0.5
const bandCount = 6
const maximumProfiles = 32
const maximumNodeNameLength = 160

const bands = [
    { id: "eq_band_1", freq: 60.0,    label: "60",   unitLabel: "60 Hz",   type: "bq_lowshelf",  q: 1.0 },
    { id: "eq_band_2", freq: 170.0,   label: "170",  unitLabel: "170 Hz",  type: "bq_peaking",   q: 1.1 },
    { id: "eq_band_3", freq: 400.0,   label: "400",  unitLabel: "400 Hz",  type: "bq_peaking",   q: 1.1 },
    { id: "eq_band_4", freq: 1000.0,  label: "1k",   unitLabel: "1 kHz",   type: "bq_peaking",   q: 1.1 },
    { id: "eq_band_5", freq: 3500.0,  label: "3.5k", unitLabel: "3.5 kHz", type: "bq_peaking",   q: 1.1 },
    { id: "eq_band_6", freq: 10000.0, label: "10k",  unitLabel: "10 kHz",  type: "bq_highshelf", q: 1.0 }
]

const soundModeIds = ["off", "auto", "music", "cinema", "games", "voice", "night"]
const defaultSoundMode = "off"
const minIntensity = 0
const maxIntensity = 100
const defaultIntensity = 50
const namedPresetTable = {
    flat:     [0.0,  0.0,  0.0,  0.0,  0.0,  0.0],
    powerful: [5.0,  3.5,  0.5,  1.5,  3.5,  4.5],
    bass:     [6.0,  4.0,  1.0,  0.0,  0.0,  0.0],
    vocal:    [-2.0, -1.0, 1.5,  3.5,  2.5,  0.0],
    rock:     [4.0,  2.5,  -1.0, 1.0,  3.0,  4.0],
    soft:     [1.5,  1.0,  0.0,  1.0,  1.5,  2.0],
    pop:        [ 2.0,  1.0, -1.0,  1.0,  2.0,  1.5],
    electronic: [ 4.0,  2.0, -1.5, -0.5,  1.5,  3.0],
    hiphop:     [ 4.5,  3.0, -0.5,  1.5,  2.0,  0.5],
    jazz:       [ 1.5,  1.5,  0.5,  0.0,  1.0,  2.0],
    classical:  [ 1.0,  0.5,  0.0,  0.0,  0.5,  1.5],
    acoustic:   [-1.0,  0.0,  1.0,  2.0,  1.5,  1.0],
    lessBass:   [-4.0, -2.5, -0.5,  0.0,  0.0,  0.0],
    lessTreble: [ 0.0,  0.0,  0.0,  0.0, -2.0, -4.0]
}
const presetIds = Object.keys(namedPresetTable).concat(["custom"])

const colorModes = ["plasma", "gradient", "level", "custom"]
const defaultColorMode = "gradient"
const defaultCustomColor = "#3daee9"
const hexColorPattern = /^#[0-9a-fA-F]{6}$/

function unsafeKey(key) {
    return key === "__proto__" || key === "constructor" || key === "prototype"
}

function clampGain(value) {
    const num = Number(value)
    if (!Number.isFinite(num))
        return 0.0
    const clamped = Math.max(minGainDb, Math.min(maxGainDb, num))
    const snapped = Math.round(clamped / stepDb) * stepDb
    return Object.is(snapped, -0) ? 0.0 : snapped
}

function flatGains() {
    return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
}

function presetGains(presetId) {
    if (typeof presetId === "string"
            && Object.prototype.hasOwnProperty.call(namedPresetTable, presetId))
        return namedPresetTable[presetId].slice()
    return flatGains()
}

function validGains(gains) {
    if (!Array.isArray(gains) || gains.length !== bandCount)
        return false
    for (let i = 0; i < bandCount; ++i) {
        const v = gains[i]
        if (typeof v !== "number" || !Number.isFinite(v) || v < minGainDb || v > maxGainDb)
            return false
    }
    return true
}

function normalizeGains(gains) {
    const out = flatGains()
    if (!Array.isArray(gains))
        return out
    const limit = Math.min(bandCount, gains.length)
    for (let i = 0; i < limit; ++i)
        out[i] = clampGain(gains[i])
    return out
}

function detectPreset(gains) {
    const norm = normalizeGains(gains)
    const names = Object.keys(namedPresetTable)
    for (let i = 0; i < names.length; ++i) {
        const name = names[i]
        const target = namedPresetTable[name]
        let matches = true
        for (let b = 0; b < bandCount; ++b) {
            if (Math.abs(norm[b] - target[b]) > 0.05) {
                matches = false
                break
            }
        }
        if (matches)
            return name
    }
    return "custom"
}

function validPreset(preset) {
    return typeof preset === "string" && presetIds.indexOf(preset) >= 0
}

function validSoundMode(mode) {
    return typeof mode === "string" && soundModeIds.indexOf(mode) >= 0
}

function normalizeSoundMode(mode) {
    return validSoundMode(mode) ? mode : defaultSoundMode
}

function validIntensity(value) {
    return typeof value === "number"
        && Number.isFinite(value)
        && Math.floor(value) === value
        && value >= minIntensity
        && value <= maxIntensity
}

function clampIntensity(value) {
    const num = Number(value)
    if (!Number.isFinite(num))
        return defaultIntensity
    return Math.max(minIntensity, Math.min(maxIntensity, Math.round(num)))
}

// Automatic negative preamp headroom: lowers overall input gain by
// (maxPositiveGain + 1.0 dB) whenever any band boosts above 0 dB so combined
// boosts never clip locally or in lossy Bluetooth encoders.
function computePreampDb(gains) {
    const norm = normalizeGains(gains)
    let maxBoost = 0.0
    for (let i = 0; i < bandCount; ++i)
        if (norm[i] > maxBoost)
            maxBoost = norm[i]
    if (maxBoost <= 0.0)
        return 0.0
    return Math.max(-(maxGainDb + 1.0), -(maxBoost + 1.0))
}

function preampLinear(preampDb) {
    const num = Number(preampDb)
    if (!Number.isFinite(num))
        return 1.0
    const clamped = Math.max(-24.0, Math.min(0.0, num))
    return Math.pow(10.0, clamped / 20.0)
}

function formatDb(value) {
    const num = clampGain(value)
    if (Math.abs(num) < 0.05)
        return "0.0"
    return (num > 0 ? "+" : "\u2212") + Math.abs(num).toFixed(1)
}

function validColorMode(value) {
    return typeof value === "string" && colorModes.indexOf(value) >= 0
}

function normalizeColorMode(value) {
    return validColorMode(value) ? value : defaultColorMode
}

function validHexColor(value) {
    return typeof value === "string" && hexColorPattern.test(value)
}

function normalizeHexColor(value) {
    return validHexColor(value) ? value.toLowerCase() : defaultCustomColor
}

function validNodeName(name) {
    if (typeof name !== "string" || name.length === 0 || name.length > maximumNodeNameLength)
        return false
    if (unsafeKey(name) || /[\u0000-\u001f\u007f]/.test(name))
        return false
    return name === name.trim()
}

function validProfileEntry(entry) {
    if (entry === null || typeof entry !== "object" || Array.isArray(entry))
        return false
    for (const key of Object.keys(entry))
        if (unsafeKey(key))
            return false
    if (typeof entry.enabled !== "boolean"
            || !validPreset(entry.preset)
            || !validGains(entry.gains))
        return false
    if (Object.prototype.hasOwnProperty.call(entry, "soundMode")
            && !validSoundMode(entry.soundMode))
        return false
    if (Object.prototype.hasOwnProperty.call(entry, "lastSoundMode")
            && (!validSoundMode(entry.lastSoundMode) || entry.lastSoundMode === "off"))
        return false
    if (Object.prototype.hasOwnProperty.call(entry, "intensity")
            && !validIntensity(entry.intensity))
        return false
    return true
}

function normalizeProfileEntry(entry) {
    if (entry === null || typeof entry !== "object" || Array.isArray(entry)) {
        return {
            enabled: false,
            preset: "flat",
            gains: flatGains(),
            soundMode: defaultSoundMode,
            intensity: defaultIntensity
        }
    }
    const gains = normalizeGains(entry.gains)
    const preset = validPreset(entry.preset) ? entry.preset : detectPreset(gains)
    const hasSoundMode = Object.prototype.hasOwnProperty.call(entry, "soundMode")
    const hasIntensity = Object.prototype.hasOwnProperty.call(entry, "intensity")
    const soundModeValid = !hasSoundMode || validSoundMode(entry.soundMode)
    const intensityValid = !hasIntensity || validIntensity(entry.intensity)
    const out = {
        enabled: entry.enabled === true,
        preset: preset,
        gains: gains,
        soundMode: soundModeValid && hasSoundMode ? entry.soundMode : defaultSoundMode,
        intensity: intensityValid && hasIntensity ? entry.intensity : defaultIntensity
    }
    if (out.soundMode === "off" && Object.prototype.hasOwnProperty.call(entry, "lastSoundMode")
            && validSoundMode(entry.lastSoundMode) && entry.lastSoundMode !== "off")
        out.lastSoundMode = entry.lastSoundMode
    return out
}

function validProfilesMap(value) {
    if (value === null || typeof value !== "object" || Array.isArray(value))
        return false
    const keys = Object.keys(value)
    if (keys.length > maximumProfiles)
        return false
    for (let i = 0; i < keys.length; ++i) {
        const key = keys[i]
        if (!validNodeName(key) || !validProfileEntry(value[key]))
            return false
    }
    return true
}

function normalizeProfilesMap(value) {
    const result = {}
    if (value === null || typeof value !== "object" || Array.isArray(value))
        return result
    const keys = Object.keys(value)
    let count = 0
    for (let i = 0; i < keys.length && count < maximumProfiles; ++i) {
        const rawKey = keys[i]
        const key = typeof rawKey === "string" ? rawKey.trim() : ""
        if (!validNodeName(key))
            continue
        if (!Object.prototype.hasOwnProperty.call(result, key)) {
            result[key] = normalizeProfileEntry(value[rawKey])
            ++count
        }
    }
    return result
}
