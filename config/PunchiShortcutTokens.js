// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

function normalizeToken(raw) {
    const trimmed = String(raw || "").trim()
    if (!trimmed) return null
    const lower = trimmed.toLowerCase()
    if (lower === "meta" || lower === "super" || lower === "win")
        return {kind: "icon", iconName: "start-here-kde-symbolic", label: trimmed}
    if (lower === "sleep" || lower === "suspender" || lower === "hibernate" || lower === "suspend")
        return {kind: "icon", iconName: "system-suspend-symbolic", label: trimmed}
    if (lower === "control") return {kind: "text", label: "Ctrl"}
    if (lower === "escape") return {kind: "text", label: "Esc"}
    if (lower === "delete") return {kind: "text", label: "Del"}
    if (lower === "suprimir") return {kind: "text", label: "Supr"}
    if (lower === "return" || lower === "enter") return {kind: "text", label: "↵"}
    if (lower === "backspace") return {kind: "text", label: "⌫"}
    return {kind: "text", label: trimmed}
}

function tokenize(shortcutText) {
    const text = String(shortcutText || "").trim()
    if (!text) return []
    const tokens = []
    if (text === "+") {
        tokens.push({kind: "text", label: "+"})
        return tokens
    }
    const parts = text.split("+")
    for (let i = 0; i < parts.length; ++i) {
        if (parts[i] === "" && i > 0 && parts[i - 1] !== "") {
            tokens.push({kind: "text", label: "+"})
            continue
        }
        const entry = normalizeToken(parts[i])
        if (entry) tokens.push(entry)
    }
    return tokens
}
