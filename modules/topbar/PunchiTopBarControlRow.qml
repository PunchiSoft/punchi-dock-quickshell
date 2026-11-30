// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Shared row of the quick controls: provider icon, name, confirmed status and
// the trailing control that changes the provider.
RowLayout {
    id: root
    property string iconName: ""
    property string title: ""
    property string statusText: ""
    property bool statusActive: false
    property bool compact: false
    property string detailsName: ""
    signal detailsRequested()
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
                source: root.iconName
                Layout.preferredWidth: root.compact ? Kirigami.Units.iconSizes.small
                    : Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                color: Kirigami.Theme.textColor
                Accessible.ignored: true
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
            background: Rectangle {
                radius: Kirigami.Units.cornerRadius
                color: detailsButton.hovered || detailsButton.pressed
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.12) : "transparent"
                border.width: detailsButton.visualFocus ? 1 : 0
                border.color: Kirigami.Theme.highlightColor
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
