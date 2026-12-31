// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

ColumnLayout {
    id: root
    objectName: "settingsDockPopups"
    required property PunchiShellSettings settings
    readonly property string activeVariantModes:
        (popupScaleControl.interactionActive || popupHeightControl.interactionActive)
            ? "grid,list,detail"
        : gridIconControl.interactionActive ? "grid"
        : listIconControl.interactionActive ? "list,detail"
        : (fanIconControl.interactionActive || fanLimitControl.interactionActive
            || fanAngleControl.interactionActive || fanSpeedControl.interactionActive)
            ? "fan"
        : ""
    function focusFirst(): void { popupScaleControl.focusControl() }
    spacing: Kirigami.Units.largeSpacing

    Component {
        id: fanAccentGlyph
        PunchiPopupFanGlyph {
            color: Kirigami.Theme.highlightColor
        }
    }
    Component {
        id: fanMutedGlyph
        PunchiPopupFanGlyph {
            color: Kirigami.Theme.disabledTextColor
        }
    }

    PunchiSettingsCard {
        objectName: "dockPopupsCard"
        Layout.fillWidth: true
        title: qsTr("Balloon size")
        titleIconName: "transform-scale"
        infoText: qsTr("Applies to folders and Recent applications in Grid, List, or Detail. Does not affect Fan or Control Center.")
        infoAccessibleName: qsTr("About balloon size")
        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            GridLayout {
                objectName: "popupScaleLayout"
                Layout.fillWidth: true
                columns: width >= Kirigami.Units.gridUnit * 26 ? 2 : 1
                columnSpacing: Kirigami.Units.largeSpacing * 2
                rowSpacing: Kirigami.Units.largeSpacing
                PunchiSettingsScaleControl {
                    id: popupScaleControl
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                    title: qsTr("Popup size")
                    titleIconName: "transform-move-horizontal"
                    showValue: true
                    minimumText: qsTr("Small")
                    nearMinimumText: qsTr("Recommended")
                    nearMinimumPosition: (100 - 80) / (130 - 80)
                    showNearMinimumMarker: true
                    defaultValue: 100
                    maximumText: qsTr("Large")
                    controlName: "popupScale"
                    from: 80; to: 130; stepSize: 5
                    value: Math.round(root.settings.popupScale * 100)
                    onMoved: function(value) { root.settings.popupScale = value / 100 }
                }
                PunchiSettingsScaleControl {
                    id: popupHeightControl
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                    title: qsTr("Popup height")
                    titleIconName: "transform-move-vertical"
                    showValue: true
                    minimumText: qsTr("Short")
                    nearMinimumText: qsTr("Recommended")
                    nearMinimumPosition: (80 - 40) / (90 - 40)
                    showNearMinimumMarker: true
                    defaultValue: 80
                    maximumText: qsTr("Tall")
                    controlName: "popupHeight"
                    from: 40; to: 90; stepSize: 5
                    value: root.settings.popupHeightPercent
                    onMoved: function(value) { root.settings.popupHeightPercent = Math.round(value) }
                }
            }
        }
    }
    // One glyph per presentation: fan rows sit 1.33 icons apart, so a size that
    // reads well in the grid crowds the arc.
    PunchiSettingsCard {
        objectName: "dockPopupIconsCard"
        Layout.fillWidth: true
        title: qsTr("Icon sizes")
        titleIconName: "preferences-desktop-icons"
        infoText: qsTr("Changes icon size in each view. List and Detail share the same value. Appearance depends on your system icon theme.")
        infoAccessibleName: qsTr("About icon sizes")
        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            PunchiSettingsIconSizeControl {
                id: gridIconControl
                Layout.fillWidth: true
                title: qsTr("Grid")
                titleIconName: "view-grid-symbolic"
                controlName: "popupIconSize"
                from: root.settings.popupIconSizeMinimum
                to: root.settings.popupGridIconSizeMaximum
                recommendedValue: Kirigami.Units.iconSizes.large
                value: root.settings.popupIconSize > 0
                    ? root.settings.popupIconSize : Kirigami.Units.iconSizes.large
                onMoved: function(value) { root.settings.popupIconSize = Math.round(value) }
            }
            PunchiSettingsSeparator { Layout.fillWidth: true }
            PunchiSettingsIconSizeControl {
                id: listIconControl
                Layout.fillWidth: true
                title: qsTr("List and detail")
                titleIconName: "view-list-details-symbolic"
                controlName: "popupListIconSize"
                from: root.settings.popupIconSizeMinimum
                to: root.settings.popupListIconSizeMaximum
                recommendedValue: Kirigami.Units.iconSizes.medium
                value: root.settings.popupListIconSize > 0
                    ? root.settings.popupListIconSize : Kirigami.Units.iconSizes.medium
                onMoved: function(value) { root.settings.popupListIconSize = Math.round(value) }
            }
            PunchiSettingsSeparator { Layout.fillWidth: true }
            PunchiSettingsIconSizeControl {
                id: fanIconControl
                Layout.fillWidth: true
                title: qsTr("Fan")
                titleIconComponent: fanMutedGlyph
                controlName: "popupFanIconSize"
                from: root.settings.popupIconSizeMinimum
                to: root.settings.popupFanIconSizeMaximum
                recommendedValue: Kirigami.Units.iconSizes.large
                value: root.settings.popupFanIconSize > 0
                    ? root.settings.popupFanIconSize : Kirigami.Units.iconSizes.large
                onMoved: function(value) { root.settings.popupFanIconSize = Math.round(value) }
            }
        }
    }
    PunchiSettingsCard {
        objectName: "dockPopupFanCard"
        Layout.fillWidth: true
        title: qsTr("Fan")
        titleIconComponent: fanAccentGlyph
        infoText: qsTr("Items fan out directly from the folder icon along a curve, without opening a balloon.")
        infoAccessibleName: qsTr("About fan layout")
        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            PunchiSettingsScaleControl {
                id: fanLimitControl
                Layout.fillWidth: true
                title: qsTr("Maximum items")
                titleIconName: "format-list-unordered"
                controlName: "popupFanRowLimit"
                showValue: true
                valueText: String(Math.round(value))
                minimumText: String(from)
                maximumText: String(to)
                defaultValue: 6
                showDefaultMarker: true
                defaultText: qsTr("Recommended")
                defaultValueText: "6"
                from: root.settings.popupFanRowLimits.minimum
                to: root.settings.popupFanRowLimits.maximum
                stepSize: 1
                value: root.settings.popupFanRowLimit
                onMoved: function(value) { root.settings.popupFanRowLimit = Math.round(value) }
            }
            PunchiSettingsSeparator { Layout.fillWidth: true }
            PunchiSettingsScaleControl {
                id: fanAngleControl
                Layout.fillWidth: true
                title: qsTr("Curve angle")
                titleIconName: "transform-rotate-symbolic"
                controlName: "popupFanRowAngle"
                showValue: true
                valueText: qsTr("%1° per item").arg(Number(value).toLocaleString(Qt.locale(), "f", 1))
                minimumText: qsTr("Left")
                nearMinimumText: qsTr("Straight")
                nearMinimumPosition: 0.5
                captionResetValue: 0
                defaultValue: 1.3
                showDefaultMarker: true
                defaultText: qsTr("Recommended")
                defaultValueText: qsTr("%1° per item").arg(Number(1.3).toLocaleString(Qt.locale(), "f", 1))
                maximumText: qsTr("Right")
                from: root.settings.popupFanRowAngles.minimum
                to: root.settings.popupFanRowAngles.maximum
                stepSize: 0.1
                value: root.settings.popupFanRowAngle
                // One decimal keeps the stored value free of slider float noise,
                // and `|| 0` turns the negative zero of a tiny step into zero.
                onMoved: function(value) { root.settings.popupFanRowAngle = Math.round(value * 10) / 10 || 0 }
            }
            PunchiSettingsSeparator { Layout.fillWidth: true }
            PunchiSettingsScaleControl {
                id: fanSpeedControl
                Layout.fillWidth: true
                title: qsTr("Animation speed")
                titleIconName: "chronometer"
                controlName: "popupFanSpeedPercent"
                showValue: true
                minimumText: qsTr("Slow")
                nearMinimumText: qsTr("Normal")
                nearMinimumPosition: (100 - from) / (to - from)
                defaultValue: 100
                captionResetValue: 100
                disabledHint: qsTr("Disabled by reduced motion.")
                maximumText: qsTr("Fast")
                from: root.settings.popupFanSpeeds.minimum
                to: root.settings.popupFanSpeeds.maximum
                stepSize: 10
                enabled: !root.settings.effectiveReducedMotion
                value: root.settings.popupFanSpeedPercent
                onMoved: function(value) { root.settings.popupFanSpeedPercent = Math.round(value) }
            }
        }
    }
}
