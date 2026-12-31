// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../components"

// Transient click-through centered OSD shown when clicking a notification
// whose originating application has no open window to focus.
PanelWindow {
    id: root
    property string appName: ""
    property string appIcon: ""
    property bool appIconIsFile: false
    required property int triggerRevision
    property bool reducedMotion: false

    signal finished()

    readonly property bool hasAppIcon: root.appIcon.length > 0
    property string labelText: root.appName.trim().length > 0
        ? qsTr("No open window found for %1.").arg(root.appName.trim())
        : qsTr("No open window found.")
    property int holdDuration: 1800
    property int maximumLines: 2
    property color tint: Kirigami.Theme.textColor
    property real cardMaxWidth: Math.round(Kirigami.Units.gridUnit * 16)
    readonly property real cardMinSize: Math.round(Kirigami.Units.gridUnit * 7.5)

    WlrLayershell.namespace: "punchi-dock-quickshell:notification-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: Math.max(osdCard.implicitWidth, root.cardMinSize) + Kirigami.Units.largeSpacing * 2
    implicitHeight: Math.max(osdCard.implicitHeight, root.cardMinSize) + Kirigami.Units.largeSpacing * 2
    // Click-through overlay: never steals focus or intercepts pointer input.
    mask: Region {}

    PunchiOsdSurface {
        id: osdCard
        objectName: "notificationStatusOsdCard"
        anchors.centerIn: parent
        minSize: root.cardMinSize
        maxWidth: root.cardMaxWidth
        holdDuration: root.holdDuration
        maximumLineCount: root.maximumLines
        triggerRevision: root.triggerRevision
        reducedMotion: root.reducedMotion
        iconSource: root.hasAppIcon ? root.appIcon : "notifications-symbolic"
        iconFallback: "notifications-symbolic"
        iconIsMask: !root.hasAppIcon
            || (!root.appIconIsFile && root.appIcon.endsWith("-symbolic"))
        iconColor: root.tint
        labelText: root.labelText
        labelColor: Kirigami.Theme.textColor
        onFinished: root.finished()
    }
}
