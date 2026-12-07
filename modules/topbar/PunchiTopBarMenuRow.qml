// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Compact menu row with elided label and optional right-aligned passive
// keycap shortcut pills joined by '+' separators.
ItemDelegate {
    id: root
    property string shortcutText: ""
    property string labelObjectName: ""
    property string shortcutObjectName: ""
    readonly property alias shortcutTokens: shortcutContainer.shortcutTokens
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
        PunchiShortcutKeycaps {
            id: shortcutContainer
            shortcutText: root.shortcutText
            shortcutObjectName: root.shortcutObjectName
            activeEnabled: root.enabled
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
