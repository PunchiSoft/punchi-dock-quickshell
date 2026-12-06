// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// Brightness and Color detail view: grouped display sliders with optional
// multi-display sync, keyboard backlight card, and semantic Night Light card.
ColumnLayout {
    id: root
    property var brightness: null
    property var keyboardBrightness: null
    property var nightLight: null
    property bool reducedMotion: false
    property bool syncDisplays: false
    signal backRequested()
    signal displaySettingsRequested()
    signal settingsRequested()
    objectName: "topBarBrightnessDetail"
    spacing: Kirigami.Units.smallSpacing

    function focusFirst(): void {
        backButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    function applyDisplayPercent(displayId: string, percent: int): void {
        if (!root.brightness || !root.brightness.provider) return
        if (!root.syncDisplays || root.controllableDisplays.length <= 1) {
            root.brightness.provider.setPercent(displayId, percent)
            return
        }
        for (let i = 0; i < root.controllableDisplays.length; ++i) {
            const entry = root.controllableDisplays[i]
            if (entry) root.brightness.provider.setPercent(String(entry.id), percent)
        }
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
            id: brightnessSettingsBtn
            objectName: "brightnessDetailSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            visible: root.controllableDisplays.length > 0 || root.nightLight !== null
            Accessible.name: qsTr("Display configuration")
            PunchiBalloonTooltip {
                objectName: "brightnessSettingsTooltip"
                targetItem: brightnessSettingsBtn
                preferredEdge: "bottom"
                text: qsTr("Display configuration")
                visible: brightnessSettingsBtn.hovered
            }
            onClicked: root.displaySettingsRequested()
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

    PunchiTopBarSection {
        id: displaysCard
        objectName: "brightnessDisplaysCard"
        visible: root.controllableDisplays.length > 0
        Layout.fillWidth: true
        padding: Kirigami.Units.smallSpacing * 1.5
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("DISPLAYS")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            ToolButton {
                id: syncButton
                objectName: "brightnessSyncToggle"
                PunchiPointerCursor {}
                visible: root.controllableDisplays.length > 1
                checkable: true
                checked: root.syncDisplays
                icon.name: "link"
                text: qsTr("Sync")
                font: Kirigami.Theme.smallFont
                Accessible.name: qsTr("Sync display brightness")
                PunchiBalloonTooltip {
                    objectName: "brightnessSyncTooltip"
                    targetItem: syncButton
                    text: qsTr("Apply the same brightness to all displays")
                    visible: syncButton.hovered
                }
                onToggled: root.syncDisplays = checked
            }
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
                        source: displayRow.modelData.internal === false
                            ? "video-display-symbolic"
                            : (Number(displayRow.modelData.percent) < 50 ? "brightness-low-symbolic" : "brightness-high-symbolic")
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
                    onMoved: root.applyDisplayPercent(String(displayRow.modelData.id), Math.round(value))
                }
            }
        }
    }

    PunchiTopBarSection {
        objectName: "keyboardBrightnessSection"
        visible: !!(root.keyboardBrightness && root.keyboardBrightness.available)
        Layout.fillWidth: true
        padding: Kirigami.Units.smallSpacing * 1.5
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

    PunchiTopBarSection {
        id: nightLightSectionRoot
        objectName: "nightLightControlsCard"
        visible: root.nightLight !== null
        Layout.fillWidth: true
        padding: Kirigami.Units.smallSpacing * 1.5
        spacing: Kirigami.Units.smallSpacing

        readonly property bool isAvailable: !!(root.nightLight && root.nightLight.available)
        readonly property bool isEnabled: isAvailable && !!root.nightLight.enabled
        readonly property bool isInhibited: isEnabled && !!root.nightLight.inhibited
        readonly property bool isActiveSliderVisible: isEnabled && !isInhibited
        readonly property int activeMode: root.nightLight && root.nightLight.mode !== undefined
            ? Number(root.nightLight.mode) : 0

        function selectModeAction(actionId: string): void {
            if (!root.nightLight) return
            nightLightPreviewStopTimer.stop()
            if (typeof root.nightLight.stopPreview === "function")
                root.nightLight.stopPreview()
            if (actionId === "pause") {
                if (typeof root.nightLight.setInhibited === "function")
                    root.nightLight.setInhibited(!nightLightSectionRoot.isInhibited)
                return
            }
            const targetMode = actionId === "schedule" ? 1 : 0
            if (nightLightSectionRoot.isInhibited && typeof root.nightLight.setInhibited === "function")
                root.nightLight.setInhibited(false)
            if (typeof root.nightLight.setMode === "function")
                root.nightLight.setMode(targetMode)
        }

        color: isActiveSliderVisible
            ? Qt.alpha(Kirigami.Theme.neutralTextColor, 0.12)
            : Qt.alpha(Kirigami.Theme.alternateBackgroundColor, 0.55)
        border.color: isActiveSliderVisible
            ? Qt.alpha(Kirigami.Theme.neutralTextColor, 0.35)
            : Qt.alpha(Kirigami.Theme.textColor, 0.07)

        RowLayout {
            objectName: "nightLightSection"
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: nightLightSectionRoot.isActiveSliderVisible
                    ? "redshift-status-on-symbolic" : "redshift-status-off-symbolic"
                isMask: true
                color: nightLightSectionRoot.isActiveSliderVisible
                    ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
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
            Rectangle {
                objectName: "nightLightStatusPill"
                implicitWidth: nightLightStatusLabel.implicitWidth + Kirigami.Units.smallSpacing * 2.5
                implicitHeight: nightLightStatusLabel.implicitHeight + Kirigami.Units.smallSpacing
                radius: height / 2
                color: nightLightSectionRoot.isActiveSliderVisible
                    ? Qt.alpha(Kirigami.Theme.neutralTextColor, 0.18)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.08)
                Label {
                    id: nightLightStatusLabel
                    objectName: "nightLightStatusLabel"
                    anchors.centerIn: parent
                    font: Kirigami.Theme.smallFont
                    text: !nightLightSectionRoot.isAvailable
                        ? qsTr("Unavailable")
                        : (!nightLightSectionRoot.isEnabled
                            ? qsTr("Off")
                            : (nightLightSectionRoot.isInhibited ? qsTr("Paused")
                                : (root.nightLight.running ? qsTr("%1 K").arg(root.nightLight.currentTemperature) : qsTr("On"))))
                    color: nightLightSectionRoot.isActiveSliderVisible
                        ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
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

        Item {
            id: nightLightIntensitySection
            objectName: "nightLightIntensitySection"
            property real drawerProgress: nightLightSectionRoot.isEnabled ? 1 : 0
            Behavior on drawerProgress {
                enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
                NumberAnimation {
                    duration: Kirigami.Units.shortDuration
                    easing.bezierCurve: nightLightSectionRoot.isEnabled
                        ? PunchiMotion.enter : PunchiMotion.exit
                }
            }
            Layout.fillWidth: true
            visible: drawerProgress > 0
            implicitHeight: drawerContent.implicitHeight * drawerProgress
            opacity: drawerProgress
            clip: true

            ColumnLayout {
                id: drawerContent
                width: parent.width
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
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
                        background: Item {
                            implicitWidth: Kirigami.Units.gridUnit * 8
                            implicitHeight: Math.max(18, Kirigami.Units.iconSizes.small + 2)
                            Rectangle {
                                objectName: "nightLightThermalTrack"
                                x: nightLightStrengthSlider.leftPadding
                                    + (nightLightStrengthSlider.handle ? nightLightStrengthSlider.handle.width / 2 : 0)
                                y: nightLightStrengthSlider.topPadding
                                    + (nightLightStrengthSlider.availableHeight - height) / 2
                                width: Math.max(0, nightLightStrengthSlider.availableWidth
                                    - (nightLightStrengthSlider.handle ? nightLightStrengthSlider.handle.width : 0))
                                height: Math.max(5, Math.round(Kirigami.Units.smallSpacing * 1.25))
                                radius: height / 2
                                opacity: nightLightStrengthSlider.enabled ? 1.0 : 0.45
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.35) }
                                    GradientStop { position: 0.5; color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.55) }
                                    GradientStop { position: 1.0; color: Kirigami.Theme.neutralTextColor }
                                }
                            }
                        }
                        handle: Rectangle {
                            objectName: "nightLightStrengthHandle"
                            x: nightLightStrengthSlider.leftPadding + Math.round(
                                nightLightStrengthSlider.visualPosition
                                * Math.max(0, nightLightStrengthSlider.availableWidth - width))
                            y: nightLightStrengthSlider.topPadding
                                + Math.round((nightLightStrengthSlider.availableHeight - height) / 2)
                            implicitWidth: Math.max(18, Kirigami.Units.iconSizes.small + 2)
                            implicitHeight: implicitWidth
                            radius: width / 2
                            opacity: nightLightStrengthSlider.enabled ? 1.0 : 0.55
                            color: nightLightStrengthSlider.pressed
                                ? Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.neutralTextColor, 0.20))
                                : Kirigami.Theme.backgroundColor
                            border.width: nightLightStrengthSlider.activeFocus || nightLightStrengthSlider.pressed ? 2 : 1
                            border.color: nightLightStrengthSlider.activeFocus
                                || nightLightStrengthSlider.pressed || nightLightStrengthSlider.hovered
                                ? Kirigami.Theme.neutralTextColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)
                        }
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
                        color: Kirigami.Theme.neutralTextColor
                        horizontalAlignment: Text.AlignRight
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 2.2
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    id: nightLightModeBar
                    objectName: "nightLightModeBar"
                    readonly property real minimumBarHeight: Math.max(
                        Math.round(Kirigami.Units.gridUnit * 1.6),
                        modeButtonsRow.implicitHeight + 4)
                    Layout.fillWidth: true
                    Layout.minimumHeight: minimumBarHeight
                    Layout.preferredHeight: minimumBarHeight
                    implicitHeight: minimumBarHeight
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.45)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)

                    RowLayout {
                        id: modeButtonsRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 2
                        anchors.rightMargin: 2
                        spacing: 2

                        Repeater {
                            model: [
                                { id: "schedule", label: qsTr("Schedule"), obj: "nightLightModeSchedule" },
                                { id: "constant", label: qsTr("Always On"), obj: "nightLightModeAlwaysOn" },
                                { id: "pause", label: qsTr("Pause"), obj: "nightLightModePause" }
                            ]
                            delegate: ToolButton {
                                id: modeBtn
                                required property var modelData
                                readonly property bool activeOption: modelData.id === "pause"
                                    ? nightLightSectionRoot.isInhibited
                                    : (!nightLightSectionRoot.isInhibited
                                        && nightLightSectionRoot.activeMode === (modelData.id === "schedule" ? 1 : 0))
                                objectName: modelData.obj
                                PunchiPointerCursor {}
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0
                                Layout.preferredHeight: implicitHeight
                                enabled: nightLightSectionRoot.isEnabled && !(root.nightLight && root.nightLight.busy)
                                checkable: true
                                checked: activeOption
                                text: modelData.label
                                font: Kirigami.Theme.smallFont
                                topPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                                bottomPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                                leftPadding: Kirigami.Units.smallSpacing
                                rightPadding: Kirigami.Units.smallSpacing
                                implicitWidth: modeBtnLabel.implicitWidth + leftPadding + rightPadding
                                implicitHeight: Math.max(
                                    Math.round(Kirigami.Units.gridUnit * 1.4),
                                    modeBtnLabel.implicitHeight + topPadding + bottomPadding)
                                Accessible.name: modelData.label
                                Accessible.role: Accessible.RadioButton
                                Accessible.checked: activeOption
                                PunchiBalloonTooltip {
                                    objectName: "nightLightModeTooltip"
                                    targetItem: modeBtn
                                    text: modeBtn.modelData.label
                                    visible: modeBtn.hovered && modeBtnLabel.truncated
                                }
                                onClicked: nightLightSectionRoot.selectModeAction(modelData.id)
                                contentItem: Label {
                                    id: modeBtnLabel
                                    text: modeBtn.text
                                    font: modeBtn.font
                                    color: !modeBtn.enabled
                                        ? Kirigami.Theme.disabledTextColor
                                        : (modeBtn.activeOption
                                            ? Kirigami.Theme.neutralTextColor
                                            : Kirigami.Theme.textColor)
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                background: Rectangle {
                                    radius: Math.max(2, Kirigami.Units.cornerRadius - 2)
                                    color: modeBtn.activeOption
                                        ? Qt.alpha(Kirigami.Theme.neutralTextColor, 0.22)
                                        : modeBtn.hovered
                                            ? Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                            : "transparent"
                                    border.width: modeBtn.activeOption || modeBtn.visualFocus ? 1 : 0
                                    border.color: modeBtn.visualFocus
                                        ? Kirigami.Theme.focusColor
                                        : Qt.alpha(Kirigami.Theme.neutralTextColor, 0.55)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Label {
                        objectName: "nightLightModeCaption"
                        text: nightLightSectionRoot.isInhibited
                            ? qsTr("Paused temporarily")
                            : (nightLightSectionRoot.activeMode === 1
                                ? qsTr("Follows day-night schedule")
                                : qsTr("Constant color temperature"))
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    ToolButton {
                        id: nightLightConfigureBtn
                        objectName: "nightLightConfigureButton"
                        PunchiPointerCursor {}
                        icon.name: "settings-configure"
                        Accessible.name: qsTr("Night Light settings")
                        PunchiBalloonTooltip {
                            objectName: "nightLightSettingsTooltip"
                            targetItem: nightLightConfigureBtn
                            text: qsTr("Night Light settings")
                            visible: nightLightConfigureBtn.hovered
                        }
                        onClicked: root.settingsRequested()
                    }
                }
            }
        }
    }
}
