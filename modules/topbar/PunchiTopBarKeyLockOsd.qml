// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion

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
    readonly property bool isDarkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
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

    property real cardOpacity: root.reducedMotion ? 1 : 0

    function restart(): void {
        fadeOutAnim.stop()
        hideTimer.restart()
        if (root.reducedMotion) {
            root.cardOpacity = 1
        } else {
            root.cardOpacity = 0
            fadeInAnim.restart()
        }
    }

    onTriggerRevisionChanged: root.restart()
    Component.onCompleted: root.restart()

    Timer {
        id: hideTimer
        interval: 1100
        repeat: false
        onTriggered: {
            if (root.reducedMotion)
                root.finished()
            else
                fadeOutAnim.restart()
        }
    }

    NumberAnimation {
        id: fadeInAnim
        target: root
        property: "cardOpacity"
        to: 1
        duration: Kirigami.Units.shortDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.enter
    }

    NumberAnimation {
        id: fadeOutAnim
        target: root
        property: "cardOpacity"
        to: 0
        duration: Kirigami.Units.shortDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.exit
        onFinished: root.finished()
    }

    Rectangle {
        id: osdCard
        objectName: "keyLockOsdCard"
        anchors.centerIn: parent
        width: root.cardSize
        height: root.cardSize
        radius: Kirigami.Units.cornerRadius * 2.5
        opacity: root.cardOpacity
        color: Qt.alpha(Kirigami.Theme.backgroundColor, root.isDarkTheme ? 0.86 : 0.90)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.largeSpacing * 2
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.round(Kirigami.Units.iconSizes.large * 1.15)
                implicitHeight: implicitWidth
                source: root.iconSource
                fallback: root.iconFallback
                isMask: true
                color: root.lockEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                opacity: root.lockEnabled ? 1.0 : 0.65
                Accessible.ignored: true
            }

            Label {
                objectName: "keyLockOsdLabel"
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.labelText
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.weight: Font.DemiBold
                color: root.lockEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }
    }
}
