// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Power profile, battery state, and sleep/screen-locking inhibition detail view.
ColumnLayout {
    id: root
    property var control: null
    signal backRequested()
    signal settingsRequested()
    objectName: "topBarEnergyControl"
    spacing: Kirigami.Units.smallSpacing

    function focusFirst(): void {
        backButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        ToolButton {
            id: backButton
            objectName: "energyDetailBack"
            PunchiPointerCursor {}
            icon.name: "go-previous"
            Accessible.name: qsTr("Back")
            onClicked: root.backRequested()
        }
        Label {
            objectName: "energyDetailTitle"
            text: root.control && root.control.hasBatteries ? qsTr("Power and battery") : qsTr("Power Management")
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font: Kirigami.Theme.defaultFont
            color: Kirigami.Theme.textColor
        }
        ToolButton {
            id: settingsButton
            objectName: "energyDetailSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            Accessible.name: qsTr("Power Management settings")
            onClicked: root.settingsRequested()
        }
    }

    Label {
        objectName: "energyUnavailableLabel"
        visible: !root.control || !root.control.valid
        text: qsTr("Unavailable")
        color: Kirigami.Theme.disabledTextColor
        Layout.fillWidth: true
        textFormat: Text.PlainText
    }

    ColumnLayout {
        objectName: "energyProfileSection"
        visible: !!(root.control && root.control.powerProfilesAvailable && root.control.profiles.length > 0)
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon {
                source: "speedometer"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Power Profile")
                font.weight: Font.Medium
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Label {
                objectName: "energyActiveProfileLabel"
                text: root.control ? root.control.activeProfileLabel : ""
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }

        // One row while every icon and label fits whole; otherwise one full-width
        // button per line, so a long or translated label is never cut or spilled.
        GridLayout {
            id: profileSelector
            objectName: "energyProfileSelector"
            Layout.fillWidth: true
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            readonly property real rowWidth: {
                let total = profileRepeater.count > 1 ? columnSpacing * (profileRepeater.count - 1) : 0
                for (let index = 0; index < profileRepeater.count; ++index) {
                    const button = profileRepeater.itemAt(index)
                    if (button) total += button.implicitWidth
                }
                return total
            }
            columns: profileSelector.rowWidth <= profileSelector.width ? Math.max(1, profileRepeater.count) : 1
            Repeater {
                id: profileRepeater
                model: root.control ? root.control.profiles : []
                delegate: Button {
                    required property var modelData
                    objectName: "energyProfileButton-" + modelData.id
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    checkable: true
                    checked: !!(root.control && root.control.activeProfile === modelData.id)
                    enabled: !!(root.control && !root.control.profilePending && modelData.known && !modelData.inhibited)
                    text: modelData.label
                    icon.name: modelData.id === "power-saver"
                        ? "battery-profile-powersave-symbolic"
                        : (modelData.id === "performance" ? "battery-profile-performance-symbolic" : "speedometer")
                    Accessible.name: modelData.label
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: checked
                    onClicked: if (root.control) root.control.setProfile(modelData.id)
                }
            }
        }

        Label {
            objectName: "energyTlpNote"
            visible: !!(root.control && root.control.tlpInstalled)
            text: qsTr("Power profiles are unavailable while TLP is installed.")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
        }

        Label {
            objectName: "energyPerformanceInhibitedLabel"
            visible: !!(root.control && root.control.performanceInhibitedReason !== "")
            text: qsTr("Performance mode unavailable: %1").arg(root.control ? root.control.performanceInhibitedReason : "")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.neutralTextColor
            Layout.fillWidth: true
        }

        Label {
            objectName: "energyPerformanceDegradedLabel"
            visible: !!(root.control && root.control.performanceDegradedReason !== "")
            text: qsTr("Performance mode degraded: %1").arg(root.control ? root.control.performanceDegradedReason : "")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.neutralTextColor
            Layout.fillWidth: true
        }

        Label {
            objectName: "energyProfileErrorLabel"
            visible: !!(root.control && root.control.profileError !== "")
            text: root.control ? root.control.profileError : ""
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.negativeTextColor
            Layout.fillWidth: true
        }

        Repeater {
            objectName: "energyProfileHoldsRepeater"
            model: root.control ? root.control.profileHolds : []
            delegate: Label {
                required property var modelData
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                text: qsTr("Profile held by %1: %2")
                    .arg(modelData.application || qsTr("Application"))
                    .arg(modelData.reason || "")
            }
        }
    }

    ColumnLayout {
        objectName: "energyBatteriesSection"
        visible: !!(root.control && root.control.hasBatteries)
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            objectName: "energyBatteriesRepeater"
            model: root.control ? root.control.batteries : []
            delegate: ColumnLayout {
                id: batteryRow
                required property var modelData
                required property int index
                objectName: "energyBatteryRow-" + batteryRow.index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing / 2

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        objectName: "energyBatteryName-" + batteryRow.index
                        text: batteryRow.modelData.name
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Label {
                        objectName: "energyBatteryPercent-" + batteryRow.index
                        text: batteryRow.modelData.percentText
                        textFormat: Text.PlainText
                    }
                }

                ProgressBar {
                    objectName: "energyBatteryProgress-" + batteryRow.index
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    value: batteryRow.modelData.percentKnown ? batteryRow.modelData.percent : 0
                    visible: batteryRow.modelData.percentKnown
                    Accessible.name: qsTr("%1 charge level: %2").arg(batteryRow.modelData.name).arg(batteryRow.modelData.percentText)
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        objectName: "energyBatteryState-" + batteryRow.index
                        text: batteryRow.modelData.chargeStateLabel
                        color: Kirigami.Theme.disabledTextColor
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Label {
                        objectName: "energyBatteryHealth-" + batteryRow.index
                        text: qsTr("Health: %1").arg(batteryRow.modelData.healthText)
                        color: Kirigami.Theme.disabledTextColor
                        textFormat: Text.PlainText
                    }
                }

                Label {
                    objectName: "energyRemainingTimeLabel"
                    visible: batteryRow.modelData.isPrimary && batteryRow.modelData.chargeState === "discharging"
                        && !!(root.control && root.control.remainingTimeText !== "")
                    text: qsTr("Estimated time remaining: %1").arg(root.control ? root.control.remainingTimeText : "")
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                Label {
                    objectName: "energyChargeLimitLabel"
                    visible: batteryRow.modelData.isPrimary && !!(root.control && (root.control.hasChargeLimit || root.control.conservationModeEnabled))
                    text: root.control && root.control.conservationModeEnabled
                        ? qsTr("Battery conservation mode is active.")
                        : (root.control && root.control.chargeStartThreshold > 0
                            ? qsTr("Charging limited between %1% and %2%.").arg(root.control.chargeStartThreshold).arg(root.control.chargeStopThreshold)
                            : qsTr("Charging limited to %1%.").arg(root.control ? root.control.chargeStopThreshold : 100))
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }
    }

    ColumnLayout {
        objectName: "energyInhibitionSection"
        visible: !!(root.control && (root.control.manualInhibitionAvailable
            || root.control.inhibitsLidAction
            || root.control.activeExternalInhibitions.length > 0))
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            visible: !!(root.control && root.control.manualInhibitionAvailable)
            Kirigami.Icon {
                objectName: "energyManualInhibitionIcon"
                source: root.control && root.control.manuallyInhibited
                    ? "system-suspend-inhibited-symbolic"
                    : "system-suspend-uninhibited-symbolic"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Manually block sleep and screen locking")
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Switch {
                id: manualInhibitionSwitch
                objectName: "energyManualInhibitionSwitch"
                PunchiPointerCursor {}
                checked: !!(root.control && root.control.manuallyInhibited)
                enabled: !!(root.control && root.control.manualInhibitionAvailable && !root.control.inhibitionPending)
                Accessible.name: qsTr("Manually block sleep and screen locking")
                onToggled: if (root.control) root.control.setManualInhibition(checked)
            }
        }

        Label {
            objectName: "energyManualInhibitionWarning"
            visible: !!(root.control && root.control.manuallyInhibited)
            text: qsTr("This will result in higher energy consumption.")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.neutralTextColor
            Layout.fillWidth: true
        }

        Label {
            objectName: "energyInhibitionErrorLabel"
            visible: !!(root.control && root.control.inhibitionError !== "")
            text: root.control ? root.control.inhibitionError : ""
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.negativeTextColor
            Layout.fillWidth: true
        }

        Label {
            objectName: "energyLidInhibitionNote"
            visible: !!(root.control && root.control.inhibitsLidAction)
            text: qsTr("Your laptop is configured not to sleep when closing the lid while an external monitor is connected.")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
        }

        Repeater {
            objectName: "energyExternalInhibitionsRepeater"
            model: root.control ? root.control.activeExternalInhibitions : []
            delegate: Label {
                required property var modelData
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
                readonly property string sourceLabel: modelData.appName || qsTr("An application")
                text: {
                    if (modelData.what === "sleep") {
                        return modelData.reason
                            ? qsTr("%1 is blocking sleep: %2").arg(sourceLabel).arg(modelData.reason)
                            : qsTr("%1 is blocking sleep.").arg(sourceLabel)
                    }
                    if (modelData.what === "screen") {
                        return modelData.reason
                            ? qsTr("%1 is blocking screen locking: %2").arg(sourceLabel).arg(modelData.reason)
                            : qsTr("%1 is blocking screen locking.").arg(sourceLabel)
                    }
                    return modelData.reason
                        ? qsTr("%1 is blocking sleep and screen locking: %2").arg(sourceLabel).arg(modelData.reason)
                        : qsTr("%1 is blocking sleep and screen locking.").arg(sourceLabel)
                }
            }
        }
    }
}
