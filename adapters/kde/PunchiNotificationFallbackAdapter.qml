// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Opt-in, default-off fallback owner for org.freedesktop.Notifications.
// Never replaces an existing owner; releases immediately on loss, opt-out,
// panel disable, or shutdown.
QtObject {
    id: root
    property bool watchLock: false
    property bool enabled: false
    property bool historyEnabled: false
    property string ownerState: "unknown"
    property bool absenceSettled: false
    property bool manualDndActive: false

    readonly property Native.NotificationFallbackServer server: Native.NotificationFallbackServer {
        watchLock: root.watchLock
        enabled: root.enabled
        historyEnabled: root.historyEnabled
        ownerState: root.ownerState
        absenceSettled: root.absenceSettled
        manualDndActive: root.manualDndActive
    }

    readonly property bool owning: root.server.owning
    readonly property bool inhibited: root.server.inhibited
    readonly property bool screenLocked: root.server.screenLocked
    readonly property int liveCount: root.server.liveCount
    readonly property int historyCount: root.server.historyCount
    readonly property int unreadCount: root.server.unreadCount
    readonly property int attemptCount: root.server.attemptCount
    readonly property int rejectedCount: root.server.rejectedCount
    readonly property string lastError: root.server.lastError
    readonly property var activePopups: root.server.activePopups
    readonly property var history: root.server.history

    function release(): void { root.server.release() }
    function dismissNotification(id: int): void { root.server.dismissNotification(id) }
    function invokeAction(id: int, actionKey: string, sourceWindow = null): void {
        root.server.invokeAction(id, actionKey, sourceWindow)
    }
    function setPopupHovered(id: int, hovered: bool): void {
        root.server.setPopupHovered(id, hovered)
    }
    function clearPopupHovers(): void { root.server.clearPopupHovers() }
    function removeHistoryItem(id: int): void { root.server.removeHistoryItem(id) }
    function markHistoryRead(): void { root.server.markHistoryRead() }
    function clearHistory(): void { root.server.clearHistory() }
}
