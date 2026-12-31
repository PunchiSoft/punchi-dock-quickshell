// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Grouped settings card: a small group label above a rounded frame whose rows
// are separated by inset hairlines. The frame samples the shared settings
// surface so the fill and the rounded corners stay visible in every scheme.
ColumnLayout {
    id: root
    objectName: "settingsCard"
    property string title: ""
    property string titleIconName: ""
    property Component titleIconComponent: null
    property string infoText: ""
    property string infoAccessibleName: ""
    default property alias cardContent: contentColumn.data
    readonly property real inset: Kirigami.Units.largeSpacing
    spacing: Kirigami.Units.smallSpacing
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: root.inset
        Layout.rightMargin: Kirigami.Units.smallSpacing
        visible: root.title.length > 0 || root.infoText.length > 0
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            visible: root.titleIconComponent === null && root.titleIconName.length > 0
            source: root.titleIconName
            isMask: true
            color: Kirigami.Theme.highlightColor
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
            objectName: "settingsCardTitle"
            Layout.fillWidth: true
            visible: root.title.length > 0
            text: root.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
        }
        ToolButton {
            id: infoButton
            objectName: root.objectName + "InfoButton"
            visible: root.infoText.length > 0
            flat: true
            focusPolicy: Qt.TabFocus
            padding: 0
            implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
            implicitHeight: implicitWidth
            Accessible.name: root.infoAccessibleName.length > 0
                ? root.infoAccessibleName : root.title
            contentItem: Kirigami.Icon {
                anchors.centerIn: parent
                source: "help-about-symbolic"
                isMask: true
                color: (infoButton.hovered || infoButton.activeFocus)
                    ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                Accessible.ignored: true
            }
            HoverHandler {
                enabled: infoButton.visible
                cursorShape: Qt.PointingHandCursor
            }
            PunchiBalloonTooltip {
                objectName: root.objectName + "InfoTooltip"
                targetItem: infoButton
                preferredEdge: "top"
                text: root.infoText
                visible: infoButton.visible && (infoButton.hovered || infoButton.activeFocus)
            }
        }
    }
    PunchiSettingsCardFrame {
        id: frame
        objectName: "settingsCardFrame"
        Layout.fillWidth: true
        implicitHeight: contentColumn.implicitHeight
        ColumnLayout {
            id: contentColumn
            objectName: "settingsCardContent"
            width: parent.width
            spacing: 0
        }
    }
}
