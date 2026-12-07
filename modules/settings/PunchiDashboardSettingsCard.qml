// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiPowerProfileColors.js" as PowerProfileColors

// Dashboard preferences inside Settings -> Panel -> Dashboard: weather clock
// pill, temperature unit, and active power-profile tile/badge color rules.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "dashboardSettingsCard"
    Layout.fillWidth: true
    title: qsTr("Dashboard")

    readonly property var weatherUnitOptions: [
        {value: "system", text: qsTr("System locale")},
        {value: "celsius", text: qsTr("Celsius (°C)")},
        {value: "fahrenheit", text: qsTr("Fahrenheit (°F)")}
    ]

    readonly property var profileColorOptions: [
        {value: "normal", text: qsTr("Normal")},
        {value: "blue", text: qsTr("Blue")},
        {value: "red", text: qsTr("Red")},
        {value: "amber", text: qsTr("Amber")},
        {value: "green", text: qsTr("Green")}
    ]

    readonly property var mediaArtworkOptions: [
        {value: "rounded", text: qsTr("Default (rounded)")},
        {value: "cassette", text: qsTr("90s Cassette")},
        {value: "cd", text: qsTr("2000s CD")}
    ]

    function optionIndex(options, value): int {
        for (let index = 0; index < options.length; ++index)
            if (options[index].value === value) return index
        return 0
    }

    function focusFirst(): void {
        weatherPillSwitch.forceActiveFocus(Qt.TabFocusReason)
    }

    Label {
        text: qsTr("Weather")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show weather pill in clock")
        Switch {
            id: weatherPillSwitch
            objectName: "topBarClockShowWeatherPill"
            Accessible.name: qsTr("Show weather pill in clock")
            checked: root.settings.topBarClockShowWeatherPill
            onCheckedChanged: root.settings.topBarClockShowWeatherPill = checked
        }
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Weather temperature unit")
        showSeparator: true
        ComboBox {
            objectName: "topBarWeatherUnit"
            Accessible.name: qsTr("Weather temperature unit")
            model: root.weatherUnitOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.weatherUnitOptions,
                root.settings.topBarWeatherUnit)
            onActivated: function(index) {
                root.settings.topBarWeatherUnit = root.weatherUnitOptions[index].value
            }
        }
    }

    Label {
        text: qsTr("Power profile")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Color tile and badge by active profile")
        Switch {
            objectName: "dashboardPowerProfileColorEnabled"
            Accessible.name: qsTr("Color tile and badge by active profile")
            checked: root.settings.topBarPowerProfileColorEnabled
            onCheckedChanged: root.settings.topBarPowerProfileColorEnabled = checked
        }
    }

    Repeater {
        model: [
            { key: "powerSaver", obj: "dashboardPowerSaverColor", label: qsTr("Power Save color"), prop: "topBarPowerSaverColor" },
            { key: "balanced", obj: "dashboardBalancedColor", label: qsTr("Balanced color"), prop: "topBarBalancedColor" },
            { key: "performance", obj: "dashboardPerformanceColor", label: qsTr("Performance color"), prop: "topBarPerformanceColor" }
        ]
        delegate: PunchiSettingsRow {
            id: colorRow
            required property var modelData
            required property int index
            readonly property string currentColorId: String(root.settings[modelData.prop] || "normal")
            readonly property bool colorTinted: PowerProfileColors.hasTint(currentColorId)
            Layout.fillWidth: true
            text: modelData.label
            showSeparator: index < 2
            enabled: root.settings.topBarPowerProfileColorEnabled

            RowLayout {
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    implicitWidth: Math.round(Kirigami.Units.gridUnit * 0.85)
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: colorRow.colorTinted
                        ? PowerProfileColors.resolveThemeColor(colorRow.currentColorId, Kirigami.Theme)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.16)
                    border.width: 1
                    border.color: colorRow.colorTinted
                        ? PowerProfileColors.resolveThemeColor(colorRow.currentColorId, Kirigami.Theme)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.35)
                    opacity: colorRow.enabled ? 1.0 : 0.45
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }

                ComboBox {
                    objectName: colorRow.modelData.obj
                    Accessible.name: colorRow.modelData.label
                    enabled: colorRow.enabled
                    model: root.profileColorOptions.map(option => option.text)
                    currentIndex: root.optionIndex(root.profileColorOptions,
                        colorRow.currentColorId)
                    onActivated: function(selectedIndex) {
                        root.settings[colorRow.modelData.prop] = root.profileColorOptions[selectedIndex].value
                    }
                }
            }
        }
    }

    Label {
        text: qsTr("Media")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Media artwork style")
        ComboBox {
            objectName: "dashboardMediaArtworkStyle"
            Accessible.name: qsTr("Media artwork style")
            model: root.mediaArtworkOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.mediaArtworkOptions,
                root.settings.topBarClockMediaArtworkStyle)
            onActivated: function(index) {
                root.settings.topBarClockMediaArtworkStyle = root.mediaArtworkOptions[index].value
            }
        }
    }
}
