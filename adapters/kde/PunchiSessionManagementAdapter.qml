// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import org.kde.kworkspace as KWorkspace

// KDE's public SessionManagement contract. The adapter exposes capabilities and
// forwards one explicit request; it never substitutes a terminal command or
// skips the native confirmation dialog.
QtObject {
    id: root
    readonly property KWorkspace.SessionManagement session: KWorkspace.SessionManagement {}
    readonly property bool ready: root.session.state === KWorkspace.SessionManagement.Ready
    readonly property bool canSuspend: root.ready && root.session.canSuspend
    readonly property bool canLock: root.ready && root.session.canLock
    readonly property bool canReboot: root.ready && root.session.canReboot
    readonly property bool canShutdown: root.ready && root.session.canShutdown
    readonly property bool canLogout: root.ready && root.session.canLogout
    function suspend(): bool {
        if (!root.canSuspend) return false
        root.session.suspend()
        return true
    }
    function lock(): bool {
        if (!root.canLock) return false
        root.session.lock()
        return true
    }
    function requestReboot(): bool {
        if (!root.canReboot) return false
        root.session.requestReboot(KWorkspace.SessionManagement.ForcePrompt)
        return true
    }
    function requestShutdown(): bool {
        if (!root.canShutdown) return false
        root.session.requestShutdown(KWorkspace.SessionManagement.ForcePrompt)
        return true
    }
    function requestLogout(): bool {
        if (!root.canLogout) return false
        root.session.requestLogout(KWorkspace.SessionManagement.ForcePrompt)
        return true
    }
}
