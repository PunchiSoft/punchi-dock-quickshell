// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile
import "../../config/PunchiPanelItems.js" as PunchiPanelItems

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "controlCenterCard"
    title: qsTr("Layout")
    Layout.fillWidth: true

    readonly property var controlCenterOptions: [
        {value: "auto", text: qsTr("Auto")},
        {value: "small", text: qsTr("Small")},
        {value: "medium", text: qsTr("Medium")},
        {value: "large", text: qsTr("Large")},
        {value: "full", text: qsTr("Full height")}
    ]
    readonly property var controlCenterScaleRange: PunchiDefaultProfile.limits.controlCenterScale
    readonly property var entries: [
        {id: "wifi", text: qsTr("Wi-Fi")},
        {id: "bluetooth", text: qsTr("Bluetooth")},
        {id: "dnd", text: qsTr("Do Not Disturb")},
        {id: "brightness", text: qsTr("Brightness")},
        {id: "volume", text: qsTr("Volume")},
        {id: "media", text: qsTr("Media")},
        {id: "storage", text: qsTr("Removable storage")},
        {id: "clipboard", text: qsTr("Clipboard")},
        {id: "energy", text: qsTr("Power and battery")},
        {id: "desktopPeek", text: qsTr("Peek at Desktop")}
    ]
    readonly property var modeLabels: [
        qsTr("Automatic"),
        qsTr("Always show"),
        qsTr("Only in control centre")
    ]

    function optionIndex(options, value): int {
        for (let index = 0; index < options.length; ++index)
            if (options[index].value === value) return index
        return 0
    }

    function focusFirst(): void {
        layoutSelector.forceActiveFocus(Qt.TabFocusReason)
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Design")
        ComboBox {
            id: layoutSelector
            objectName: "controlCenterLayout"
            Accessible.name: qsTr("Control centre design")
            model: [qsTr("A · Compact"), qsTr("B · Split")]
            currentIndex: root.settings && root.settings.controlCenterLayout === "split" ? 1 : 0
            onActivated: function(index) {
                if (root.settings)
                    root.settings.controlCenterLayout = index === 1 ? "split" : "compact"
            }
        }
    }
    PunchiControlCenterDesignPreview {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        split: !!(root.settings && root.settings.controlCenterLayout === "split")
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Size")
        ComboBox {
            id: modeSelector
            objectName: "controlCenterMode"
            Accessible.name: qsTr("Control centre size mode")
            enabled: !(root.settings && root.settings.controlCenterCustom)
            model: root.controlCenterOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.controlCenterOptions,
                root.settings ? root.settings.controlCenterMode : "auto")
            onActivated: function(index) {
                if (root.settings)
                    root.settings.controlCenterMode = root.controlCenterOptions[index].value
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Custom")
        Switch {
            id: customSwitch
            objectName: "controlCenterCustom"
            Accessible.name: qsTr("Custom control centre size")
            checked: !!(root.settings && root.settings.controlCenterCustom)
            onCheckedChanged: if (root.settings) root.settings.controlCenterCustom = checked
        }
    }
    PunchiSettingsScaleControl {
        id: customScale
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: !!(root.settings && root.settings.controlCenterCustom)
        title: qsTr("Custom width")
        showValue: true
        minimumText: qsTr("%1 %").arg(root.controlCenterScaleRange.minimum)
        maximumText: qsTr("%1 %").arg(root.controlCenterScaleRange.maximum)
        controlName: "controlCenterScale"
        from: root.controlCenterScaleRange.minimum
        to: root.controlCenterScaleRange.maximum
        stepSize: 5
        value: root.settings ? root.settings.controlCenterScale : 100
        onMoved: function(value) {
            if (root.settings) root.settings.controlCenterScale = Math.round(value)
        }
    }
    Connections {
        target: root.settings
        function onControlCenterCustomChanged() {
            // A disabled selector or a hidden slider must not keep focus.
            if (root.settings.controlCenterCustom && modeSelector.activeFocus)
                customSwitch.forceActiveFocus(Qt.TabFocusReason)
            else if (!root.settings.controlCenterCustom && customScale.controlHasFocus)
                customSwitch.forceActiveFocus(Qt.TabFocusReason)
        }
    }
    Label {
        text: qsTr("Panel entries")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show all")
        Switch {
            objectName: "controlCenterShowAll"
            Accessible.name: qsTr("Show all panel entries")
            checked: !!(root.settings && root.settings.panelShowAll)
            onToggled: if (root.settings) root.settings.panelShowAll = checked
        }
    }
    Rectangle {
        objectName: "controlCenterShowAllNotice"
        visible: !!(root.settings && root.settings.panelShowAll)
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        implicitHeight: showAllNoticeLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.12)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.35)
        Label {
            id: showAllNoticeLabel
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            text: qsTr("Show all is overriding individual placement in the panel. Saved options below are preserved.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
    }
    Repeater {
        model: root.entries
        delegate: PunchiSettingsSegmentedSelector {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            text: row.modelData.text
            controlObjectName: "controlCenterMode-" + row.modelData.id
            options: row.modelData.id === "clipboard"
                ? [root.modeLabels[0], root.modeLabels[1], qsTr("Hidden")]
                : row.modelData.id === "energy"
                    ? [root.modeLabels[0], root.modeLabels[1], qsTr("Only in system tray")] : root.modeLabels
            mutedOverride: !!(root.settings && root.settings.panelShowAll)
            showSeparator: row.index + 1 < root.entries.length
            currentIndex: PunchiPanelItems.modes.indexOf(
                PunchiPanelItems.mode(root.settings ? root.settings.panelItemModes : ({}), row.modelData.id))
            onActivated: function(index) {
                if (!root.settings) return
                const modes = Object.assign({}, root.settings.panelItemModes)
                modes[row.modelData.id] = PunchiPanelItems.modes[index]
                root.settings.panelItemModes = modes
            }
        }
    }
}
