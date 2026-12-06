// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// Segmented 4-tab container hosted inside the top-panel clock PunchiTopBarPopup.
ColumnLayout {
    id: root
    property date now: new Date()
    property var hostInfo: null
    property var media: null
    property var telemetry: null
    property var desktops: null
    property bool reducedMotion: false
    property int currentTab: 0

    signal systemMonitorRequested()

    objectName: "topBarClockBalloon"
    spacing: Kirigami.Units.smallSpacing * 1.5

    function openCurrentMonth(): void {
        dashboardTab.openCurrentMonth()
    }
    function focusFirst(): void {
        if (root.currentTab === 0) dashboardTab.focusFirst()
        else tabBar.forceActiveFocus(Qt.PopupFocusReason)
    }

    Rectangle {
        id: tabBar
        objectName: "clockBalloonTabBar"
        readonly property real barHeight: Math.max(
            Math.round(Kirigami.Units.gridUnit * 1.7),
            tabRow.implicitHeight + 4)
        Layout.fillWidth: true
        Layout.minimumHeight: barHeight
        Layout.preferredHeight: barHeight
        implicitHeight: barHeight
        radius: Kirigami.Units.cornerRadius * 1.5
        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        RowLayout {
            id: tabRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            spacing: 2

            Repeater {
                model: [
                    { id: 0, label: qsTr("Dashboard"), obj: "clockBalloonTab-dashboard" },
                    { id: 1, label: qsTr("Performance"), obj: "clockBalloonTab-performance" },
                    { id: 2, label: qsTr("Media"), obj: "clockBalloonTab-media" },
                    { id: 3, label: qsTr("Desktops"), obj: "clockBalloonTab-desktops" }
                ]
                delegate: ToolButton {
                    id: tabButton
                    required property var modelData
                    readonly property bool selectedTab: root.currentTab === modelData.id
                    objectName: modelData.obj
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: implicitHeight
                    checkable: true
                    checked: selectedTab
                    text: modelData.label
                    font: Kirigami.Theme.smallFont
                    topPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                    bottomPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                    leftPadding: Kirigami.Units.smallSpacing
                    rightPadding: Kirigami.Units.smallSpacing
                    implicitWidth: tabLabel.implicitWidth + leftPadding + rightPadding
                    implicitHeight: Math.max(
                        Math.round(Kirigami.Units.gridUnit * 1.45),
                        tabLabel.implicitHeight + topPadding + bottomPadding)
                    Accessible.name: modelData.label
                    Accessible.role: Accessible.PageTab
                    Accessible.checked: selectedTab
                    onClicked: root.currentTab = modelData.id
                    contentItem: Label {
                        id: tabLabel
                        text: tabButton.text
                        font.family: tabButton.font.family
                        font.pointSize: tabButton.font.pointSize
                        font.weight: tabButton.selectedTab ? Font.DemiBold : Font.Normal
                        color: tabButton.selectedTab ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    background: Rectangle {
                        radius: Math.max(2, Kirigami.Units.cornerRadius)
                        color: tabButton.selectedTab
                            ? Kirigami.Theme.backgroundColor
                            : (tabButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                        border.width: tabButton.selectedTab || tabButton.visualFocus ? 1 : 0
                        border.color: tabButton.visualFocus
                            ? Kirigami.Theme.focusColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    }
                }
            }
        }
    }

    Item {
        id: tabViewport
        Layout.fillWidth: true
        implicitHeight: Math.max(
            dashboardTab.visible ? dashboardTab.implicitHeight : 0,
            performancePlaceholder.visible ? performancePlaceholder.implicitHeight : 0,
            mediaPlaceholder.visible ? mediaPlaceholder.implicitHeight : 0,
            desktopsPlaceholder.visible ? desktopsPlaceholder.implicitHeight : 0)

        Behavior on implicitHeight {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.drawer
            }
        }

        PunchiTopBarClockDashboard {
            id: dashboardTab
            width: tabViewport.width
            visible: root.currentTab === 0
            now: root.now
            hostInfo: root.hostInfo
            media: root.media
            telemetry: root.telemetry
            desktops: root.desktops
            reducedMotion: root.reducedMotion
            onTabRequested: index => { root.currentTab = index }
            onSystemMonitorRequested: root.systemMonitorRequested()
        }

        PunchiTopBarSection {
            id: performancePlaceholder
            objectName: "clockPerformanceTab"
            width: tabViewport.width
            visible: root.currentTab === 1
            padding: Kirigami.Units.largeSpacing
            Label {
                text: qsTr("Performance telemetry")
                font.bold: true
                textFormat: Text.PlainText
            }
            Label {
                text: qsTr("Native CPU, memory, disk, and GPU gauges will appear once telemetry polling is enabled.")
                wrapMode: Text.Wrap
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
        }

        PunchiTopBarSection {
            id: mediaPlaceholder
            objectName: "clockMediaTab"
            width: tabViewport.width
            visible: root.currentTab === 2
            padding: Kirigami.Units.largeSpacing
            Label {
                text: qsTr("Extended media controls")
                font.bold: true
                textFormat: Text.PlainText
            }
            Label {
                text: qsTr("Expanded track controls and PipeWire audio visualizer will mount here.")
                wrapMode: Text.Wrap
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
        }

        PunchiTopBarSection {
            id: desktopsPlaceholder
            objectName: "clockDesktopsTab"
            width: tabViewport.width
            visible: root.currentTab === 3
            padding: Kirigami.Units.largeSpacing
            Label {
                text: qsTr("Virtual desktops")
                font.bold: true
                textFormat: Text.PlainText
            }
            Label {
                text: qsTr("KWin desktop switcher and workspace management will mount here.")
                wrapMode: Text.Wrap
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
        }
    }
}
