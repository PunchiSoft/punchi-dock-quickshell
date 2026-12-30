// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

.import "PunchiPanelItems.js" as PunchiPanelItems
.import "PunchiTrayItems.js" as PunchiTrayItems

// Pure policy helpers for Top panel automatic icon hiding and critical
// visibility overrides. Keeps destination assignment, allowlisted critical
// providers, and reveal-animation validation in one canonical module.

const revealAnimations = ["elastic", "slide", "fade", "slide-fade", "none"]
const defaultRevealAnimation = "elastic"

// Authoritative SNI identifiers verified in Phase 0 for active screen
// recording / screen-cast / remote-desktop sessions on KDE Plasma 6 / Wayland.
// Unknown SNI applications are never promoted to critical hold.
const criticalTrayIds = [
    "spectacle",
    "org.kde.spectacle",
    "xdp-kde-screencast",
    "org.kde.xdg-desktop-portal-kde",
    "screencastportal",
    "remotedesktopportal"
]

function validRevealAnimation(value) {
    return typeof value === "string" && revealAnimations.indexOf(value) >= 0
}

function normalizeRevealAnimation(value) {
    return validRevealAnimation(value) ? value : defaultRevealAnimation
}

function normalizeIdentifier(value) {
    if (typeof value !== "string")
        return ""
    return value.replace(/[\u0000-\u001f\u007f]/g, "").trim().toLowerCase()
}

function isAttentionStatus(status, needsAttention) {
    if (needsAttention === true)
        return true
    return normalizeIdentifier(status) === "needsattention"
}

function isVerifiedCriticalTrayItem(itemId, appKey, status) {
    if (PunchiTrayItems.isPassiveStatus(status))
        return false
    const normalizedId = normalizeIdentifier(itemId)
    if (normalizedId.length > 0 && criticalTrayIds.indexOf(normalizedId) >= 0)
        return true
    const normalizedKey = normalizeIdentifier(appKey)
    if (normalizedKey.length > 0 && criticalTrayIds.indexOf(normalizedKey) >= 0)
        return true
    return false
}

function isVerifiedCriticalIndicator(id, controls) {
    if (!controls)
        return false
    if (id === "camera")
        return !!(controls.camera && controls.camera.available && controls.camera.inUse)
    if (id === "printers")
        return !!(controls.printers && controls.printers.available && controls.printers.hasError)
    return false
}

// Resolves a single SNI tray item into exactly one destination:
//   "fixed"      - directly visible on the permanent bar outside the group
//   "expandable" - inside the hover-revealed collapsible group
//   "overflow"   - inside the vertical overflow popup
function classifyTrayItem(modesMap, item, autoHideEnabled) {
    if (!item || typeof item !== "object")
        return "overflow"
    const status = item.status !== undefined ? String(item.status) : "Active"
    const appKey = typeof item.appKey === "string" && item.appKey.length > 0
        ? item.appKey
        : PunchiTrayItems.normalizeKey(item.itemId || "", item.title || "", item.toolTipTitle || "")

    // Highest priority: verified critical items stay fixed and operable on
    // every enabled panel, overriding Always hidden and automatic grouping.
    if (isVerifiedCriticalTrayItem(item.itemId || "", appKey, status))
        return "fixed"

    const selected = PunchiTrayItems.mode(modesMap, appKey)
    if (selected === "shown")
        return "fixed"
    if (selected === "hidden")
        return "overflow"

    if (PunchiTrayItems.isPassiveStatus(status))
        return autoHideEnabled === true ? "expandable" : "overflow"

    // Ordinary NeedsAttention temporarily promotes an eligible automatic item
    // without expanding the group or holding an auto-hidden panel open.
    if (isAttentionStatus(status, item.needsAttention === true))
        return "fixed"

    return autoHideEnabled === true ? "expandable" : "fixed"
}

function isTrayItemInOverflow(modesMap, item, autoHideEnabled) {
    return classifyTrayItem(modesMap, item, autoHideEnabled) === "overflow"
}

// Resolves a single system panel indicator into exactly one destination:
//   "fixed"      - directly visible on the permanent bar outside the group
//   "expandable" - inside the hover-revealed collapsible group
//   "hidden"     - not shown on the panel bar
function classifyPanelIndicator(modesMap, showAll, id, available, relevant, critical, autoHideEnabled) {
    if (id === "dnd" || !available)
        return "hidden"
    if (critical === true)
        return "fixed"
    if (id === "energy")
        return "fixed"
    if (showAll === true)
        return "fixed"
    const selected = PunchiPanelItems.mode(modesMap, id)
    if (selected === "shown")
        return "fixed"
    if (selected === "hidden")
        return "hidden"
    if (!relevant)
        return "hidden"
    return autoHideEnabled === true ? "expandable" : "fixed"
}

