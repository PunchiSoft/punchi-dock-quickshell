// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiPerformanceAlerts.js" as Alerts

ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    readonly property var options: settings.topBarPerformanceAlerts
    readonly property var keys: ["cpuTemp", "gpuTemp", "memory", "disk"]
    readonly property string sensor: keys[Math.max(0, sensors.currentIndex)]
    readonly property string unit: Alerts.maximum(sensor) === 100 ? "%" : "°C"
    readonly property var limits: options[sensor] || Alerts.defaults[sensor]
    spacing: 0

    function change(key: string, value: var): void {
        const next = Object.assign({}, options)
        if (value === undefined) delete next[key]
        else next[key] = value
        settings.topBarPerformanceAlerts = next
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Performance alerts")
        font.weight: Font.DemiBold
        Switch {
            objectName: "performanceAlertsEnabled"
            Accessible.name: qsTr("Performance alerts")
            checked: root.options.enabled !== false
            onToggled: root.change("enabled", checked)
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        visible: root.options.enabled !== false
        text: qsTr("Animate critical alerts")
        Switch {
            objectName: "performanceAlertsAnimate"
            Accessible.name: qsTr("Animate critical alerts")
            checked: root.options.animate !== false
            onToggled: root.change("animate", checked)
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        visible: root.options.enabled !== false
        text: qsTr("Alert thresholds")
        ComboBox {
            id: sensors
            objectName: "performanceAlertSensor"
            Accessible.name: qsTr("Alert thresholds")
            model: [qsTr("CPU temperature"), qsTr("GPU temperature"), qsTr("RAM usage"), qsTr("Disk usage (/)")]
            implicitContentWidthPolicy: ComboBox.WidestText
        }
        ComboBox {
            id: mode
            objectName: "performanceAlertMode"
            Accessible.name: sensors.currentText
            model: [qsTr("Default"), qsTr("Custom"), qsTr("Off")]
            implicitContentWidthPolicy: ComboBox.WidestText
            currentIndex: root.options[root.sensor] === false ? 2 : root.options[root.sensor] ? 1 : 0
            onActivated: index => root.change(root.sensor, index === 2 ? false : index === 1 ? root.limits.slice() : undefined)
        }
    }
    Repeater {
        model: [qsTr("Attention"), qsTr("Warning"), qsTr("Critical")]
        delegate: PunchiSettingsScaleControl {
            id: row
            required property int index
            required property string modelData
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            visible: root.options.enabled !== false && mode.currentIndex !== 2
            enabled: mode.currentIndex === 1
            title: modelData
            controlName: "performanceAlertLimit-" + index
            showValue: true
            valueText: Math.round(value) + " " + root.unit
            minimumText: from + " " + root.unit
            maximumText: to + " " + root.unit
            // A common axis keeps higher levels visually farther to the right.
            from: 0
            to: Alerts.maximum(root.sensor)
            readonly property int lower: index === 0 ? 1 : root.limits[index - 1] + 1
            readonly property int upper: index === 2 ? to : root.limits[index + 1] - 1
            stepSize: 1
            value: root.limits[index]
            readonly property int original: Alerts.defaults[root.sensor][index]
            defaultValue: original >= lower && original <= upper ? original : NaN
            defaultValueText: original + " " + root.unit
            nearMinimumText: qsTr("Recommended (%1)").arg(defaultValueText)
            nearMinimumPosition: (original - from) / (to - from)
            showNearMinimumMarker: true
            guideValues: root.limits.filter((v, i) => i !== row.index)
            onMoved: function(newValue) {
                const next = root.limits.slice()
                next[index] = Math.max(lower, Math.min(upper, Math.round(newValue)))
                root.change(root.sensor, next)
            }
        }
    }
}
