// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Shared row of the quick controls: provider icon, name, confirmed status and
// the trailing control that changes the provider.
RowLayout {
    id: root
    property string iconName: ""
    property bool iconClickable: false
    property bool iconEnabled: true
    property string iconTooltip: ""
    property string iconObjectName: "topBarControlIconButton"
    property string title: ""
    property string statusText: ""
    property bool statusActive: false
    property bool compact: false
    property string detailsName: ""
    property bool sectionEmphasis: false
    readonly property bool primaryFocused: detailsButton.visualFocus
    readonly property bool primaryPressed: detailsButton.pressed
    // Pointer owns the emphasis while it is over the row; keyboard focus only
    // paints when the pointer is elsewhere.
    property bool pointerEmphasis: detailsButton.hovered
    signal detailsRequested()
    signal iconClicked()
    default property alias trailing: trailingRow.data
    spacing: root.compact ? Kirigami.Units.smallSpacing : Kirigami.Units.mediumSpacing
    function focusDetails(): void { detailsButton.forceActiveFocus(Qt.PopupFocusReason) }
    Control {
        id: header
        Layout.fillWidth: true
        padding: 0
        contentItem: RowLayout {
            spacing: root.spacing
            Kirigami.Icon {
                objectName: "topBarControlIcon"
                visible: !root.iconClickable
                source: root.iconName
                Layout.preferredWidth: root.compact ? Kirigami.Units.iconSizes.small
                    : Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                color: Kirigami.Theme.textColor
                Accessible.ignored: true
            }
            ToolButton {
                id: iconButton
                objectName: root.iconObjectName
                visible: root.iconClickable
                enabled: root.iconEnabled
                display: AbstractButton.IconOnly
                flat: true
                padding: 0
                leftPadding: 0
                rightPadding: 0
                topPadding: 0
                bottomPadding: 0
                implicitWidth: root.compact ? Kirigami.Units.iconSizes.small + 4
                    : Kirigami.Units.iconSizes.smallMedium + 6
                implicitHeight: implicitWidth
                icon.name: root.iconName
                icon.width: root.compact ? Kirigami.Units.iconSizes.small
                    : Kirigami.Units.iconSizes.smallMedium
                icon.height: root.compact ? Kirigami.Units.iconSizes.small
                    : Kirigami.Units.iconSizes.smallMedium
                Accessible.name: root.iconTooltip
                Layout.alignment: Qt.AlignVCenter
                PunchiPointerCursor {}
                onClicked: root.iconClicked()
                PunchiBalloonTooltip {
                    objectName: root.iconObjectName + "Tooltip"
                    targetItem: iconButton
                    text: root.iconTooltip
                    textFormat: Text.PlainText
                    visible: root.iconClickable && root.iconTooltip.length > 0
                        && iconButton.hovered && !iconButton.pressed
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    objectName: "topBarControlTitle"
                    Layout.fillWidth: true
                    text: root.title
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.defaultFont
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }
                Label {
                    objectName: "topBarControlStatus"
                    Layout.fillWidth: true
                    visible: root.statusText.length > 0
                    text: root.statusText
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    color: root.statusActive ? Kirigami.Theme.textColor
                        : Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                }
            }
            Kirigami.Icon {
                visible: detailsButton.visible
                source: "go-next-symbolic"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Layout.preferredWidth
                Accessible.ignored: true
            }
        }
        ToolButton {
            id: detailsButton
            objectName: "topBarControlDetails"
            anchors.fill: header
            visible: root.detailsName.length > 0
            Accessible.name: root.detailsName
            onClicked: root.detailsRequested()
            // The whole header is the button that opens the detail. Paint the
            // same band the popups use so the click target is visible on hover
            // and keyboard focus instead of being an invisible overlay.
            background: PunchiPopupRowHighlight {
                objectName: "topBarControlDetailsHighlight"
                hovered: !root.sectionEmphasis && detailsButton.hovered && root.pointerEmphasis
                focused: !root.sectionEmphasis && detailsButton.visualFocus && !root.pointerEmphasis
                pressed: !root.sectionEmphasis && detailsButton.pressed
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
    }
    RowLayout {
        id: trailingRow
        spacing: root.compact ? Math.max(1, Math.round(Kirigami.Units.smallSpacing / 2))
            : Kirigami.Units.smallSpacing
        Layout.alignment: Qt.AlignVCenter
    }
}
