// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root
    property string title: ""
    property string minimumText: ""
    property string nearMinimumText: ""
    // A descriptive low-range label, independent of the numeric input step.
    property real nearMinimumPosition: 0.15
    property bool showNearMinimumMarker: false
    property string maximumText: ""
    property string controlName: ""
    property bool showValue: false
    property string valueUnit: "%"
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias value: slider.value
    readonly property bool controlHasFocus: slider.activeFocus
    signal moved(real value)
    spacing: Kirigami.Units.smallSpacing
    function focusControl(): void { slider.forceActiveFocus() }
    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: root.title
            textFormat: Text.PlainText
        }
        Label {
            objectName: root.controlName + "Value"
            visible: root.showValue
            text: root.valueUnit === "px"
                ? qsTr("%1 px").arg(Math.round(root.value))
                : qsTr("%1 %").arg(Math.round(root.value))
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
        }
    }
    Slider {
        id: slider
        objectName: root.controlName
        Layout.fillWidth: true
        Kirigami.StyleHints.tickMarkStepSize: -1
        Accessible.name: root.title
        Accessible.description: root.valueUnit === "px"
            ? qsTr("%1 px").arg(Math.round(value))
            : qsTr("%1%").arg(Math.round(value))
        onMoved: root.moved(value)
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                const boundary = event.key === Qt.Key_Home ? from : to
                if (value !== boundary) root.moved(boundary)
                event.accepted = true
            }
        }
    }
    readonly property real clampedNearMinimumPosition: Math.max(0, Math.min(1, root.nearMinimumPosition))
    readonly property real effectiveNearMinimumPosition: slider.mirrored
        ? 1 - root.clampedNearMinimumPosition : root.clampedNearMinimumPosition
    readonly property real nearMinimumCenterX: slider.leftPadding
        + (slider.handle ? slider.handle.width / 2 : 0)
        + Math.max(0, slider.availableWidth - (slider.handle ? slider.handle.width : 0))
          * root.effectiveNearMinimumPosition
    Item {
        id: nearMinimumMarkerRow
        Layout.fillWidth: true
        Layout.topMargin: -Kirigami.Units.smallSpacing
        Layout.bottomMargin: -Math.round(Kirigami.Units.smallSpacing / 2)
        implicitHeight: 6
        visible: root.showNearMinimumMarker && root.nearMinimumText.length > 0
        Accessible.ignored: true

        Rectangle {
            objectName: root.controlName + "RecommendedMarker"
            readonly property bool atRecommended: Math.abs(
                slider.visualPosition - root.effectiveNearMinimumPosition) < 0.005
            x: Math.round(root.nearMinimumCenterX - width / 2)
            width: 2
            height: parent.height
            radius: 1
            color: atRecommended
                ? Kirigami.Theme.highlightColor
                : Kirigami.ColorUtils.linearInterpolation(
                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.35)
            Accessible.ignored: true
        }
    }
    Item {
        id: captions
        Layout.fillWidth: true
        implicitHeight: Math.max(minimumLabel.implicitHeight, nearMinimumLabel.implicitHeight,
                                 maximumLabel.implicitHeight)
        readonly property real nearMinimumX: Math.max(
            minimumLabel.width + Kirigami.Units.largeSpacing,
            Math.min(width - maximumLabel.width - Kirigami.Units.largeSpacing - nearMinimumLabel.width,
                     root.nearMinimumCenterX - nearMinimumLabel.width / 2))
        Label {
            id: minimumLabel
            objectName: root.controlName + "MinimumLabel"
            x: slider.mirrored ? captions.width - width : 0
            text: root.minimumText
            font: Kirigami.Theme.smallFont
        }
        Label {
            id: nearMinimumLabel
            objectName: root.controlName + "NearMinimumLabel"
            x: captions.nearMinimumX
            text: root.nearMinimumText
            visible: text.length > 0
            font: Kirigami.Theme.smallFont
        }
        Label {
            id: maximumLabel
            objectName: root.controlName + "MaximumLabel"
            x: slider.mirrored ? 0 : captions.width - width
            text: root.maximumText
            font: Kirigami.Theme.smallFont
        }
    }
}
