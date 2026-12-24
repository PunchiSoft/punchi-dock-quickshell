// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../components"

// Transient click-through centered OSD shown when a file drop operation fails.
// Reuses PunchiOsdSurface so visual style matches the top-panel overlays.
PanelWindow {
    id: root
    property string messageText: ""
    required property int triggerRevision
    property bool reducedMotion: false

    signal finished()

    readonly property real cardMaxWidth: Math.round(Kirigami.Units.gridUnit * 16)
    readonly property real cardMinSize: Math.round(Kirigami.Units.gridUnit * 7.5)

    WlrLayershell.namespace: "punchi-dock-quickshell:dock-status-osd"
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
        objectName: "dockStatusOsdCard"
        anchors.centerIn: parent
        minSize: root.cardMinSize
        maxWidth: root.cardMaxWidth
        holdDuration: 2200
        triggerRevision: root.triggerRevision
        reducedMotion: root.reducedMotion
        iconSource: "dialog-warning-symbolic"
        iconFallback: "dialog-warning"
        iconIsMask: true
        iconColor: Kirigami.Theme.textColor
        labelText: root.messageText
        labelColor: Kirigami.Theme.textColor
        onFinished: root.finished()
    }
}
