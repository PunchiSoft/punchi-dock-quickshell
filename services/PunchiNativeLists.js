// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// A QVariantList read from C++ is a QML sequence, for which Array.isArray() is
// false in Qt 6. Copy it into a JS array; anything else is an empty list.
function toArray(value) {
    if (Array.isArray(value))
        return value
    if (!value || typeof value !== "object" || typeof value.length !== "number")
        return []
    const out = []
    for (let i = 0; i < value.length; ++i)
        out.push(value[i])
    return out
}
