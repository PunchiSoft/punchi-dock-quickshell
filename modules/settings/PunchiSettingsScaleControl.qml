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
    // Complete readout for a value that is neither a percentage nor pixels.
    property string valueText: ""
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
            text: root.valueText.length > 0 ? root.valueText : root.valueUnit === "px"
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
        Accessible.description: root.valueText.length > 0 ? root.valueText : root.valueUnit === "px"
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
    readonly property real handleHalfWidth: slider.handle ? slider.handle.width / 2 : 0
    readonly property real trackSpan: Math.max(0,
        slider.availableWidth - (slider.handle ? slider.handle.width : 0))
    readonly property real startMarkerCenterX: slider.leftPadding + root.handleHalfWidth
    readonly property real endMarkerCenterX: root.startMarkerCenterX + root.trackSpan
    readonly property real clampedNearMinimumPosition: Math.max(0, Math.min(1, root.nearMinimumPosition))
    readonly property real effectiveNearMinimumPosition: slider.mirrored
        ? 1 - root.clampedNearMinimumPosition : root.clampedNearMinimumPosition
    readonly property real nearMinimumCenterX: root.startMarkerCenterX
        + root.trackSpan * root.effectiveNearMinimumPosition
    Item {
        id: markerRow
        objectName: root.controlName + "MarkerRow"
        Layout.fillWidth: true
        Layout.topMargin: -Math.round(Kirigami.Units.smallSpacing / 2)
        Layout.bottomMargin: -Math.round(Kirigami.Units.smallSpacing / 2)
        implicitHeight: 7
        readonly property color mutedTickColor: Kirigami.ColorUtils.linearInterpolation(
            Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.35)
        Accessible.ignored: true

        Rectangle {
            objectName: root.controlName + "MinimumMarker"
            x: Math.round(root.startMarkerCenterX - width / 2)
            y: 1
            width: 1
            height: 5
            color: markerRow.mutedTickColor
            visible: root.minimumText.length > 0
            Accessible.ignored: true
        }

        Rectangle {
            objectName: root.controlName + "RecommendedMarker"
            readonly property bool atRecommended: Math.abs(
                slider.visualPosition - root.effectiveNearMinimumPosition) < 0.005
            x: Math.round(root.nearMinimumCenterX - width / 2)
            y: 0
            width: 2
            height: 7
            radius: 1
            visible: root.nearMinimumText.length > 0
            color: (root.showNearMinimumMarker && atRecommended)
                ? Kirigami.Theme.highlightColor
                : markerRow.mutedTickColor
            Accessible.ignored: true
        }

        Rectangle {
            objectName: root.controlName + "MaximumMarker"
            x: Math.round(root.endMarkerCenterX - width / 2)
            y: 1
            width: 1
            height: 5
            color: markerRow.mutedTickColor
            visible: root.maximumText.length > 0
            Accessible.ignored: true
        }
    }
    Item {
        id: captions
        objectName: root.controlName + "Captions"
        Layout.fillWidth: true
        readonly property real leftLabelWidth: slider.mirrored ? maximumLabel.width : minimumLabel.width
        readonly property real rightLabelWidth: slider.mirrored ? minimumLabel.width : maximumLabel.width
        readonly property real minNearX: captions.leftLabelWidth + Kirigami.Units.largeSpacing
        readonly property real maxNearX: captions.width - captions.rightLabelWidth
            - Kirigami.Units.largeSpacing - nearMinimumLabel.width
        readonly property bool nearMinimumFitsInline: nearMinimumLabel.visible
            && captions.maxNearX >= captions.minNearX
        readonly property real edgeRowHeight: Math.max(minimumLabel.implicitHeight, maximumLabel.implicitHeight)
        implicitHeight: !nearMinimumLabel.visible
            ? captions.edgeRowHeight
            : (captions.nearMinimumFitsInline
                ? Math.max(captions.edgeRowHeight, nearMinimumLabel.implicitHeight)
                : captions.edgeRowHeight + Math.round(Kirigami.Units.smallSpacing / 2)
                    + nearMinimumLabel.implicitHeight)
        readonly property real nearMinimumX: captions.nearMinimumFitsInline
            ? Math.max(captions.minNearX,
                Math.min(captions.maxNearX, root.nearMinimumCenterX - nearMinimumLabel.width / 2))
            : Math.max(0, Math.min(Math.max(0, captions.width - nearMinimumLabel.width),
                root.nearMinimumCenterX - nearMinimumLabel.width / 2))
        Label {
            id: minimumLabel
            objectName: root.controlName + "MinimumLabel"
            x: slider.mirrored ? captions.width - width : 0
            y: 0
            text: root.minimumText
            font: Kirigami.Theme.smallFont
        }
        Label {
            id: nearMinimumLabel
            objectName: root.controlName + "NearMinimumLabel"
            x: captions.nearMinimumX
            y: captions.nearMinimumFitsInline
                ? 0
                : captions.edgeRowHeight + Math.round(Kirigami.Units.smallSpacing / 2)
            text: root.nearMinimumText
            visible: text.length > 0
            font: Kirigami.Theme.smallFont
        }
        Label {
            id: maximumLabel
            objectName: root.controlName + "MaximumLabel"
            x: slider.mirrored ? 0 : captions.width - width
            y: 0
            text: root.maximumText
            font: Kirigami.Theme.smallFont
        }
    }
}
