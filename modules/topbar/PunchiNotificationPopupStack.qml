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
// Renders plain text only inside a solid PunchiBalloonSurface matching the
// rest of the top panel, and never steals keyboard focus.
PanelWindow {
    id: root
    property var popups: []
    property bool reducedMotion: false
    property int topMargin: Kirigami.Units.gridUnit * 2

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey, var sourceWindow)
    signal activateApplicationRequested(
        int id, string desktopEntry, string appName, string appIcon, bool appIconIsFile, bool resident)

    readonly property PunchiTooltipStyle balloonMetrics: PunchiTooltipStyle {}
    readonly property int cardWidth: Math.round(Kirigami.Units.gridUnit * 21)

    WlrLayershell.namespace: "punchi-dock-quickshell:notification-fallback"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors.top: true
    anchors.right: true
    implicitWidth: root.cardWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: Math.max(1, Math.ceil(popupColumn.implicitHeight) + root.topMargin + Kirigami.Units.smallSpacing)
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
            model: root.popups
            delegate: PunchiNotificationPopupCard {
                id: cardDelegate
                required property int index
                required property var modelData
                entryData: cardDelegate.modelData
                Layout.fillWidth: true
                hasTopTail: cardDelegate.index === 0
                balloonMetrics: root.balloonMetrics
                onDismissRequested: function(id) { root.dismissRequested(id) }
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
