// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../components"

// Transient click-through centered OSD for Caps Lock / Num Lock toggles using
// pure KDE symbolic iconography. Mounted lazily by PunchiTopBarHost only while
// visible and unloaded once the fade finishes.
PanelWindow {
    id: root
    required property string lockKind
    required property bool lockEnabled
    required property int triggerRevision
    property bool reducedMotion: false

    signal finished()

    readonly property bool isCaps: root.lockKind === "caps"
    readonly property string labelText: root.isCaps
        ? (root.lockEnabled ? qsTr("Caps Lock On") : qsTr("Caps Lock Off"))
        : (root.lockEnabled ? qsTr("Num Lock On") : qsTr("Num Lock Off"))
    readonly property string iconSource: root.isCaps ? "input-caps-on-symbolic" : "input-num-on"
    readonly property string iconFallback: root.isCaps ? "input-caps-on" : "input-keyboard-symbolic"
    readonly property int cardSize: Math.round(Kirigami.Units.gridUnit * 7.5)

    WlrLayershell.namespace: "punchi-dock-quickshell:keylock-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: root.cardSize + Kirigami.Units.largeSpacing * 2
    implicitHeight: root.cardSize + Kirigami.Units.largeSpacing * 2
    // Click-through overlay: never steals focus or intercepts pointer input.
    mask: Region {}

    PunchiOsdSurface {
        id: osdCard
        objectName: "keyLockOsdCard"
        anchors.centerIn: parent
        width: root.cardSize
        height: root.cardSize
        minSize: root.cardSize
        maxWidth: root.cardSize
        holdDuration: 1100
        triggerRevision: root.triggerRevision
        reducedMotion: root.reducedMotion
        iconSource: root.iconSource
        iconFallback: root.iconFallback
        iconIsMask: true
        iconColor: root.lockEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        iconOpacity: root.lockEnabled ? 1.0 : 0.65
        labelText: root.labelText
        labelColor: root.lockEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        onFinished: root.finished()
    }
}
