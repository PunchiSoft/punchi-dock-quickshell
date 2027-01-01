// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

ColumnLayout {
    id: root
    property string title: ""
    property string titleIconName: ""
    property Component titleIconComponent: null
    property string minimumText: ""
    property string nearMinimumText: ""
    // A descriptive low-range label, independent of the numeric input step.
    property real nearMinimumPosition: 0.15
    property bool showNearMinimumMarker: false
    property var guideValues: []
    property string maximumText: ""
    property string controlName: ""
    property bool showValue: false
    property string valueUnit: "%"
    // Complete readout for a value that is neither a percentage nor pixels.
    property string valueText: ""
    // Opt-in default value for per-slider reset (double-click, inline undo
    // button) and a distinct guide tick when it differs from nearMinimumText.
    property real defaultValue: NaN
    property bool showDefaultMarker: false
    property real captionResetValue: NaN
    property string defaultText: ""
    property string defaultValueText: ""
    property string disabledHint: ""
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias value: slider.value
    readonly property bool controlHasFocus: slider.activeFocus
    readonly property bool hasDefaultValue: Number.isFinite(root.defaultValue)
    readonly property bool atDefaultValue: root.hasDefaultValue
        && Math.abs(root.value - root.defaultValue) < 0.005
    readonly property bool interactionActive: slider.hovered || slider.visualFocus
        || slider.pressed || resetButton.hovered || resetButton.visualFocus
        || captionResetArea.containsMouse || defaultResetArea.containsMouse
    readonly property bool captionResetEnabled: root.enabled
        && (Number.isFinite(root.captionResetValue)
            || (root.showNearMinimumMarker && root.hasDefaultValue))
    readonly property real effectiveCaptionResetValue: Number.isFinite(root.captionResetValue)
        ? root.captionResetValue : root.defaultValue
    readonly property string formattedDefaultText: root.defaultValueText.length > 0
        ? root.defaultValueText
        : root.valueUnit === "px"
            ? qsTr("%1 px").arg(Math.round(root.defaultValue))
            : qsTr("%1 %").arg(Math.round(root.defaultValue))
    signal moved(real value)
    spacing: Kirigami.Units.smallSpacing
    function focusControl(): void { slider.forceActiveFocus() }
    function emitReset(target: real): void {
        if (!root.enabled || !Number.isFinite(target)) return
        const safeTarget = target === 0 ? 0 : target
        if (root.value !== safeTarget) root.moved(safeTarget)
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            visible: root.titleIconComponent === null && root.titleIconName.length > 0
            source: root.titleIconName
            isMask: true
            color: Kirigami.Theme.disabledTextColor
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Accessible.ignored: true
        }
        Loader {
            visible: root.titleIconComponent !== null
            sourceComponent: root.titleIconComponent
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Accessible.ignored: true
        }
        Label {
            Layout.fillWidth: true
            text: root.title
            textFormat: Text.PlainText
        }
        ToolButton {
            id: resetButton
            objectName: root.controlName + "ResetButton"
            visible: root.enabled && root.hasDefaultValue && !root.atDefaultValue
            flat: true
            focusPolicy: Qt.TabFocus
            padding: 0
            implicitWidth: Kirigami.Units.iconSizes.small + 4
            implicitHeight: implicitWidth
            Accessible.name: qsTr("Reset to default (%1)").arg(root.formattedDefaultText)
            onClicked: root.emitReset(root.defaultValue)
            contentItem: Kirigami.Icon {
                anchors.centerIn: parent
                source: "edit-undo-symbolic"
                isMask: true
                color: (resetButton.hovered || resetButton.activeFocus)
                    ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                Accessible.ignored: true
            }
            HoverHandler {
                enabled: resetButton.visible
                cursorShape: Qt.PointingHandCursor
            }
            PunchiBalloonTooltip {
                targetItem: resetButton
                preferredEdge: "top"
                text: resetButton.Accessible.name
                visible: resetButton.visible && (resetButton.hovered || resetButton.activeFocus)
            }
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
        TapHandler {
            acceptedButtons: Qt.LeftButton
            enabled: root.enabled && root.hasDefaultValue
            gesturePolicy: TapHandler.DragThreshold
            grabPermissions: PointerHandler.ApprovesTakeOverByAnything
            onDoubleTapped: root.emitReset(root.defaultValue)
        }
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
    readonly property real defaultMarkerPosition: root.hasDefaultValue && root.to > root.from
        ? Math.max(0, Math.min(1, (root.defaultValue - root.from) / (root.to - root.from))) : 0
    readonly property real effectiveDefaultMarkerPosition: slider.mirrored
        ? 1 - root.defaultMarkerPosition : root.defaultMarkerPosition
    readonly property real defaultMarkerCenterX: root.startMarkerCenterX
        + root.trackSpan * root.effectiveDefaultMarkerPosition
    readonly property bool hasDistinctDefaultMarker: root.showDefaultMarker && root.hasDefaultValue
        && root.to > root.from
        && (root.nearMinimumText.length === 0
            || Math.abs(root.defaultMarkerPosition - root.clampedNearMinimumPosition) > 0.005)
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

        Repeater {
            model: root.guideValues
            delegate: Rectangle {
                required property real modelData
                required property int index
                objectName: root.controlName + "GuideMarker-" + index
                readonly property real fraction: root.to > root.from
                    ? (modelData - root.from) / (root.to - root.from) : 0
                x: Math.round(root.startMarkerCenterX + root.trackSpan
                    * (slider.mirrored ? 1 - fraction : fraction) - width / 2)
                visible: fraction > 0 && fraction < 1
                    && (root.nearMinimumText.length === 0 || Math.abs(x - root.nearMinimumCenterX) > 3)
                width: 1
                height: 5
                y: 1
                color: markerRow.mutedTickColor
                Accessible.ignored: true
            }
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
            objectName: root.controlName + "DefaultMarker"
            x: Math.round(root.defaultMarkerCenterX - width / 2)
            y: 0
            width: 2
            height: 7
            radius: 1
            visible: root.hasDistinctDefaultMarker
            color: root.atDefaultValue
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
        readonly property real nearMinimumX: captions.nearMinimumFitsInline
            ? Math.max(captions.minNearX,
                Math.min(captions.maxNearX, root.nearMinimumCenterX - nearMinimumLabel.width / 2))
            : Math.max(0, Math.min(Math.max(0, captions.width - nearMinimumLabel.width),
                root.nearMinimumCenterX - nearMinimumLabel.width / 2))
        readonly property bool defaultOnRightOfNear: !nearMinimumLabel.visible
            || root.defaultMarkerCenterX >= root.nearMinimumCenterX
        readonly property real minDefaultX: !nearMinimumLabel.visible
            ? captions.minNearX
            : (captions.nearMinimumFitsInline && captions.defaultOnRightOfNear
                ? captions.nearMinimumX + nearMinimumLabel.width + Kirigami.Units.largeSpacing
                : captions.minNearX)
        readonly property real maxDefaultX: !nearMinimumLabel.visible
            ? captions.maxNearX
            : (captions.nearMinimumFitsInline && !captions.defaultOnRightOfNear
                ? captions.nearMinimumX - Kirigami.Units.largeSpacing - defaultLabel.width
                : captions.width - captions.rightLabelWidth
                    - Kirigami.Units.largeSpacing - defaultLabel.width)
        readonly property bool defaultFitsInline: defaultLabel.visible
            && captions.maxDefaultX >= captions.minDefaultX
        readonly property real defaultX: captions.defaultFitsInline
            ? Math.max(captions.minDefaultX,
                Math.min(captions.maxDefaultX, root.defaultMarkerCenterX - defaultLabel.width / 2))
            : Math.max(0, Math.min(Math.max(0, captions.width - defaultLabel.width),
                root.defaultMarkerCenterX - defaultLabel.width / 2))
        readonly property bool anyCaptionWrapped:
            (nearMinimumLabel.visible && !captions.nearMinimumFitsInline)
            || (defaultLabel.visible && !captions.defaultFitsInline)
        implicitHeight: !captions.anyCaptionWrapped
            ? Math.max(captions.edgeRowHeight,
                nearMinimumLabel.visible ? nearMinimumLabel.implicitHeight : 0,
                defaultLabel.visible ? defaultLabel.implicitHeight : 0)
            : captions.edgeRowHeight + Math.round(Kirigami.Units.smallSpacing / 2)
                + Math.max(nearMinimumLabel.visible ? nearMinimumLabel.implicitHeight : 0,
                    defaultLabel.visible ? defaultLabel.implicitHeight : 0)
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
            color: (root.captionResetEnabled && captionResetArea.containsMouse)
                ? Kirigami.Theme.highlightColor
                : Kirigami.Theme.textColor
            opacity: root.enabled ? 1 : 0.5
            MouseArea {
                id: captionResetArea
                anchors.fill: parent
                enabled: root.captionResetEnabled
                hoverEnabled: root.captionResetEnabled
                cursorShape: root.captionResetEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.emitReset(root.effectiveCaptionResetValue)
            }
        }
        Label {
            id: defaultLabel
            objectName: root.controlName + "DefaultLabel"
            x: captions.defaultX
            y: captions.defaultFitsInline
                ? 0
                : captions.edgeRowHeight + Math.round(Kirigami.Units.smallSpacing / 2)
            text: root.defaultText
            visible: root.hasDistinctDefaultMarker && text.length > 0
            font: Kirigami.Theme.smallFont
            color: (root.enabled && root.hasDefaultValue && defaultResetArea.containsMouse)
                ? Kirigami.Theme.highlightColor
                : Kirigami.Theme.textColor
            opacity: root.enabled ? 1 : 0.5
            MouseArea {
                id: defaultResetArea
                anchors.fill: parent
                enabled: root.enabled && root.hasDefaultValue && defaultLabel.visible
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.emitReset(root.defaultValue)
            }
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
    Label {
        objectName: root.controlName + "DisabledHint"
        Layout.fillWidth: true
        visible: !root.enabled && root.disabledHint.length > 0
        text: root.disabledHint
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
    }
}
