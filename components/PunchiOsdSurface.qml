// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../config/PunchiMotion.js" as PunchiMotion

// Shared translucent centered OSD card used by KeyLock and notification status
// overlays. Pure Qt Quick so it stays testable without Quickshell; hosts own
// the click-through PanelWindow surface and lazy lifecycle.
Rectangle {
    id: root
    property string iconSource: ""
    property string iconFallback: ""
    property bool iconIsMask: true
    property color iconColor: Kirigami.Theme.textColor
    property real iconOpacity: 1.0
    property string labelText: ""
    property color labelColor: Kirigami.Theme.textColor
    property int maximumLineCount: 2
    property real minSize: Math.round(Kirigami.Units.gridUnit * 7.5)
    property real maxWidth: root.minSize
    property int holdDuration: 1100
    property int triggerRevision: 0
    property bool reducedMotion: false

    signal finished()

    readonly property bool isDarkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property real innerHorizontalPadding: Kirigami.Units.largeSpacing
    readonly property real innerVerticalPadding: Kirigami.Units.largeSpacing
    readonly property real measuredWidth: Math.ceil(Math.max(
        root.minSize,
        Math.min(root.maxWidth, contentColumn.implicitWidth + root.innerHorizontalPadding * 2)))
    readonly property real measuredHeight: Math.ceil(Math.max(
        root.minSize,
        contentColumn.implicitHeight + root.innerVerticalPadding * 2))

    property real cardOpacity: root.reducedMotion ? 1 : 0

    implicitWidth: root.measuredWidth
    implicitHeight: root.measuredHeight
    radius: Kirigami.Units.cornerRadius * 2.5
    opacity: root.cardOpacity
    color: Qt.alpha(Kirigami.Theme.backgroundColor, root.isDarkTheme ? 0.86 : 0.90)
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)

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
        interval: root.holdDuration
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

    ColumnLayout {
        id: contentColumn
        anchors.centerIn: parent
        width: Math.max(0, Math.min(root.maxWidth - root.innerHorizontalPadding * 2,
            parent.width - root.innerHorizontalPadding * 2))
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            objectName: "osdCardIcon"
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(Kirigami.Units.iconSizes.large * 1.15)
            implicitHeight: implicitWidth
            source: root.iconSource
            fallback: root.iconFallback
            isMask: root.iconIsMask
            color: root.iconColor
            opacity: root.iconOpacity
            Accessible.ignored: true
        }

        Label {
            objectName: "osdCardLabel"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.labelText
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Kirigami.Theme.defaultFont.pointSize
            font.weight: Font.DemiBold
            color: root.labelColor
            wrapMode: Text.WordWrap
            maximumLineCount: root.maximumLineCount
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }
}
