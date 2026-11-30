// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Which screen owns the fullscreen menu. One instance serves every screen so
// two surfaces can never both claim the keyboard, and the dock item, the IPC
// handler and the surfaces all speak to the same owner.
QtObject {
    id: root

    property string openScreenKey: ""
    // The screen most recently asked to own the menu. A global shortcut has no
    // dock anchor, so it prefers this screen before the primary fallback.
    property string lastScreenKey: ""
    // A menu surface stays mapped while its closing fade runs. The dock has to
    // stay above it until the compositor unmaps it, or the dock would drop behind
    // a backdrop that is still fading out.
    property string mappedScreenKey: ""
    // Live top-bar state, keyed by screen. The menu and the bar never infer
    // each other from global settings: the bar publishes its effective state
    // and height, including when it is hidden by its own mode or by a menu.
    property var topBarStates: ({})
    // Revocation is scoped to the screen whose publication was replaced. A
    // publisher that moves to another screen may still publish there.
    property var revokedTopBarOwners: ({})
    property int topBarRevision: 0
    signal opened(string screenKey)
    signal topBarStateChanged(string screenKey)
    signal closed()

    function isOpen(screenKey: string): bool {
        return root.openScreenKey.length > 0 && root.openScreenKey === screenKey
    }
    function isMapped(screenKey: string): bool {
        return root.mappedScreenKey.length > 0 && root.mappedScreenKey === screenKey
    }
    function ownerRevoked(screenKey: string, owner): bool {
        if (owner === undefined) return false
        const revoked = root.revokedTopBarOwners[screenKey]
        return !!revoked && revoked.indexOf(owner) >= 0
    }
    function revokeOwner(screenKey: string, owner): void {
        if (screenKey.length === 0 || owner === undefined || owner === null) return
        const revoked = root.revokedTopBarOwners[screenKey] || []
        if (revoked.indexOf(owner) >= 0) return
        const next = Object.assign({}, root.revokedTopBarOwners)
        next[screenKey] = revoked.concat([owner])
        root.revokedTopBarOwners = next
    }
    function releaseTopBarOwner(owner): void {
        if (owner === undefined || owner === null) return
        let changed = false
        const next = Object.assign({}, root.revokedTopBarOwners)
        for (const screenKey of Object.keys(next)) {
            const filtered = next[screenKey].filter(candidate => candidate !== owner)
            if (filtered.length !== next[screenKey].length) {
                changed = true
                if (filtered.length > 0) next[screenKey] = filtered
                else delete next[screenKey]
            }
        }
        if (changed) root.revokedTopBarOwners = next
    }
    function setTopBarState(screenKey: string, visible: bool, effectiveHeight: int,
            owner): void {
        if (screenKey.length === 0) return
        if (root.ownerRevoked(screenKey, owner)) return
        const current = root.topBarStates[screenKey]
        const height = Math.max(0, effectiveHeight)
        if (current) {
            if (current.visible === visible && current.height === height
                    && current.owner === owner) return
            // A newer publisher for this same screen supersedes the previous
            // one. Revoke only on this screen; the old publisher may still
            // publish on a different screen.
            if (owner !== undefined && current.owner !== owner)
                root.revokeOwner(screenKey, current.owner)
        }
        const next = Object.assign({}, root.topBarStates)
        next[screenKey] = {visible: visible, height: height, owner: owner}
        root.topBarStates = next
        root.topBarRevision += 1
        root.topBarStateChanged(screenKey)
    }
    function clearTopBarState(screenKey: string, owner): void {
        if (screenKey.length === 0 || !root.topBarStates[screenKey]) return
        const current = root.topBarStates[screenKey]
        if (owner !== undefined && current.owner !== owner) return
        const next = Object.assign({}, root.topBarStates)
        delete next[screenKey]
        root.topBarStates = next
        root.topBarRevision += 1
        root.topBarStateChanged(screenKey)
    }
    function topBarVisible(screenKey: string): bool {
        const state = root.topBarStates[screenKey]
        return !!(state && state.visible === true)
    }
    function topBarEffectiveHeight(screenKey: string): int {
        const state = root.topBarStates[screenKey]
        return state && Number.isFinite(state.height) ? Math.max(0, state.height) : 0
    }
    function setMapped(screenKey: string, mapped: bool): void {
        if (screenKey.length === 0) return
        if (mapped) root.mappedScreenKey = screenKey
        else if (root.mappedScreenKey === screenKey) root.mappedScreenKey = ""
    }
    function open(screenKey: string): bool {
        if (screenKey.length === 0) return false
        root.lastScreenKey = screenKey
        if (root.openScreenKey === screenKey) return true
        root.openScreenKey = screenKey
        root.opened(screenKey)
        return true
    }
    function close(): bool {
        if (root.openScreenKey.length === 0) return false
        root.openScreenKey = ""
        root.closed()
        return true
    }
    function toggle(screenKey: string): bool {
        if (root.isOpen(screenKey)) return root.close()
        return root.open(screenKey)
    }
}
