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
    title: qsTr("Top panel")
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
        text: qsTr("Panel height")
        SpinBox {
            objectName: "topBarHeight"
            Accessible.name: qsTr("Panel height")
            from: 36
            to: 96
            stepSize: 4
            value: root.settings.topBarHeight
            onValueModified: root.settings.topBarHeight = value
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Icon size")
        SpinBox {
            objectName: "topBarIconSize"
            Accessible.name: qsTr("Panel icon size")
            from: 16
            to: 40
            stepSize: 2
            value: root.settings.topBarIconSize
            onValueModified: root.settings.topBarIconSize = value
        }
    }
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
    Label {
        text: qsTr("Control centre")
        font.weight: Font.DemiBold
        color: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Size")
        ComboBox {
            id: modeSelector
            objectName: "controlCenterMode"
            Accessible.name: qsTr("Control centre size mode")
            enabled: !root.settings.controlCenterCustom
            model: root.controlCenterOptions.map(option => option.text)
            currentIndex: root.optionIndex(root.controlCenterOptions, root.settings.controlCenterMode)
            onActivated: function(index) {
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
            checked: root.settings.controlCenterCustom
            onCheckedChanged: root.settings.controlCenterCustom = checked
        }
    }
    PunchiSettingsScaleControl {
        id: customScale
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.settings.controlCenterCustom
        title: qsTr("Custom width")
        showValue: true
        minimumText: qsTr("%1 %").arg(root.controlCenterScaleRange.minimum)
        maximumText: qsTr("%1 %").arg(root.controlCenterScaleRange.maximum)
        controlName: "controlCenterScale"
        from: root.controlCenterScaleRange.minimum
        to: root.controlCenterScaleRange.maximum
        stepSize: 5
        value: root.settings.controlCenterScale
        onMoved: function(value) { root.settings.controlCenterScale = Math.round(value) }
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
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Floating")
        showSeparator: false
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
