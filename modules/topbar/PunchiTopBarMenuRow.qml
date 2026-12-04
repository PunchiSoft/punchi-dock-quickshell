// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiShortcutTokens.js" as ShortcutTokens

// Compact menu row with elided label and optional right-aligned passive
// keycap shortcut pills joined by '+' separators.
ItemDelegate {
    id: root
    property string shortcutText: ""
    property string labelObjectName: ""
    property string shortcutObjectName: ""
    readonly property var shortcutTokens: ShortcutTokens.tokenize(root.shortcutText)
    Layout.fillWidth: true
    Accessible.name: text
    Accessible.description: root.shortcutText
    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            source: root.icon.name
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Layout.alignment: Qt.AlignVCenter
            Accessible.ignored: true
        }
        Label {
            objectName: root.labelObjectName
            text: root.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            color: root.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        }
        RowLayout {
            id: shortcutContainer
            objectName: root.shortcutObjectName
            readonly property string text: root.shortcutText
            visible: root.shortcutTokens.length > 0
            spacing: 2
            Layout.alignment: Qt.AlignVCenter
            Accessible.ignored: true
            Repeater {
                model: root.shortcutTokens
                delegate: RowLayout {
                    id: tokenGroup
                    required property var modelData
                    required property int index
                    spacing: 2
                    Label {
                        objectName: root.shortcutObjectName
                            ? root.shortcutObjectName + "-plus-" + tokenGroup.index : ""
                        visible: tokenGroup.index > 0
                        text: "+"
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Rectangle {
                        objectName: root.shortcutObjectName
                            ? root.shortcutObjectName + "-cap-" + tokenGroup.index : ""
                        implicitWidth: Math.max(Kirigami.Units.gridUnit * 1.25,
                            tokenContent.implicitWidth + Kirigami.Units.smallSpacing * 1.5)
                        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.1,
                            tokenContent.implicitHeight + 2)
                        radius: Kirigami.Units.cornerRadius
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
                        Layout.alignment: Qt.AlignVCenter
                        Item {
                            id: tokenContent
                            anchors.centerIn: parent
                            implicitWidth: tokenGroup.modelData.kind === "icon"
                                ? capIcon.implicitWidth : capLabel.implicitWidth
                            implicitHeight: tokenGroup.modelData.kind === "icon"
                                ? capIcon.implicitHeight : capLabel.implicitHeight
                            width: implicitWidth
                            height: implicitHeight
                            Kirigami.Icon {
                                id: capIcon
                                visible: tokenGroup.modelData.kind === "icon"
                                source: tokenGroup.modelData.iconName || ""
                                implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 0.85)
                                implicitHeight: implicitWidth
                                width: implicitWidth
                                height: implicitHeight
                                color: root.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                            }
                            Label {
                                id: capLabel
                                visible: tokenGroup.modelData.kind !== "icon"
                                text: tokenGroup.modelData.label || ""
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                color: root.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                            }
                        }
                    }
                }
            }
        }
    }
}
