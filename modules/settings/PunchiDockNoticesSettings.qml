// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// General -> Notices and warnings card: opt-out toggle for native Punchi
// audio popup warnings (first PunchiSound mode activation and volume > 100%).
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "generalNoticesSettingsCard"
    Layout.fillWidth: true
    title: qsTr("Notices and warnings")

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show audio popup warnings")
        showSeparator: false
        Switch {
            id: audioWarningsSwitch
            objectName: "generalAudioWarningsEnabled"
            Accessible.name: qsTr("Show audio popup warnings")
            checked: root.settings.audioWarningsEnabled
            onToggled: root.settings.audioWarningsEnabled = checked
        }
    }

    Label {
        objectName: "generalAudioWarningsHint"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: qsTr("Shown when activating a PunchiSound mode for the first time or raising volume above 100%.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }
}
