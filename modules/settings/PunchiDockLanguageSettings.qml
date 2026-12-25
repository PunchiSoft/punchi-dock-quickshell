// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../services/PunchiNativeLists.js" as PunchiNativeLists

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings

    readonly property var languageOptions: {
        const items = [
            {code: "auto", label: qsTr("Automatic")},
            {code: "en", label: qsTr("English")}
        ]
        const discovered = PunchiNativeLists.toArray(root.settings.availableLanguages)
        for (let i = 0; i < discovered.length; ++i) {
            const entry = discovered[i]
            if (!entry || typeof entry.code !== "string" || entry.code.length === 0)
                continue
            if (entry.code === "auto" || entry.code === "en")
                continue
            const label = typeof entry.label === "string" && entry.label.length > 0
                ? entry.label : entry.code
            items.push({code: entry.code, label: label})
        }
        return items
    }
    readonly property int selectedLanguageIndex: {
        const current = root.settings.languageMode || "auto"
        for (let i = 0; i < root.languageOptions.length; ++i) {
            if (root.languageOptions[i].code === current)
                return i
        }
        return 0
    }
    readonly property string activeLanguageLabel: {
        const active = root.settings.activeLanguage || "en"
        for (let i = 0; i < root.languageOptions.length; ++i) {
            if (root.languageOptions[i].code === active)
                return root.languageOptions[i].label
        }
        return active
    }

    objectName: "dockLanguageCard"
    Layout.fillWidth: true
    title: qsTr("Language")

    function focusFirst(): void {
        languageCombo.forceActiveFocus(Qt.TabFocusReason)
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Interface language")
        showSeparator: false
        ComboBox {
            id: languageCombo
            objectName: "languageModeSelector"
            Layout.minimumWidth: implicitWidth
            Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 11)
            model: root.languageOptions
            textRole: "label"
            currentIndex: root.selectedLanguageIndex
            Accessible.name: qsTr("Interface language")
            Accessible.description: root.settings.languageMode === "auto"
                ? qsTr("Currently using %1").arg(root.activeLanguageLabel) : ""
            onActivated: optionIndex => {
                const option = root.languageOptions[optionIndex]
                if (option) root.settings.languageMode = option.code
            }
        }
    }
    Label {
        objectName: "languageModeNote"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.settings.languageMode === "auto"
        text: qsTr("Follows your desktop language (%1). Falls back to English when no translation is available.").arg(root.activeLanguageLabel)
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
    }
}
