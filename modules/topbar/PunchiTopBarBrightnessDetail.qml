// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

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
            icon.name: "settings-configure"
            visible: !!(root.nightLight && root.nightLight.available)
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
        objectName: "nightLightSection"
        visible: !!(root.nightLight && root.nightLight.available)
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing / 2

        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon {
                source: root.nightLight && root.nightLight.enabled && !root.nightLight.inhibited
                    ? "redshift-status-on-symbolic" : "redshift-status-off-symbolic"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Night Light")
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Label {
                objectName: "nightLightStatusLabel"
                text: !root.nightLight || !root.nightLight.enabled
                    ? qsTr("Off")
                    : (root.nightLight.inhibited ? qsTr("Paused")
                        : (root.nightLight.running ? qsTr("%1 K").arg(root.nightLight.currentTemperature) : qsTr("On")))
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
            Switch {
                objectName: "nightLightSwitch"
                visible: !!(root.nightLight && root.nightLight.available)
                enabled: !!(root.nightLight && !root.nightLight.busy)
                checked: !!(root.nightLight && root.nightLight.enabled && !root.nightLight.inhibited)
                Accessible.name: qsTr("Night Light")
                onToggled: {
                    if (!root.nightLight) return
                    nightLightPreviewStopTimer.stop()
                    if (checked && root.nightLight.enabled && root.nightLight.inhibited
                            && typeof root.nightLight.setInhibited === "function") {
                        root.nightLight.setInhibited(false)
                    } else if (typeof root.nightLight.setEnabled === "function") {
                        root.nightLight.setEnabled(checked)
                    } else if (typeof root.nightLight.setInhibited === "function") {
                        root.nightLight.setInhibited(!checked)
                    }
                }
            }
        }

        ColumnLayout {
            objectName: "nightLightIntensitySection"
            visible: !!(root.nightLight && root.nightLight.available
                && root.nightLight.enabled && !root.nightLight.inhibited)
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: qsTr("Intensity")
                    Layout.fillWidth: true
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
                Label {
                    objectName: "nightLightStrengthLabel"
                    text: qsTr("%1%").arg(Math.round(nightLightStrengthSlider.value))
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
            }

            Slider {
                id: nightLightStrengthSlider
                objectName: "nightLightStrengthSlider"
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 2
                live: true
                Kirigami.StyleHints.tickMarkStepSize: -1
                value: root.nightLight && root.nightLight.strength !== undefined
                    ? root.nightLight.strength : 36
                enabled: !!(root.nightLight && root.nightLight.enabled
                    && !root.nightLight.inhibited && !root.nightLight.busy)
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
        }

        Button {
            objectName: "nightLightConfigureButton"
            visible: !!(root.nightLight && !root.nightLight.enabled)
            icon.name: "settings-configure"
            text: qsTr("Configure Night Light…")
            Accessible.name: text
            onClicked: root.settingsRequested()
        }
    }
}
