// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// Clock format, placement, popup style and standby pills in
// Settings -> Panel -> Clock & Dashboard.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "clockSettingsCard"
    Layout.fillWidth: true
    title: qsTr("Clock")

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
        timeFormatCombo.forceActiveFocus(Qt.TabFocusReason)
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Time")
        ComboBox {
            id: timeFormatCombo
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

    Label {
        text: qsTr("Clock pills")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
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
        text: qsTr("Show media equalizer in clock")
        showSeparator: false
        Switch {
            objectName: "topBarClockShowMediaPill"
            Accessible.name: qsTr("Show media equalizer in clock")
            checked: root.settings.topBarClockShowMediaPill
            onCheckedChanged: root.settings.topBarClockShowMediaPill = checked
        }
    }
}
