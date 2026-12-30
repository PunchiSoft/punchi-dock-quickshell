// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile

// Optional top panel chrome and menu button settings in Settings -> Panel -> Top panel.
// The card edits the settings draft, so Apply, Accept, Close and Escape keep
// the behaviour of every other settings row.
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
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Fallback notification server")
        showSeparator: true
        visible: root.settings.topBarEnabled
        Switch {
            id: fallbackNotificationsToggle
            objectName: "notificationFallbackEnabled"
            Accessible.name: qsTr("Fallback notification server")
            checked: root.settings.notificationFallbackEnabled
            onToggled: {
                const requested = checked
                checked = Qt.binding(() => root.settings.notificationFallbackEnabled)
                root.settings.notificationFallbackEnabled = requested
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("In-memory notification history")
        showSeparator: true
        visible: root.settings.topBarEnabled && root.settings.notificationFallbackEnabled
        Switch {
            id: fallbackHistoryToggle
            objectName: "notificationFallbackHistoryEnabled"
            Accessible.name: qsTr("In-memory notification history")
            checked: root.settings.notificationFallbackHistoryEnabled
            onToggled: {
                const requested = checked
                checked = Qt.binding(() => root.settings.notificationFallbackHistoryEnabled)
                root.settings.notificationFallbackHistoryEnabled = requested
            }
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
        showNearMinimumMarker: true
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
        showNearMinimumMarker: true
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
            id: visibilityCombo
            objectName: "topBarVisibility"
            Accessible.name: qsTr("Panel visibility")
            model: root.visibilityOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.visibilityOptions, root.settings.topBarVisibility)
            ToolTip.text: qsTr("The panel stays visible while an important control is active, even if it is normally hidden.")
            ToolTip.visible: (root.settings.topBarVisibility === "autohide"
                    || root.settings.topBarVisibility === "dodge-windows")
                && (visibilityCombo.hovered || visibilityCombo.activeFocus)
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
    PunchiSettingsRow {
        Layout.fillWidth: true
        visible: root.settings.topBarFloating === "panel"
        text: qsTr("Attach on window contact")
        Switch {
            objectName: "topBarFloatingAttachOnContact"
            Accessible.name: qsTr("Attach top bar to screen edge when a window touches it")
            checked: root.settings.topBarFloatingAttachOnContact
            onToggled: root.settings.topBarFloatingAttachOnContact = checked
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
