// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Session intents of the Punchi menu. The provider is the KDE SessionManagement
// adapter (or a double in tests); capability and readiness are revalidated at
// invocation, and every action is dispatched at most once per gesture.
QtObject {
    id: root
    property var provider: null
    readonly property bool ready: root.provider !== null && root.provider.ready === true
    readonly property bool canSuspend: root.ready && root.provider.canSuspend === true
    readonly property bool canLock: root.ready && root.provider.canLock === true
    readonly property bool canReboot: root.ready && root.provider.canReboot === true
    readonly property bool canShutdown: root.ready && root.provider.canShutdown === true
    readonly property bool canLogout: root.ready && root.provider.canLogout === true
    function canRequest(action: string): bool {
        switch (action) {
        case "suspend": return root.canSuspend
        case "lock": return root.canLock
        case "reboot": return root.canReboot
        case "shutdown": return root.canShutdown
        case "logout": return root.canLogout
        }
        return false
    }
    function request(action: string): bool {
        const p = root.provider
        if (!p || !root.ready || !root.canRequest(action)) return false
        switch (action) {
        case "suspend": return p.suspend()
        case "lock": return p.lock()
        case "reboot": return p.requestReboot()
        case "shutdown": return p.requestShutdown()
        case "logout": return p.requestLogout()
        }
        return false
    }
}
