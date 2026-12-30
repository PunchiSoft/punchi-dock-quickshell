// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "trayBehaviorSettingsCard"
    title: qsTr("Tray behavior")
    Layout.fillWidth: true

    readonly property var revealAnimationOptions: [
        {value: "elastic", text: qsTr("Elastic")},
        {value: "slide", text: qsTr("Slide")},
        {value: "fade", text: qsTr("Fade")},
        {value: "slide-fade", text: qsTr("Slide and fade")},
        {value: "none", text: qsTr("None")}
    ]

    function animationIndex(value): int {
        for (let i = 0; i < revealAnimationOptions.length; ++i)
            if (revealAnimationOptions[i].value === value)
                return i
        return 0
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Accordion mode")
        showSeparator: false
        Switch {
            id: autoHideSwitch
            objectName: "topBarTrayAutoHideEnabled"
            Accessible.name: qsTr("Accordion mode")
            Accessible.description: autoHideHelpNote.text
            checked: !!(root.settings && root.settings.topBarTrayAutoHideEnabled)
            onToggled: if (root.settings) root.settings.topBarTrayAutoHideEnabled = checked
        }
    }

    Label {
        id: autoHideHelpNote
        objectName: "topBarTrayAutoHideHelpNote"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        text: qsTr("Group icons to save space on the panel. Move the pointer over the arrow to reveal them.")
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.textColor
        textFormat: Text.PlainText
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    PunchiTopBarTrayAutoHidePreview {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        autoHideEnabled: !!(root.settings && root.settings.topBarTrayAutoHideEnabled)
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        enabled: autoHideSwitch.checked
        text: qsTr("Opening animation")
        showSeparator: false
        ComboBox {
            id: revealAnimationCombo
            objectName: "topBarTrayRevealAnimation"
            Accessible.name: qsTr("Opening animation")
            model: root.revealAnimationOptions.map(option => option.text)
            currentIndex: root.animationIndex(
                root.settings ? root.settings.topBarTrayRevealAnimation : "elastic")
            onActivated: function(index) {
                if (enabled && root.settings && index >= 0 && index < root.revealAnimationOptions.length)
                    root.settings.topBarTrayRevealAnimation = root.revealAnimationOptions[index].value
            }
        }
    }
}
