// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami
import "../../config/PunchiPerformanceAlerts.js" as Alerts
import "../../config/PunchiMotion.js" as PunchiMotion

Item {
    id: root
    required property var samples
    required property var preferences
    required property bool reducedMotion
    readonly property int cpu: Alerts.severity(samples, "cpuTemp", preferences)
    readonly property int gpu: Alerts.severity(samples, "gpuTemp", preferences)
    readonly property int memory: Alerts.severity(samples, "memory", preferences)
    readonly property int disk: Alerts.severity(samples, "disk", preferences)
    readonly property int highest: Math.max(cpu, gpu, memory, disk)
    readonly property bool motion: visible && !reducedMotion && Kirigami.Units.longDuration > 0
    readonly property bool shouldPulse: motion && highest === 3 && preferences.animate !== false
    property real pulse: 0
    readonly property var levels: ["", qsTr("Attention"), qsTr("Warning"), qsTr("Critical")]
    readonly property string summary: {
        if (!highest) return ""
        const names = []
        if (cpu === highest) names.push(qsTr("CPU temperature"))
        if (gpu === highest) names.push(qsTr("GPU temperature"))
        if (memory === highest) names.push(qsTr("RAM"))
        if (disk === highest) names.push(qsTr("Disk /"))
        return qsTr("%1 · %2").arg(levels[highest]).arg(names.join(", "))
    }
    function description(key: string, level: int, title: string, freeGiB: real): string {
        if (!level || !samples.length) return ""
        const limit = (preferences[key] ?? Alerts.defaults[key])[level - 1]
        const reading = Math.round(samples[samples.length - 1][key])
        const lines = [qsTr("%1 · %2").arg(levels[level]).arg(title)]
        if (key === "disk") {
            lines.push(qsTr("%1% of space used. Alert threshold: %2%.").arg(reading).arg(limit))
            if (freeGiB >= 0) {
                const free = Number(freeGiB.toFixed(1))
                lines.push(qsTr("%1 GiB available.").arg(free.toLocaleString(Qt.locale(), "f", Number.isInteger(free) ? 0 : 1)))
            }
        } else if (key === "memory") {
            lines.push(qsTr("%1% of memory in use. Alert threshold: %2%.").arg(reading).arg(limit))
        } else {
            lines.push(qsTr("Temperature: %1 °C. Alert threshold: %2 °C.").arg(reading).arg(limit))
        }
        return lines.join("\n")
    }
    function tint(level: int): color {
        if (level === 3) return Kirigami.Theme.negativeTextColor
        if (level === 2) return Kirigami.Theme.neutralTextColor
        if (level === 1) return "#d5a600"
        return "transparent"
    }
    onShouldPulseChanged: {
        if (shouldPulse) pulses.start()
        else {
            pulses.stop()
            pulse = 0
        }
    }
    SequentialAnimation {
        id: pulses
        loops: 3
        NumberAnimation {
            target: root
            property: "pulse"
            to: 1
            duration: Kirigami.Units.longDuration * 2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.ease
        }
        NumberAnimation {
            target: root
            property: "pulse"
            to: 0
            duration: Kirigami.Units.longDuration * 2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.ease
        }
    }
}
