// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// Clock trigger button on the top panel. Supports a recessed Clock Well pill
// with optional standby CPU and MPRIS equalizer indicators while preserving the
// fixed tabular time/date label budget so seconds never move neighbors.
AbstractButton {
    id: root
    property string accessibleName: ""
    property bool showLabel: true
    property real maximumLabelWidth: Number.POSITIVE_INFINITY
    property real reservedLabelWidth: 0
    property bool motionEnabled: true
    property string toolTipText: ""
    property real tooltipAnchorFloorY: 0
    property bool recessed: true
    property bool showCpuPill: false
    property real cpuPercent: -1
    property bool showWeatherPill: false
    property bool weatherConfigured: false
    property bool weatherHasForecast: false
    property int weatherTemp: 0
    property string weatherIcon: "weather-none-available"
    property bool showMediaPill: false
    property bool spectrumMulticolor: true
    property bool mediaAvailable: false
    property bool mediaPlaying: false
    property real availableBarHeight: 0
    readonly property int verticalMargin: root.availableBarHeight > 0
        ? (root.recessed
            ? Math.max(3, Math.round(root.availableBarHeight * 0.14))
            : Math.max(2, Math.round(root.availableBarHeight * 0.10)))
        : 0
    readonly property real maxWellHeight: root.availableBarHeight > 0
        ? Math.max(18, root.availableBarHeight - root.verticalMargin * 2)
        : Number.POSITIVE_INFINITY
    readonly property real preferredWellHeight: root.availableBarHeight > 0
        ? Math.min(Kirigami.Units.gridUnit * 2.2,
            Math.max(Kirigami.Units.gridUnit * 1.45, Math.round(root.availableBarHeight * 0.72)))
        : Kirigami.Units.gridUnit * 1.75
    readonly property int adaptiveVerticalPadding: root.availableBarHeight > 0
        ? Math.max(1, Math.min(Kirigami.Units.smallSpacing,
            Math.floor((root.maxWellHeight - contentRow.implicitHeight) / 2)))
        : Kirigami.Units.smallSpacing
    readonly property real adaptivePillHeight: root.availableBarHeight > 0
        ? Math.max(14, Math.min(Kirigami.Units.gridUnit * 1.08, root.maxWellHeight - 6))
        : Math.max(Kirigami.Units.gridUnit * 1.05, cpuPillLabel.implicitHeight + 4)
    readonly property bool focusVisible: root.activeFocus && root.Window.active
    property bool selected: false
    property bool selectionActive: root.selected
    property bool pointerHovered: root.hovered
    readonly property bool hoverEmphasis: root.pointerHovered && !root.selectionActive
    readonly property bool cpuPillVisible: root.recessed && root.showCpuPill && root.cpuPercent >= 0
    readonly property bool weatherPillVisible: root.recessed && root.showWeatherPill
        && root.weatherConfigured && root.weatherHasForecast
    readonly property bool mediaPillVisible: root.recessed && root.showMediaPill && root.mediaAvailable
    readonly property real standbyChromeWidth:
        (root.cpuPillVisible ? cpuPill.implicitWidth + contentRow.spacing : 0)
        + (root.weatherPillVisible ? weatherPill.implicitWidth + contentRow.spacing : 0)
        + (root.mediaPillVisible ? mediaPill.implicitWidth + contentRow.spacing : 0)
    readonly property color contentColor: root.enabled
        ? Kirigami.Theme.textColor
        : Kirigami.Theme.disabledTextColor

    objectName: "topBarClock"
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    padding: Kirigami.Units.smallSpacing
    leftPadding: root.recessed ? Kirigami.Units.mediumSpacing * 1.2 : Kirigami.Units.mediumSpacing
    rightPadding: root.recessed ? Kirigami.Units.mediumSpacing * 1.2 : Kirigami.Units.mediumSpacing
    topPadding: root.adaptiveVerticalPadding
    bottomPadding: root.adaptiveVerticalPadding
    implicitWidth: (root.showLabel && root.text.length > 0
        ? Math.min(root.maximumLabelWidth,
            Math.max(root.reservedLabelWidth, clockLabel.implicitWidth))
        : 0) + root.standbyChromeWidth + leftPadding + rightPadding
    implicitHeight: root.availableBarHeight > 0
        ? Math.min(root.maxWellHeight,
            Math.max(contentRow.implicitHeight + topPadding + bottomPadding, root.preferredWellHeight))
        : Math.max(Kirigami.Units.gridUnit * 1.75,
            contentRow.implicitHeight + topPadding + bottomPadding)
    font: Kirigami.Theme.defaultFont
    Accessible.name: root.accessibleName.length > 0 ? root.accessibleName : root.text
    Accessible.role: Accessible.Button
    Accessible.onPressAction: root.clicked()
    PunchiBalloonTooltip {
        objectName: "topBarClockTooltip"
        targetItem: root
        preferredEdge: "bottom"
        anchorBottomFloorY: root.tooltipAnchorFloorY
        text: root.toolTipText
        visible: root.hoverEmphasis && root.toolTipText.length > 0
    }

    PunchiPointerCursor {
        objectName: "topBarClockCursor"
    }

    contentItem: RowLayout {
        id: contentRow
        spacing: Kirigami.Units.smallSpacing

        Label {
            id: clockLabel
            objectName: "topBarClockLabel"
            visible: root.showLabel && root.text.length > 0
            text: root.text
            textFormat: Text.PlainText
            font: root.font
            color: root.contentColor
            elide: Text.ElideRight
            Layout.maximumWidth: root.maximumLabelWidth
            Layout.preferredWidth: Math.min(root.maximumLabelWidth,
                Math.max(root.reservedLabelWidth, implicitWidth))
            Layout.alignment: Qt.AlignVCenter
        }

        Rectangle {
            id: weatherPill
            objectName: "topBarClockWeatherPill"
            visible: root.weatherPillVisible
            implicitWidth: weatherPillRow.implicitWidth + Kirigami.Units.smallSpacing * 2
            implicitHeight: Math.max(root.adaptivePillHeight, weatherPillLabel.implicitHeight + 2)
            radius: height / 2
            color: root.selected
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.24)
                : Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
            Layout.alignment: Qt.AlignVCenter

            Row {
                id: weatherPillRow
                anchors.centerIn: parent
                spacing: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.6))

                Kirigami.Icon {
                    source: root.weatherIcon
                    fallback: "weather-none-available"
                    implicitWidth: Math.max(12, Math.round(root.adaptivePillHeight * 0.72))
                    implicitHeight: implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.ignored: true
                }

                Label {
                    id: weatherPillLabel
                    text: root.weatherHasForecast ? qsTr("%1°").arg(root.weatherTemp) : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.textColor
                    textFormat: Text.PlainText
                }
            }
        }

        Rectangle {
            id: cpuPill
            objectName: "topBarClockCpuPill"
            visible: root.cpuPillVisible
            implicitWidth: cpuPillRow.implicitWidth + Kirigami.Units.smallSpacing * 2
            implicitHeight: Math.max(root.adaptivePillHeight, cpuPillLabel.implicitHeight + 2)
            radius: height / 2
            color: root.selected
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.24)
                : Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
            Layout.alignment: Qt.AlignVCenter

            TextMetrics {
                id: cpuMaxMetrics
                font: cpuPillLabel.font
                text: qsTr("%1%").arg(100)
            }

            TextMetrics {
                id: cpuWideDigitMetrics
                font: cpuPillLabel.font
                text: "000%"
            }

            Row {
                id: cpuPillRow
                anchors.centerIn: parent
                spacing: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: Kirigami.Theme.highlightColor
                    Accessible.ignored: true
                }

                Label {
                    id: cpuPillLabel
                    objectName: "topBarClockCpuLabel"
                    text: root.cpuPercent >= 0 ? qsTr("%1%").arg(Math.round(root.cpuPercent)) : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.textColor
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignRight
                    width: Math.ceil(Math.max(implicitWidth,
                        cpuMaxMetrics.advanceWidth, cpuWideDigitMetrics.advanceWidth))
                }
            }
        }

        Rectangle {
            id: mediaPill
            objectName: "topBarClockMediaPill"
            visible: root.mediaPillVisible
            implicitWidth: barsRow.implicitWidth + Kirigami.Units.smallSpacing * 2
            implicitHeight: Math.max(root.adaptivePillHeight,
                Math.min(root.adaptivePillHeight, Kirigami.Units.iconSizes.small))
            radius: height / 2
            color: root.mediaPlaying
                ? Qt.alpha(Kirigami.Theme.highlightColor, root.selected ? 0.35 : 0.16)
                : Qt.alpha(Kirigami.Theme.textColor, 0.08)
            Layout.alignment: Qt.AlignVCenter

            Row {
                id: barsRow
                anchors.centerIn: parent
                spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.45))

                Repeater {
                    model: [
                        { rest: 0.45, lo: 0.30, hi: 0.92, dur: 460 },
                        { rest: 0.72, lo: 0.38, hi: 1.00, dur: 380 },
                        { rest: 0.55, lo: 0.28, hi: 0.85, dur: 520 }
                    ]
                    delegate: Item {
                        id: eqSlot
                        required property int index
                        required property var modelData
                        readonly property real maxBarHeight: Math.max(8, mediaPill.implicitHeight - 6)
                        property real level: eqSlot.modelData.rest
                        width: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                        height: eqSlot.maxBarHeight

                        SequentialAnimation on level {
                            running: root.visible && root.mediaPillVisible
                                && root.mediaPlaying && root.motionEnabled
                                && Kirigami.Units.longDuration > 0
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: eqSlot.modelData.hi
                                duration: eqSlot.modelData.dur
                                easing.type: PunchiMotion.referenceInOutQuad
                            }
                            NumberAnimation {
                                to: eqSlot.modelData.lo
                                duration: eqSlot.modelData.dur
                                easing.type: PunchiMotion.referenceInOutQuad
                            }
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(3, Math.round(parent.height * (root.mediaPlaying
                                ? (root.motionEnabled && Kirigami.Units.longDuration > 0
                                    ? eqSlot.level : eqSlot.modelData.hi * 0.85)
                                : eqSlot.modelData.rest)))
                            radius: width / 2
                            color: root.mediaPlaying
                                ? (root.spectrumMulticolor
                                    ? (eqSlot.index === 1
                                        ? Kirigami.Theme.positiveTextColor
                                        : (eqSlot.index === 2
                                            ? Kirigami.Theme.neutralTextColor
                                            : Kirigami.Theme.highlightColor))
                                    : Kirigami.Theme.highlightColor)
                                : Kirigami.Theme.disabledTextColor
                        }
                    }
                }
            }
        }
    }

    background: Rectangle {
        objectName: "topBarClockBackground"
        radius: root.recessed ? height / 2 : Kirigami.Units.cornerRadius * 2
        color: root.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.30)
            : root.selected ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
            : root.hoverEmphasis ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
            : root.recessed ? Qt.alpha(Kirigami.Theme.textColor, 0.06)
            : "transparent"
        border.width: root.focusVisible
            ? Math.max(1, Kirigami.Units.smallSpacing / 4)
            : (root.recessed ? 1 : 0)
        border.color: root.focusVisible
            ? Kirigami.Theme.highlightColor
            : (root.selected
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                : Qt.alpha(Kirigami.Theme.textColor, 0.10))

        Behavior on color {
            enabled: root.motionEnabled && Kirigami.Units.longDuration > 0
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }
    }
}
