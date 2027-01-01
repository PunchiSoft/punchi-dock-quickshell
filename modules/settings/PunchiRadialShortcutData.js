// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// The native provider exposes Qt sequences (QVariantList/QStringList), where
// Array.isArray() is false. Accept those and JS arrays, and keep malformed
// values distinct from a valid empty list.
function sequenceItems(value) {
    if (Array.isArray(value)) {
        if (value.length > 64)
            return null
        return value
    }
    if (value === null || value === undefined || typeof value !== "object"
        || typeof value.length !== "number")
        return null
    const length = value.length
    if (!isFinite(length) || length < 0 || length > 64 || Math.floor(length) !== length)
        return null
    const items = []
    for (let i = 0; i < length; ++i) {
        try {
            items.push(value[i])
        } catch (error) {
            return null
        }
    }
    return items
}

function bindingItems(value) {
    const items = sequenceItems(value)
    if (items === null)
        return null
    const bindings = []
    for (let i = 0; i < items.length; ++i) {
        const item = items[i]
        if (typeof item !== "string" || item.trim().length === 0)
            return null
        bindings.push(item)
    }
    return bindings
}

function entryFor(list, id) {
    const entries = sequenceItems(list)
    if (entries === null)
        return null
    for (let i = 0; i < entries.length; ++i) {
        const entry = entries[i]
        if (!entry || typeof entry !== "object" || Array.isArray(entry))
            continue
        if (typeof entry.id === "string" && entry.id === id)
            return entry
    }
    return null
}

// null means Unavailable: missing provider, missing action, malformed or
// contradictory data. [] means available and explicitly unassigned.
function resolveBindings(entry, expectedId) {
    if (!entry || typeof entry !== "object" || Array.isArray(entry))
        return null
    if (typeof entry.id !== "string" || entry.id !== expectedId)
        return null
    if (typeof entry.available !== "boolean" || entry.available !== true)
        return null
    if (typeof entry.assigned !== "boolean")
        return null
    const bindings = bindingItems(entry.bindings)
    if (bindings === null)
        return null
    if (entry.assigned !== (bindings.length > 0))
        return null
    return bindings
}

function rowBindings(providerReady, entries, expectedId) {
    if (!providerReady)
        return null
    return resolveBindings(entryFor(entries, expectedId), expectedId)
}
