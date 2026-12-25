// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Control Centre extra button/row for toggling the global Plasma light/dark theme.
RowLayout {
    id: root
    property var control: null
    signal settingsRequested()
    objectName: "topBarThemeControl"
    visible: !!(root.control && root.control.available)
    spacing: Kirigami.Units.smallSpacing

    Kirigami.Icon {
        source: "contrast-symbolic"
        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
        Accessible.ignored: true
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Label {
            objectName: "topBarThemeTitle"
            text: qsTr("Dark mode")
            font: Kirigami.Theme.defaultFont
            color: Kirigami.Theme.textColor
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Label {
            objectName: "topBarThemeTargetLabel"
            visible: text.length > 0
            text: root.control && root.control.targetPackage
                ? qsTr("Switch to %1").arg(root.control.targetPackage) : ""
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    Switch {
        objectName: "topBarThemeSwitch"
        PunchiPointerCursor {}
        checked: !!(root.control && root.control.darkMode)
        enabled: !!(root.control && root.control.available && !root.control.pending)
        Accessible.name: qsTr("Dark mode")
        onToggled: if (root.control) root.control.toggle()
    }

    ToolButton {
        id: themeSettingsButton
        objectName: "topBarThemeSettings"
        PunchiPointerCursor {}
        icon.name: "settings-configure"
        Accessible.name: qsTr("Theme settings")
        onClicked: root.settingsRequested()
        PunchiBalloonTooltip {
            objectName: "topBarThemeSettingsTooltip"
            targetItem: themeSettingsButton
            text: themeSettingsButton.Accessible.name
            textFormat: Text.PlainText
            visible: themeSettingsButton.hovered && !themeSettingsButton.pressed
        }
    }
}
