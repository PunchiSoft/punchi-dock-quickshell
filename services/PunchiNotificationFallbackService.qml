// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive coordination over the optional, default-off fallback notification
// server adapter. Holds no visual dependencies and exposes empty lists when
// the fallback adapter is unloaded.
QtObject {
    id: root
    property var provider: null
    readonly property bool active: root.provider !== null
    readonly property bool owning: root.provider !== null && root.provider.owning === true
    readonly property bool inhibited: root.provider !== null && root.provider.inhibited === true
    readonly property bool screenLocked: root.provider === null || root.provider.screenLocked === true
    readonly property int liveCount: root.provider !== null ? root.provider.liveCount : 0
    readonly property int historyCount: root.provider !== null ? root.provider.historyCount : 0
    readonly property int unreadCount: root.provider !== null ? root.provider.unreadCount : 0
    readonly property string lastError: root.provider !== null ? String(root.provider.lastError || "") : ""
    readonly property var activePopups: root.provider !== null ? root.provider.activePopups : []
    readonly property var history: root.provider !== null ? root.provider.history : []

    function release(): void {
        if (root.provider && typeof root.provider.release === "function")
            root.provider.release()
    }
    function dismissNotification(id: int): void {
        if (root.provider && typeof root.provider.dismissNotification === "function")
            root.provider.dismissNotification(id)
    }
    function invokeAction(id: int, actionKey: string, sourceWindow = null): void {
        if (root.provider && typeof root.provider.invokeAction === "function")
            root.provider.invokeAction(id, actionKey, sourceWindow)
    }
    function setPopupHovered(id: int, hovered: bool): void {
        if (root.provider && typeof root.provider.setPopupHovered === "function")
            root.provider.setPopupHovered(id, hovered)
    }
    function clearPopupHovers(): void {
        if (root.provider && typeof root.provider.clearPopupHovers === "function")
            root.provider.clearPopupHovers()
    }
    function removeHistoryItem(id: int): void {
        if (root.provider && typeof root.provider.removeHistoryItem === "function")
            root.provider.removeHistoryItem(id)
    }
    function markHistoryRead(): void {
        if (root.provider && typeof root.provider.markHistoryRead === "function")
            root.provider.markHistoryRead()
    }
    function clearHistory(): void {
        if (root.provider && typeof root.provider.clearHistory === "function")
            root.provider.clearHistory()
    }
}
