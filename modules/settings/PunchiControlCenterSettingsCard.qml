// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../components"
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile
import "../../config/PunchiControlCenterItems.js" as PunchiControlCenterItems

// Control centre layout, size presets and pinned quick-launch apps in
// Settings -> Panel -> Control centre.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    property var applicationCatalog: null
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
            model: [qsTr("A · Compact"), qsTr("B · Notifications")]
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
        nearMinimumText: qsTr("Recommended")
        nearMinimumPosition: (100 - root.controlCenterScaleRange.minimum)
            / (root.controlCenterScaleRange.maximum - root.controlCenterScaleRange.minimum)
        showNearMinimumMarker: true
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
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Label {
            Layout.fillWidth: true
            text: qsTr("Quick launch apps")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
        }
        Label {
            objectName: "controlCenterQuickAppsCount"
            text: qsTr("%1 / %2")
                .arg(root.settings && root.settings.controlCenterPinnedApps
                    ? root.settings.controlCenterPinnedApps.length : 0)
                .arg(PunchiControlCenterItems.maximumQuickApps)
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }
    Label {
        objectName: "controlCenterQuickAppsEmpty"
        visible: !(root.settings && root.settings.controlCenterPinnedApps
            && root.settings.controlCenterPinnedApps.length > 0)
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        text: qsTr("Click any + slot in the Control centre to pin up to %1 apps.")
            .arg(PunchiControlCenterItems.maximumQuickApps)
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
    }
    Repeater {
        model: root.settings ? root.settings.controlCenterPinnedApps : []
        delegate: RowLayout {
            id: quickAppRow
            required property string modelData
            required property int index
            readonly property var appEntry: {
                if (!root.applicationCatalog) return null
                const revision = root.applicationCatalog.revision
                void(revision)
                if (typeof root.applicationCatalog.applicationByDesktopId !== "function")
                    return null
                const entry = root.applicationCatalog.applicationByDesktopId(quickAppRow.modelData)
                return entry && Object.keys(entry).length > 0 ? entry : null
            }
            readonly property string appTitle: quickAppRow.appEntry
                && quickAppRow.appEntry.name && quickAppRow.appEntry.name.length > 0
                ? quickAppRow.appEntry.name : quickAppRow.modelData
            readonly property string appIcon: quickAppRow.appEntry
                && quickAppRow.appEntry.appIconName && quickAppRow.appEntry.appIconName.length > 0
                ? quickAppRow.appEntry.appIconName
                : (quickAppRow.appEntry && quickAppRow.appEntry.iconName
                    && quickAppRow.appEntry.iconName.length > 0
                    ? quickAppRow.appEntry.iconName : "application-x-executable")

            objectName: "controlCenterQuickAppRow-" + quickAppRow.modelData
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                source: quickAppRow.appIcon
                isMask: false
                Accessible.ignored: true
            }
            Label {
                Layout.fillWidth: true
                text: quickAppRow.appTitle
                elide: Text.ElideRight
            }
            ToolButton {
                objectName: "controlCenterQuickAppRemove-" + quickAppRow.modelData
                PunchiPointerCursor {}
                icon.name: "list-remove"
                Accessible.name: qsTr("Remove %1").arg(quickAppRow.appTitle)
                onClicked: if (root.settings) root.settings.removeControlCenterApp(quickAppRow.modelData)
            }
        }
    }
}
