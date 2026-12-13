// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// One top-panel trigger. The content item is built here instead of relying on
// the active Qt Quick Controls style: the Bubble/Breeze style paints a tool
// button through its own background and leaves a custom-background button with
// a zero-width content area, which made the whole bar empty under the system
// style. Icon-only mode keeps the accessible name; hover never takes focus; the
// focus ring stays distinct from the hover fill.
AbstractButton {
    id: root
    property string accessibleName: ""
    property string iconName: ""
    // Used only when the preferred icon name no longer resolves in the active
    // theme; the stored preference is never rewritten by the fallback.
    property string fallbackIconName: ""
    property int trailingPercent: -1
    readonly property real trailingPercentWidth: percentage.item
        ? (percentage.item as Item).implicitWidth + contentRow.spacing : 0
    property bool showLabel: true
    property real maximumLabelWidth: Number.POSITIVE_INFINITY
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property bool motionEnabled: true
    property string toolTipText: ""
    property real tooltipAnchorFloorY: 0
    property bool hasAccentColor: false
    property bool monochromeIcon: false
    property color accentColor: Kirigami.Theme.highlightColor
    signal middleClicked()
    readonly property bool focusVisible: root.activeFocus && root.Window.active
    property bool selected: false
    property bool selectionActive: root.selected
    property bool pointerHovered: root.hovered
    readonly property bool hoverEmphasis: root.pointerHovered && !root.selectionActive
    readonly property color contentColor: root.enabled
        ? Kirigami.Theme.textColor
        : Kirigami.Theme.disabledTextColor
    objectName: "topBarButton"
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    padding: Kirigami.Units.smallSpacing
    leftPadding: Kirigami.Units.mediumSpacing
    rightPadding: Kirigami.Units.mediumSpacing
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    implicitWidth: (root.showLabel && root.text.length > 0
        ? contentRow.implicitWidth
        : (root.iconName.length > 0 ? root.iconSize : 0) + root.trailingPercentWidth)
        + leftPadding + rightPadding
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.75,
        contentRow.implicitHeight + topPadding + bottomPadding)
    font: Kirigami.Theme.defaultFont
    Accessible.name: root.accessibleName.length > 0 ? root.accessibleName : root.text
    Accessible.role: Accessible.Button
    Accessible.onPressAction: root.clicked()
    PunchiBalloonTooltip {
        objectName: "topBarButtonTooltip"
        targetItem: root
        preferredEdge: "bottom"
        anchorBottomFloorY: root.tooltipAnchorFloorY
        text: root.toolTipText
        visible: root.hoverEmphasis && root.toolTipText.length > 0
    }
    PunchiPointerCursor {
        objectName: "topBarButtonCursor"
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.middleClicked()
    }
    contentItem: RowLayout {
        id: contentRow
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            objectName: "topBarButtonIcon"
            source: root.iconName
            fallback: root.fallbackIconName
            visible: root.iconName.length > 0
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            Layout.alignment: Qt.AlignVCenter
            isMask: root.hasAccentColor || root.monochromeIcon
            color: root.hasAccentColor ? root.accentColor : root.contentColor
            Accessible.ignored: true
        }
        Loader {
            id: percentage
            active: root.trailingPercent >= 0
            visible: active
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: PunchiTopBarPercentageChip {
                objectName: "topBarBatteryPercentageChip"
                percent: root.trailingPercent
                emphasized: root.selected
            }
        }
        Label {
            objectName: "topBarButtonLabel"
            visible: root.showLabel && root.text.length > 0
            text: root.text
            textFormat: Text.PlainText
            font: root.font
            color: root.contentColor
            elide: Text.ElideRight
            Layout.maximumWidth: root.maximumLabelWidth
            Layout.preferredWidth: Math.min(implicitWidth, root.maximumLabelWidth)
            Layout.alignment: Qt.AlignVCenter
        }
    }
    background: Rectangle {
        objectName: "topBarButtonBackground"
        radius: Kirigami.Units.cornerRadius * 2
        color: root.pressed ? Qt.alpha(root.hasAccentColor ? root.accentColor : Kirigami.Theme.highlightColor, 0.3)
            : root.selected ? Qt.alpha(root.hasAccentColor ? root.accentColor : Kirigami.Theme.highlightColor, 0.22)
            : root.hoverEmphasis ? Qt.alpha(root.hasAccentColor ? root.accentColor : Kirigami.Theme.highlightColor, 0.14)
            : (root.hasAccentColor ? Qt.alpha(root.accentColor, 0.16) : "transparent")
        border.width: root.focusVisible ? Math.max(1, Kirigami.Units.smallSpacing / 4)
            : (root.hasAccentColor ? 1 : 0)
        border.color: root.focusVisible ? Kirigami.Theme.highlightColor : Qt.alpha(root.accentColor, 0.45)
        Behavior on color {
            enabled: root.motionEnabled
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }
    }
}
