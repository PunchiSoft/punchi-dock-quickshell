// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"
import "../../config/PunchiPowerProfileColors.js" as PowerProfileColors
import "../../services"

// Dashboard and Media tab preferences inside Settings -> Panel -> Clock & Dashboard:
// temperature unit, active power-profile colors, artwork style, and audio spectrum.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "dashboardSettingsCard"
    Layout.fillWidth: true
    title: qsTr("Dashboard & Media")

    readonly property var weatherUnitOptions: [
        {value: "system", text: qsTr("System locale")},
        {value: "celsius", text: qsTr("Celsius (°C)")},
        {value: "fahrenheit", text: qsTr("Fahrenheit (°F)")}
    ]

    readonly property var mediaLayoutOptions: [
        {value: "classic", text: qsTr("Classic")},
        {value: "sideArtwork", text: qsTr("Side artwork")}
    ]

    readonly property var mediaArtworkOptions: [
        {value: "rounded", text: qsTr("Default (rounded)")},
        {value: "cassette", text: qsTr("90s Cassette")},
        {value: "cd", text: qsTr("2000s CD")}
    ]

    readonly property var eqColorModeOptions: [
        {value: "gradient", text: qsTr("Continuous gradient")},
        {value: "plasma", text: qsTr("Plasma theme")},
        {value: "level", text: qsTr("Solid by level")},
        {value: "custom", text: qsTr("Custom color")}
    ]

    property var equalizerProbe: null
    readonly property PunchiAudioEqualizerProbeService defaultEqualizerProbe: PunchiAudioEqualizerProbeService {}
    readonly property var effectiveEqualizerProbe: root.equalizerProbe !== null
        ? root.equalizerProbe : root.defaultEqualizerProbe
    readonly property bool equalizerVmBlocked: !!(root.effectiveEqualizerProbe && root.effectiveEqualizerProbe.virtualMachine)
    readonly property bool equalizerUnavailable: !!(root.effectiveEqualizerProbe
        && (root.effectiveEqualizerProbe.unavailableReason === "virtual-machine"
            || root.effectiveEqualizerProbe.unavailableReason === "no-pipewire"
            || root.effectiveEqualizerProbe.unavailableReason === "no-filter-chain"))

    readonly property PunchiHolidayService holidayService: PunchiHolidayService {
        enabled: root.settings.topBarCalendarHolidaysEnabled
        regionSetting: root.settings.topBarCalendarHolidayRegion
        weatherCountry: root.settings.topBarWeatherLocation
            ? String(root.settings.topBarWeatherLocation.country || "") : ""
    }

    readonly property var holidayRegionOptions: {
        const detected = root.holidayService.effectiveRegionName
        const autoLabel = detected && detected.length > 0
            ? qsTr("Automatic (%1)").arg(detected) : qsTr("Automatic")
        const options = [{value: "auto", text: autoLabel}]
        const list = root.holidayService.availableRegions || []
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i]
            if (!entry || typeof entry.code !== "string" || entry.code.length === 0) continue
            options.push({value: entry.code, text: String(entry.name || entry.code)})
        }
        return options
    }

    function optionIndex(options, value): int {
        for (let index = 0; index < options.length; ++index)
            if (options[index].value === value) return index
        return 0
    }

    readonly property Item weatherControl: weatherUnitCombo
    readonly property Item mediaArtworkControl: mediaArtworkCombo
    readonly property Item mediaHeading: mediaSectionHeading

    function focusFirst(): void {
        focusWeatherUnit()
    }
    function focusWeatherUnit(): Item {
        weatherUnitCombo.forceActiveFocus(Qt.TabFocusReason)
        return weatherUnitCombo
    }
    function focusMediaArtwork(): Item {
        mediaArtworkCombo.forceActiveFocus(Qt.TabFocusReason)
        return mediaArtworkCombo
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
        text: qsTr("Weather temperature unit")
        showSeparator: true
        ComboBox {
            id: weatherUnitCombo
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
        text: qsTr("Calendar")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show holidays in calendar")
        Switch {
            objectName: "dashboardCalendarHolidaysEnabled"
            Accessible.name: qsTr("Show holidays in calendar")
            checked: root.settings.topBarCalendarHolidaysEnabled
            onCheckedChanged: root.settings.topBarCalendarHolidaysEnabled = checked
        }
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Holiday region")
        showSeparator: true
        enabled: root.settings.topBarCalendarHolidaysEnabled
        ComboBox {
            id: holidayRegionCombo
            objectName: "dashboardCalendarHolidayRegion"
            Accessible.name: qsTr("Holiday region")
            enabled: root.settings.topBarCalendarHolidaysEnabled
            model: root.holidayRegionOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.holidayRegionOptions,
                root.settings.topBarCalendarHolidayRegion)
            onActivated: function(index) {
                const chosen = root.holidayRegionOptions[index]
                if (chosen) root.settings.topBarCalendarHolidayRegion = chosen.value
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

            PunchiColorModeControl {
                colorValue: colorRow.currentColorId
                label: colorRow.modelData.label
                buttonObjectName: colorRow.modelData.obj + "Swatch"
                clearObjectName: colorRow.modelData.obj + "Clear"
                dialogObjectName: colorRow.modelData.obj + "Dialog"
                tinted: colorRow.colorTinted
                allowClear: true
                swatchColor: PowerProfileColors.resolveThemeColor(colorRow.currentColorId, Kirigami.Theme)
                enabled: colorRow.enabled
                onColorSelected: function(value) {
                    root.settings[colorRow.modelData.prop] = value
                }
            }
        }
    }

    PunchiPerformanceAlertSettings {
        Layout.fillWidth: true
        settings: root.settings
    }

    Label {
        id: mediaSectionHeading
        text: qsTr("Media")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Media player layout")
        ComboBox {
            id: mediaLayoutCombo
            objectName: "dashboardMediaLayout"
            Accessible.name: qsTr("Media player layout")
            model: root.mediaLayoutOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.mediaLayoutOptions,
                root.settings.topBarClockMediaLayout)
            onActivated: function(index) {
                if (index >= 0 && index < root.mediaLayoutOptions.length)
                    root.settings.topBarClockMediaLayout = root.mediaLayoutOptions[index].value
            }
        }
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Media artwork style")
        showSeparator: false
        ComboBox {
            id: mediaArtworkCombo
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

    PunchiTopBarMediaLayoutPreview {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        mediaLayout: root.settings.topBarClockMediaLayout
        artworkStyle: root.settings.topBarClockMediaArtworkStyle
        layoutLabel: root.mediaLayoutOptions[root.optionIndex(root.mediaLayoutOptions,
            root.settings.topBarClockMediaLayout)].text
        artworkLabel: root.mediaArtworkOptions[root.optionIndex(root.mediaArtworkOptions,
            root.settings.topBarClockMediaArtworkStyle)].text
        spectrumEnabled: root.settings.topBarClockMediaSpectrumEnabled
        spectrumMulticolor: root.settings.topBarClockMediaSpectrumMulticolor
    }

    PunchiSettingsSeparator { Layout.fillWidth: true }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show audio spectrum in Media tab")
        Switch {
            objectName: "topBarClockMediaSpectrumEnabled"
            Accessible.name: qsTr("Show audio spectrum in Media tab")
            checked: root.settings.topBarClockMediaSpectrumEnabled
            onCheckedChanged: root.settings.topBarClockMediaSpectrumEnabled = checked
        }
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Multicolor audio spectrum")
        showSeparator: false
        Switch {
            objectName: "topBarClockMediaSpectrumMulticolor"
            Accessible.name: qsTr("Multicolor audio spectrum")
            enabled: root.settings.topBarClockMediaSpectrumEnabled
            checked: root.settings.topBarClockMediaSpectrumMulticolor
            onCheckedChanged: root.settings.topBarClockMediaSpectrumMulticolor = checked
        }
    }

    Label {
        objectName: "topBarClockMediaSpectrumNotice"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: qsTr("The Media spectrum monitors system playback output only while the Media tab is open and playing; it never activates or records your microphone, though Plasma's tray indicator may label the process as using audio input.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    PunchiSettingsSeparator { Layout.fillWidth: true }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show equalizer in Media tab")
        showSeparator: root.settings.topBarClockMediaEqualizerEnabled && !root.equalizerUnavailable
        enabled: !root.equalizerUnavailable
        Switch {
            id: mediaEqSwitch
            objectName: "topBarClockMediaEqualizerEnabled"
            Accessible.name: qsTr("Show equalizer in Media tab")
            enabled: !root.equalizerUnavailable
            checked: !root.equalizerUnavailable && root.settings.topBarClockMediaEqualizerEnabled
            onToggled: root.settings.topBarClockMediaEqualizerEnabled = checked
        }
    }

    Label {
        id: mediaEqUnavailableNotice
        objectName: "topBarClockMediaEqualizerNotice"
        visible: root.equalizerUnavailable
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: root.equalizerVmBlocked
            ? qsTr("The equalizer is not available in virtual machines.")
            : qsTr("Your system's audio setup does not support the equalizer.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        visible: !root.equalizerUnavailable && root.settings.topBarClockMediaEqualizerEnabled
        text: qsTr("Equalizer color style")
        showSeparator: root.settings.topBarMediaEqColorMode === "custom"
        ComboBox {
            id: eqColorModeCombo
            objectName: "topBarMediaEqColorMode"
            Accessible.name: qsTr("Equalizer color style")
            model: root.eqColorModeOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.eqColorModeOptions, root.settings.topBarMediaEqColorMode)
            onActivated: function(index) {
                if (index >= 0 && index < root.eqColorModeOptions.length)
                    root.settings.topBarMediaEqColorMode = root.eqColorModeOptions[index].value
            }
        }
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        visible: !root.equalizerUnavailable
            && root.settings.topBarClockMediaEqualizerEnabled
            && root.settings.topBarMediaEqColorMode === "custom"
        text: qsTr("Custom equalizer color")
        showSeparator: false
        PunchiColorModeControl {
            colorValue: root.settings.topBarMediaEqCustomColor
            label: qsTr("Custom equalizer color")
            buttonObjectName: "topBarMediaEqCustomColorSwatch"
            dialogObjectName: "topBarMediaEqCustomColorDialog"
            tinted: true
            showHexCode: true
            swatchColor: root.settings.topBarMediaEqCustomColor
            onColorSelected: function(value) {
                if (/^#[0-9a-fA-F]{6}$/.test(value))
                    root.settings.topBarMediaEqCustomColor = value.toLowerCase()
            }
        }
    }

    PunchiSettingsSeparator { Layout.fillWidth: true }

    // Collapsible Advanced audio disclosure (precautions, DSP limits, research & credits).
    ColumnLayout {
        id: advancedAudioSection
        objectName: "dashboardAdvancedAudioSection"
        property bool expanded: false
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        AbstractButton {
            id: advancedAudioToggle
            objectName: "dashboardAdvancedAudioToggle"
            Layout.fillWidth: true
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Advanced audio")
            Accessible.role: Accessible.Button
            Accessible.checked: advancedAudioSection.expanded
            PunchiPointerCursor {}
            onClicked: advancedAudioSection.expanded = !advancedAudioSection.expanded
            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: advancedAudioSection.expanded ? "go-down-symbolic" : "go-next-symbolic"
                    fallback: advancedAudioSection.expanded ? "arrow-down-symbolic" : "arrow-right-symbolic"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    isMask: true
                    color: Kirigami.Theme.textColor
                    Accessible.ignored: true
                }
                Label {
                    text: qsTr("Advanced audio")
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    textFormat: Text.PlainText
                }
                Item { Layout.fillWidth: true }
            }
        }

        ColumnLayout {
            id: advancedAudioBody
            objectName: "dashboardAdvancedAudioBody"
            visible: advancedAudioSection.expanded
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: "dialog-warning-symbolic"
                    fallback: "emblem-warning"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    Layout.alignment: Qt.AlignTop
                    isMask: true
                    color: Kirigami.Theme.neutralTextColor
                    Accessible.ignored: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Label {
                        text: qsTr("Listening precautions")
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Lower the volume before switching outputs. Excessive volume can damage your hearing or speakers. Digital peak control cannot guarantee safe listening levels.")
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }
                }
            }

            Label {
                text: qsTr("Research and credits")
                font.weight: Font.DemiBold
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
            }

            Label {
                Layout.fillWidth: true
                text: qsTr("PunchiSound uses an in-process PipeWire 6-band equalizer and a 4x oversampled stereo-linked true-peak limiter without writing persistent PipeWire configuration or distributing proprietary OEM coefficients. Research and engineering by PunchiSoft / Cristian Munoz with technical assistance from OpenAI Codex.")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }
    }
}
