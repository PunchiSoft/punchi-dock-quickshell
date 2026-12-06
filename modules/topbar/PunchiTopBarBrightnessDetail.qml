// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Brightness and Color detail view: per-display brightness sliders, keyboard
// backlight slider (when present), and Night Light status/configure controls.
ColumnLayout {
    id: root
    property var brightness: null
    property var keyboardBrightness: null
    property var nightLight: null
    signal backRequested()
    signal settingsRequested()
    objectName: "topBarBrightnessDetail"
    spacing: Kirigami.Units.smallSpacing

    function focusFirst(): void {
        backButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        ToolButton {
            id: backButton
            objectName: "brightnessDetailBack"
            PunchiPointerCursor {}
            icon.name: "go-previous"
            Accessible.name: qsTr("Back")
            onClicked: root.backRequested()
        }
        Label {
            text: qsTr("Brightness and Color")
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font: Kirigami.Theme.defaultFont
            color: Kirigami.Theme.textColor
        }
        ToolButton {
            objectName: "brightnessDetailSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            visible: root.nightLight !== null
            Accessible.name: qsTr("Night Light settings")
            onClicked: root.settingsRequested()
        }
    }

    readonly property var controllableDisplays: {
        const list = root.brightness && root.brightness.displays ? root.brightness.displays : []
        const result = []
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i]
            if (entry && Number(entry.maximum) > 0) result.push(entry)
        }
        return result
    }

    Label {
        objectName: "brightnessDetailUnavailable"
        visible: root.controllableDisplays.length === 0
            && !(root.keyboardBrightness && root.keyboardBrightness.available)
            && !(root.nightLight && root.nightLight.available)
        text: qsTr("Unavailable")
        color: Kirigami.Theme.disabledTextColor
        Layout.fillWidth: true
    }

    Repeater {
        objectName: "brightnessDisplaysRepeater"
        model: root.controllableDisplays
        delegate: ColumnLayout {
            id: displayRow
            required property var modelData
            required property int index
            objectName: "brightnessDisplayRow-" + displayRow.index
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            RowLayout {
                Layout.fillWidth: true
                Kirigami.Icon {
                    source: Number(displayRow.modelData.percent) < 50 ? "brightness-low-symbolic" : "brightness-high-symbolic"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    Accessible.ignored: true
                }
                Label {
                    text: String(displayRow.modelData.label || qsTr("Display"))
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Label {
                    text: qsTr("%1%").arg(Number(displayRow.modelData.percent))
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
            }

            Slider {
                id: displaySlider
                objectName: "brightnessDisplaySlider-" + displayRow.index
                PunchiPointerCursor {}
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                Kirigami.StyleHints.tickMarkStepSize: -1
                value: Number(displayRow.modelData.percent)
                Accessible.name: String(displayRow.modelData.label || qsTr("Display brightness"))
                onMoved: {
                    if (root.brightness && root.brightness.provider)
                        root.brightness.provider.setPercent(String(displayRow.modelData.id), Math.round(value))
                }
            }
        }
    }

    ColumnLayout {
        objectName: "keyboardBrightnessSection"
        visible: !!(root.keyboardBrightness && root.keyboardBrightness.available)
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing / 2

        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon {
                source: "input-keyboard-brightness"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Keyboard Backlight")
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Label {
                objectName: "keyboardBrightnessValue"
                text: root.keyboardBrightness ? qsTr("%1%").arg(root.keyboardBrightness.percent) : ""
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }

        Slider {
            id: keyboardSlider
            objectName: "keyboardBrightnessSlider"
            PunchiPointerCursor {}
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            Kirigami.StyleHints.tickMarkStepSize: -1
            value: root.keyboardBrightness ? root.keyboardBrightness.percent : 0
            Accessible.name: qsTr("Keyboard Backlight")
            onMoved: if (root.keyboardBrightness) root.keyboardBrightness.setPercent(Math.round(value))
        }
    }

    onVisibleChanged: {
        if (!visible) {
            nightLightPreviewStopTimer.stop()
            if (root.nightLight && typeof root.nightLight.stopPreview === "function")
                root.nightLight.stopPreview()
        }
    }
    Component.onDestruction: {
        nightLightPreviewStopTimer.stop()
        if (root.nightLight && typeof root.nightLight.stopPreview === "function")
            root.nightLight.stopPreview()
    }

    Timer {
        id: nightLightPreviewStopTimer
        interval: Kirigami.Units.humanMoment
        onTriggered: {
            if (root.nightLight && typeof root.nightLight.stopPreview === "function")
                root.nightLight.stopPreview()
        }
    }

    ColumnLayout {
        id: nightLightSectionRoot
        objectName: "nightLightSection"
        visible: root.nightLight !== null
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing / 2

        readonly property bool isAvailable: !!(root.nightLight && root.nightLight.available)
        readonly property bool isEnabled: isAvailable && !!root.nightLight.enabled
        readonly property bool isInhibited: isEnabled && !!root.nightLight.inhibited
        readonly property bool isActiveSliderVisible: isEnabled && !isInhibited

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: nightLightSectionRoot.isActiveSliderVisible
                    ? "redshift-status-on-symbolic" : "redshift-status-off-symbolic"
                opacity: nightLightSectionRoot.isAvailable ? 1.0 : 0.5
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Night Light")
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Label {
                id: nightLightStatusLabel
                objectName: "nightLightStatusLabel"
                text: !nightLightSectionRoot.isAvailable
                    ? qsTr("Unavailable")
                    : (!nightLightSectionRoot.isEnabled
                        ? qsTr("Off")
                        : (nightLightSectionRoot.isInhibited ? qsTr("Paused")
                            : (root.nightLight.running ? qsTr("%1 K").arg(root.nightLight.currentTemperature) : qsTr("On"))))
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
            Switch {
                id: nightLightSwitch
                objectName: "nightLightSwitch"
                PunchiPointerCursor {}
                enabled: nightLightSectionRoot.isAvailable && !(root.nightLight && root.nightLight.busy)
                checked: nightLightSectionRoot.isActiveSliderVisible
                Accessible.name: qsTr("Night Light")
                Accessible.description: nightLightStatusLabel.text
                onToggled: {
                    if (!root.nightLight) return
                    nightLightPreviewStopTimer.stop()
                    const targetChecked = checked
                    let ok = false
                    if (targetChecked && root.nightLight.enabled && root.nightLight.inhibited
                            && typeof root.nightLight.setInhibited === "function") {
                        ok = root.nightLight.setInhibited(false) !== false
                    } else if (typeof root.nightLight.setEnabled === "function") {
                        ok = root.nightLight.setEnabled(targetChecked) !== false
                    } else if (typeof root.nightLight.setInhibited === "function") {
                        ok = root.nightLight.setInhibited(!targetChecked) !== false
                    }
                    if (!ok)
                        checked = nightLightSectionRoot.isActiveSliderVisible
                }
                Binding {
                    target: nightLightSwitch
                    property: "checked"
                    value: nightLightSectionRoot.isActiveSliderVisible
                    restoreMode: Binding.RestoreBinding
                }
            }
        }

        Rectangle {
            objectName: "nightLightControlsCard"
            Layout.fillWidth: true
            implicitHeight: nightLightControlsRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Math.min(Kirigami.Units.smallSpacing * 2, height / 2)
            color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)

            RowLayout {
                id: nightLightControlsRow
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Kirigami.Units.smallSpacing * 1.5
                    rightMargin: Kirigami.Units.smallSpacing
                }
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    id: nightLightIntensitySection
                    objectName: "nightLightIntensitySection"
                    visible: nightLightSectionRoot.isActiveSliderVisible
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Label {
                        text: qsTr("Intensity")
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Slider {
                        id: nightLightStrengthSlider
                        objectName: "nightLightStrengthSlider"
                        PunchiPointerCursor {}
                        Layout.fillWidth: true
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                        from: 0
                        to: 100
                        stepSize: 2
                        live: true
                        Kirigami.StyleHints.tickMarkStepSize: -1
                        value: root.nightLight && root.nightLight.strength !== undefined
                            ? root.nightLight.strength : 36
                        enabled: nightLightSectionRoot.isActiveSliderVisible
                            && !(root.nightLight && root.nightLight.busy)
                        Accessible.name: qsTr("Night Light intensity")
                        Accessible.description: qsTr("%1%").arg(Math.round(value))
                        onMoved: {
                            if (!root.nightLight) return
                            const nextStrength = Math.round(value)
                            if (typeof root.nightLight.previewStrength === "function")
                                root.nightLight.previewStrength(nextStrength)
                            if (!pressed) {
                                if (typeof root.nightLight.setStrength === "function")
                                    root.nightLight.setStrength(nextStrength)
                                nightLightPreviewStopTimer.restart()
                            }
                        }
                        onPressedChanged: {
                            if (!pressed && root.nightLight) {
                                nightLightPreviewStopTimer.stop()
                                if (typeof root.nightLight.setStrength === "function")
                                    root.nightLight.setStrength(Math.round(value))
                                if (typeof root.nightLight.stopPreview === "function")
                                    root.nightLight.stopPreview()
                            }
                        }
                    }

                    Label {
                        objectName: "nightLightStrengthLabel"
                        text: qsTr("%1%").arg(Math.round(nightLightStrengthSlider.value))
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        horizontalAlignment: Text.AlignRight
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 2.2
                        textFormat: Text.PlainText
                    }
                }

                ToolButton {
                    objectName: "nightLightConfigureButton"
                    PunchiPointerCursor {}
                    icon.name: "settings-configure"
                    text: qsTr("Configure Night Light…")
                    display: nightLightSectionRoot.isActiveSliderVisible
                        ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon
                    Layout.fillWidth: !nightLightSectionRoot.isActiveSliderVisible
                    Accessible.name: qsTr("Configure Night Light")
                    ToolTip.visible: hovered && nightLightSectionRoot.isActiveSliderVisible
                    ToolTip.text: text
                    ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: root.settingsRequested()
                }
            }
        }
    }
}
