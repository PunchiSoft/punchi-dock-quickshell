// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../config"

// Bounded lazy popup stack for the opt-in fallback notification server.
// Mounted only while at least one un-suppressed notification popup exists.
// Reconciles popups by notificationId so arriving/dismissing entries never
// destroy surviving delegates (preserving hover state, scroll, and timeout
// progress). Keeps the PunchiBalloonSurface shape and never steals focus.
PanelWindow {
    id: root
    property var popups: []
    property bool reducedMotion: false
    property int topMargin: Kirigami.Units.gridUnit * 2

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey, var sourceWindow)
    signal hoverChanged(int id, bool hovered)
    signal clearHoverRequested()
    signal activateApplicationRequested(
        int id, string desktopEntry, string appName, string appIcon, bool appIconIsFile, bool resident)

    readonly property PunchiTooltipStyle balloonMetrics: PunchiTooltipStyle {}
    readonly property int cardWidth: Math.round(Kirigami.Units.gridUnit * 22)
    property var entryById: ({})
    property int modelVersion: 0

    function entryFor(notificationId, version) {
        void version
        const entry = root.entryById[String(notificationId)]
        return entry ? entry : ({})
    }

    function syncPopups() {
        const list = (root.popups && typeof root.popups.length === "number") ? root.popups : []
        const nextMap = ({})
        const nextIds = []
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i]
            if (!entry) continue
            const id = Number(entry.id || 0)
            if (id <= 0) continue
            nextMap[String(id)] = entry
            nextIds.push(id)
        }
        root.entryById = nextMap

        // Remove stale entries.
        for (let i = popupModel.count - 1; i >= 0; --i) {
            const existingId = popupModel.get(i).popupId
            if (!Object.prototype.hasOwnProperty.call(nextMap, String(existingId)))
                popupModel.remove(i)
        }

        // Insert/move/update entries in place so surviving cards keep their delegates.
        for (let target = 0; target < nextIds.length; ++target) {
            const id = nextIds[target]
            let found = -1
            for (let i = target; i < popupModel.count; ++i) {
                if (popupModel.get(i).popupId === id) {
                    found = i
                    break
                }
            }
            if (found < 0) {
                popupModel.insert(target, {popupId: id, entryVersion: root.modelVersion + 1})
            } else {
                if (found !== target)
                    popupModel.move(found, target, 1)
                popupModel.setProperty(target, "entryVersion", root.modelVersion + 1)
            }
        }
        root.modelVersion += 1
    }

    onPopupsChanged: root.syncPopups()
    Component.onCompleted: root.syncPopups()
    Component.onDestruction: root.clearHoverRequested()

    ListModel {
        id: popupModel
    }

    WlrLayershell.namespace: "punchi-dock-quickshell:notification-fallback"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors.top: true
    anchors.right: true
    implicitWidth: root.cardWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: Math.max(1, Math.ceil(popupColumn.implicitHeight)
        + root.topMargin + Kirigami.Units.largeSpacing * 2)
    mask: Region { item: popupColumn }

    ColumnLayout {
        id: popupColumn
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        objectName: "fallbackPopupColumn"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: root.topMargin
        anchors.rightMargin: Kirigami.Units.largeSpacing
        width: root.cardWidth
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            id: popupRepeater
            model: popupModel
            delegate: PunchiNotificationPopupCard {
                id: cardDelegate
                required property int index
                required property int popupId
                required property int entryVersion
                entryData: root.entryFor(cardDelegate.popupId, cardDelegate.entryVersion)
                Layout.fillWidth: true
                hasTopTail: cardDelegate.index === 0
                reducedMotion: root.reducedMotion
                balloonMetrics: root.balloonMetrics
                onDismissRequested: function(id) { root.dismissRequested(id) }
                onHoverStateChanged: function(id, hovered) { root.hoverChanged(id, hovered) }
                onActionRequested: function(id, key) {
                    const win = root.contentItem ? root.contentItem.Window.window : null
                    root.actionRequested(id, key, win)
                }
                onActivateApplicationRequested: function(id, desktopEntry, appName, appIcon, appIconIsFile, resident) {
                    root.activateApplicationRequested(id, desktopEntry, appName, appIcon, appIconIsFile, resident)
                }
            }
        }
    }
}