// Partitions panel entries in relative order while guaranteeing each entry
// appears in at most one visible destination.
function partitionPanelEntries(entries, modesMap, showAll, controls, autoHideEnabled) {
    const fixed = []
    const expandable = []
    const criticalIds = []
    const list = Array.isArray(entries) ? entries : []
    for (let i = 0; i < list.length; ++i) {
        const entry = list[i]
        if (!entry || typeof entry.id !== "string" || entry.id === "desktopPeek")
            continue
        const critical = isVerifiedCriticalIndicator(entry.id, controls)
        if (critical)
            criticalIds.push(entry.id)
        const dest = classifyPanelIndicator(
            modesMap, showAll, entry.id,
            // PunchiPanelEntries declares availability only for energy.
            entry.available !== false,
            entry.relevant === true,
            critical,
            autoHideEnabled === true)
        if (dest === "fixed")
            fixed.push(entry)
        else if (dest === "expandable")
            expandable.push(entry)
    }
    return {
        fixed: fixed,
        expandable: expandable,
        criticalIds: criticalIds
    }
}

// Tracks all active verified critical reasons independently of visual
// placement so simultaneous reasons keep the panel held until the last clears.
function collectCriticalReasons(trayItems, controls) {
    const reasons = []
    if (Array.isArray(trayItems)) {
        for (let i = 0; i < trayItems.length; ++i) {
            const item = trayItems[i]
            if (!item || typeof item !== "object")
                continue
            const status = item.status !== undefined ? String(item.status) : "Active"
            const appKey = typeof item.appKey === "string" && item.appKey.length > 0
                ? item.appKey
                : PunchiTrayItems.normalizeKey(item.itemId || "", item.title || "", item.toolTipTitle || "")
            if (isVerifiedCriticalTrayItem(item.itemId || "", appKey, status)) {
                const instanceId = typeof item.itemKey === "string" && item.itemKey.length > 0
                    ? item.itemKey : (appKey || String(item.itemId || i))
                reasons.push("tray:" + instanceId)
            }
        }
    }
    if (isVerifiedCriticalIndicator("camera", controls))
        reasons.push("indicator:camera")
    if (isVerifiedCriticalIndicator("printers", controls))
        reasons.push("indicator:printers")
    return reasons
}

// Elastic OutElastic(amplitude: 0.85, period: 0.45) peaks near 1.24x of the
// target width before settling at 1.0x. Reserve that headroom when elastic is
// active so overshoot never clips mandatory fixed/critical icons or the clock.
const elasticOvershootFactor = 1.25

function overshootFactorForAnimation(animationMode, reducedMotion) {
    if (reducedMotion === true)
        return 1.0
    return normalizeRevealAnimation(animationMode) === "elastic"
        ? elasticOvershootFactor : 1.0
}

// Computes safe right-side expansion capacity once per layout change.
// Mandatory fixed/critical controls are always reserved before expandable items.
function resolveBarCapacity(availableWidth, fixedWidth, chevronWidth, expandableWidth,
                            animationMode, reducedMotion, itemSlotWidth) {
    const avail = Math.max(0, Number(availableWidth) || 0)
    const fixed = Math.max(0, Number(fixedWidth) || 0)
    const chevron = Math.max(0, Number(chevronWidth) || 0)
    const expWidth = Math.max(0, Number(expandableWidth) || 0)
    const slot = Math.max(1, Number(itemSlotWidth) || 28)
    const factor = overshootFactorForAnimation(animationMode, reducedMotion)

    const remaining = Math.max(0, avail - fixed - (expWidth > 0 ? chevron : 0))
    const maxRevealedWidth = factor > 1.0
        ? Math.floor(remaining / factor)
        : Math.floor(remaining)
    const maxClipWidth = Math.floor(remaining)
    const canReveal = expWidth > 0 && maxRevealedWidth >= slot
    const fitsAll = expWidth <= 0 || maxRevealedWidth >= expWidth
    const maxItems = canReveal ? Math.max(1, Math.floor(maxRevealedWidth / slot)) : 0

    return {
        availableWidth: avail,
        remainingWidth: remaining,
        maxRevealedWidth: maxRevealedWidth,
        maxClipWidth: maxClipWidth,
        overshootFactor: factor,
        canReveal: canReveal,
        fitsAll: fitsAll,
        maxItems: maxItems
    }
}
