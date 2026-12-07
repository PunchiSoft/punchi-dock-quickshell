// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile

// Optional top panel switch. The card edits the settings draft, so Apply,
// Accept, Close and Escape keep the behaviour of every other General row.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "topBarCard"
    Layout.fillWidth: true
    title: qsTr("General")
    readonly property var visibilityOptions: [
        {value: "reserve", text: qsTr("Always visible")},
        {value: "autohide", text: qsTr("Auto hide")},
        {value: "dodge-windows", text: qsTr("Dodge windows")},
        {value: "overlay", text: qsTr("Windows go below")}
    ]
    readonly property var opacityOptions: [
        {value: "adaptive", text: qsTr("Adaptive")},
        {value: "opaque", text: qsTr("Opaque")},
        {value: "translucent", text: qsTr("Translucent")}
    ]
    readonly property var floatingOptions: [
        {value: "none", text: qsTr("Disabled")},
        {value: "applets", text: qsTr("Applets only")},
        {value: "panel", text: qsTr("Panel and applets")}
    ]
    readonly property PunchiClockFormat clockFormat: PunchiClockFormat {}
    readonly property var clockTimeOptions: [
        {value: "system", text: qsTr("System format")},
        {value: "24h", text: qsTr("24-hour")},
        {value: "24h-seconds", text: qsTr("24-hour with seconds")}
    ]
    readonly property var clockDateOptions: [
        {value: "system", text: qsTr("System short format")},
        {value: "numeric-short", text: qsTr("Numeric, two-digit year")},
        {value: "numeric-long", text: qsTr("Numeric, four-digit year")},
        {value: "named-abbreviated", text: qsTr("Abbreviated day and month")},
        {value: "named-short", text: qsTr("Day and month names, two-digit year")},
        {value: "named-long", text: qsTr("Day and month names, four-digit year")},
        {value: "hidden", text: qsTr("Hidden")}
    ]
    readonly property var clockAlignmentOptions: [
        {value: "center", text: qsTr("Centered")},
        {value: "right", text: qsTr("Right edge")}
    ]
    readonly property var clockPopupModeOptions: [
        {value: "balloon", text: qsTr("Dashboard balloon")},
        {value: "calendar", text: qsTr("Compact calendar")}
    ]
    readonly property var weatherUnitOptions: [
        {value: "system", text: qsTr("System locale")},
        {value: "celsius", text: qsTr("Celsius (°C)")},
        {value: "fahrenheit", text: qsTr("Fahrenheit (°F)")}
    ]
    // A fixed sample makes the preview independent from the wall clock; the
    // settings page can be opened at any time.
    readonly property date clockPreviewDate: new Date(2026, 11, 3, 9, 8, 7)
    readonly property string clockPreviewText: root.clockFormat.clockText(root.clockPreviewDate,
        Qt.locale(), root.settings.topBarClockTimeFormat, root.settings.topBarClockDateFormat)
    function optionIndex(options, value): int {
        for (let index = 0; index < options.length; ++index)
            if (options[index].value === value) return index
        return 0
    }
    function focusFirst(): void {
        toggle.forceActiveFocus(Qt.TabFocusReason)
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show top panel")
        showSeparator: true
        Switch {
            id: toggle
            objectName: "topBarEnabled"
            Accessible.name: qsTr("Show top panel")
            checked: root.settings.topBarEnabled
            onCheckedChanged: root.settings.topBarEnabled = checked
        }
    }
    PunchiSettingsScaleControl {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        title: qsTr("Panel height")
        showValue: true
        valueUnit: "px"
        minimumText: qsTr("Minimum")
        nearMinimumText: qsTr("Recommended")
        nearMinimumPosition: (PunchiDefaultProfile.profile.topBarHeight - 36) / (96 - 36)
        maximumText: qsTr("Maximum")
        controlName: "topBarHeight"
        from: 36
        to: 96
        stepSize: 4
        value: root.settings.topBarHeight
        onMoved: function(value) { root.settings.topBarHeight = Math.round(value) }
    }
    PunchiSettingsSeparator { Layout.fillWidth: true }
    PunchiSettingsScaleControl {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        title: qsTr("Icon size")
        showValue: true
        valueUnit: "px"
        minimumText: qsTr("Minimum")
        nearMinimumText: qsTr("Recommended")
        nearMinimumPosition: (PunchiDefaultProfile.profile.topBarIconSize - 16) / (40 - 16)
        maximumText: qsTr("Maximum")
        controlName: "topBarIconSize"
        from: 16
        to: 40
        stepSize: 2
        value: root.settings.topBarIconSize
        onMoved: function(value) { root.settings.topBarIconSize = Math.round(value) }
    }
    PunchiSettingsSeparator { Layout.fillWidth: true }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Visibility")
        ComboBox {
            objectName: "topBarVisibility"
            Accessible.name: qsTr("Panel visibility")
            model: root.visibilityOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.visibilityOptions, root.settings.topBarVisibility)
            onActivated: function(index) {
                root.settings.topBarVisibility = root.visibilityOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Top bar over Punchi Menu")
        Switch {
            objectName: "topBarOverMenu"
            Accessible.name: qsTr("Show the top bar over Punchi Menu")
            checked: root.settings.topBarOverMenu
            onCheckedChanged: root.settings.topBarOverMenu = checked
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Opacity")
        ComboBox {
            objectName: "topBarOpacity"
            Accessible.name: qsTr("Panel opacity")
            model: root.opacityOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.opacityOptions, root.settings.topBarOpacity)
            onActivated: function(index) {
                root.settings.topBarOpacity = root.opacityOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Floating")
        ComboBox {
            objectName: "topBarFloating"
            Accessible.name: qsTr("Panel floating")
            model: root.floatingOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.floatingOptions, root.settings.topBarFloating)
            onActivated: function(index) {
                root.settings.topBarFloating = root.floatingOptions[index].value
            }
        }
    }
    Label {
        text: qsTr("Clock")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Time")
        ComboBox {
            objectName: "topBarClockTimeFormat"
            Accessible.name: qsTr("Clock time format")
            model: root.clockTimeOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.clockTimeOptions,
                root.settings.topBarClockTimeFormat)
            onActivated: function(index) {
                root.settings.topBarClockTimeFormat = root.clockTimeOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Date")
        ComboBox {
            objectName: "topBarClockDateFormat"
            Accessible.name: qsTr("Clock date format")
            model: root.clockDateOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.clockDateOptions,
                root.settings.topBarClockDateFormat)
            onActivated: function(index) {
                root.settings.topBarClockDateFormat = root.clockDateOptions[index].value
            }
        }
    }
    Label {
        objectName: "topBarClockPreview"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: qsTr("Preview: %1").arg(root.clockPreviewText)
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Kirigami.Theme.disabledTextColor
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Clock position")
        ComboBox {
            objectName: "topBarClockAlignment"
            Accessible.name: qsTr("Clock position")
            model: root.clockAlignmentOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.clockAlignmentOptions,
                root.settings.topBarClockAlignment)
            onActivated: function(index) {
                root.settings.topBarClockAlignment = root.clockAlignmentOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Clock popup")
        ComboBox {
            objectName: "topBarClockPopupMode"
            Accessible.name: qsTr("Clock popup style")
            model: root.clockPopupModeOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.clockPopupModeOptions,
                root.settings.topBarClockPopupMode)
            onActivated: function(index) {
                root.settings.topBarClockPopupMode = root.clockPopupModeOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show CPU pill in clock")
        Switch {
            objectName: "topBarClockShowCpuPill"
            Accessible.name: qsTr("Show CPU pill in clock")
            checked: root.settings.topBarClockShowCpuPill
            onCheckedChanged: root.settings.topBarClockShowCpuPill = checked
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show weather pill in clock")
        Switch {
            objectName: "topBarClockShowWeatherPill"
            Accessible.name: qsTr("Show weather pill in clock")
            checked: root.settings.topBarClockShowWeatherPill
            onCheckedChanged: root.settings.topBarClockShowWeatherPill = checked
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Weather temperature unit")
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
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show media equalizer in clock")
        Switch {
            objectName: "topBarClockShowMediaPill"
            Accessible.name: qsTr("Show media equalizer in clock")
            checked: root.settings.topBarClockShowMediaPill
            onCheckedChanged: root.settings.topBarClockShowMediaPill = checked
        }
    }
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
        text: qsTr("The Media spectrum monitors system playback output only while the Media tab is open and playing; it never activates or records your microphone, though Plasma's tray indicator may label the process as using audio input.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show third-party system tray apps")
        Switch {
            objectName: "topBarThirdPartyTrayEnabled"
            Accessible.name: qsTr("Show third-party system tray apps")
            checked: root.settings.topBarThirdPartyTrayEnabled
            onCheckedChanged: root.settings.topBarThirdPartyTrayEnabled = checked
        }
    }
    Label {
        text: qsTr("Menu button")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Icon")
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                objectName: "topBarMenuButtonIconPreview"
                source: root.settings.topBarMenuButtonIcon.length > 0
                    ? root.settings.topBarMenuButtonIcon : "start-here-kde"
                fallback: "start-here-kde"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                Accessible.ignored: true
            }
            Button {
                id: iconChooseButton
                objectName: "topBarMenuButtonIconChoose"
                text: qsTr("Choose…")
                Accessible.name: qsTr("Choose menu button icon")
                onClicked: iconChooser.open(root.settings.topBarMenuButtonIcon.length > 0
                    ? root.settings.topBarMenuButtonIcon : "start-here-kde")
            }
            Button {
                objectName: "topBarMenuButtonIconReset"
                text: qsTr("Default")
                Accessible.name: qsTr("Restore default menu button icon")
                onClicked: root.settings.topBarMenuButtonIcon = "start-here-kde"
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show text")
        showSeparator: root.settings.topBarMenuButtonShowText
        Switch {
            id: showTextSwitch
            objectName: "topBarMenuButtonShowText"
            Accessible.name: qsTr("Show menu button text")
            checked: root.settings.topBarMenuButtonShowText
            onCheckedChanged: root.settings.topBarMenuButtonShowText = checked
        }
    }
    PunchiSettingsRow {
        objectName: "topBarMenuButtonTextRow"
        Layout.fillWidth: true
        text: qsTr("Text")
        showSeparator: false
        visible: root.settings.topBarMenuButtonShowText
        TextField {
            id: menuButtonTextField
            objectName: "topBarMenuButtonText"
            Accessible.name: qsTr("Menu button text")
            placeholderText: qsTr("Punchi")
            text: root.settings.topBarMenuButtonText
            maximumLength: PunchiDefaultProfile.limits.menuButtonText.maximum
            onTextEdited: root.settings.topBarMenuButtonText = text
        }
    }
    Connections {
        target: root.settings
        function onTopBarMenuButtonShowTextChanged() {
            if (showTextSwitch.checked !== root.settings.topBarMenuButtonShowText)
                showTextSwitch.checked = root.settings.topBarMenuButtonShowText
            if (!root.settings.topBarMenuButtonShowText && menuButtonTextField.activeFocus)
                showTextSwitch.forceActiveFocus(Qt.TabFocusReason)
        }
        function onTopBarMenuButtonTextChanged() {
            if (!menuButtonTextField.activeFocus
                    && menuButtonTextField.text !== root.settings.topBarMenuButtonText)
                menuButtonTextField.text = root.settings.topBarMenuButtonText
        }
    }
    PunchiIconChooser {
        id: iconChooser
        objectName: "topBarMenuButtonIconChooser"
        onAccepted: function(iconName) {
            root.settings.topBarMenuButtonIcon = iconName
            Qt.callLater(function() { iconChooseButton.forceActiveFocus(Qt.TabFocusReason) })
        }
        onCancelled: {
            Qt.callLater(function() { iconChooseButton.forceActiveFocus(Qt.TabFocusReason) })
        }
    }
}
