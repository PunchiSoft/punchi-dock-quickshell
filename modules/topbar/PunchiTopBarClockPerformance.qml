// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Performance tab inside the Clock Balloon displaying gated CPU, memory, root
// disk, and optional GPU telemetry along with a shortcut to System Monitor.
ColumnLayout {
    id: root
    property var telemetry: null
    property bool reducedMotion: false

    signal systemMonitorRequested()

    objectName: "clockPerformanceTab"
    spacing: Kirigami.Units.smallSpacing * 1.5

    readonly property bool hasTelemetry: !!(root.telemetry && root.telemetry.available)
    readonly property bool hasGpu: !!(root.telemetry && root.telemetry.gpuAvailable)

    PunchiTopBarSection {
        Layout.fillWidth: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PunchiTopBarTelemetryGauge {
                objectName: "clockPerfCpuGauge"
                Layout.fillWidth: true
                title: qsTr("CPU")
                value: root.hasTelemetry ? root.telemetry.cpuPercent : -1
                subtitle: root.hasTelemetry && root.telemetry.cpuTemperatureC >= 0
                    ? qsTr("%1 °C").arg(Math.round(root.telemetry.cpuTemperatureC))
                    : qsTr("Processor")
                accentColor: Kirigami.Theme.highlightColor
                reducedMotion: root.reducedMotion
            }

            PunchiTopBarTelemetryGauge {
                objectName: "clockPerfMemoryGauge"
                Layout.fillWidth: true
                title: qsTr("RAM")
                value: root.hasTelemetry ? root.telemetry.memoryPercent : -1
                subtitle: root.hasTelemetry && root.telemetry.memoryTotalGiB > 0
                    ? qsTr("%1 / %2 GiB")
                        .arg(Number(root.telemetry.memoryUsedGiB).toFixed(1))
                        .arg(Number(root.telemetry.memoryTotalGiB).toFixed(1))
                    : qsTr("Memory")
                accentColor: Kirigami.Theme.positiveTextColor
                reducedMotion: root.reducedMotion
            }

            PunchiTopBarTelemetryGauge {
                objectName: "clockPerfThirdGauge"
                Layout.fillWidth: true
                title: root.hasGpu && root.telemetry.gpuPercent >= 0 ? qsTr("GPU") : qsTr("Disk /")
                value: root.hasGpu && root.telemetry && root.telemetry.gpuPercent >= 0
                    ? root.telemetry.gpuPercent
                    : (root.hasTelemetry && root.telemetry ? root.telemetry.rootDiskPercent : -1)
                subtitle: root.hasGpu && root.telemetry && root.telemetry.gpuPercent >= 0
                    ? (root.telemetry.gpuTemperatureC >= 0
                        ? qsTr("%1 °C").arg(Math.round(root.telemetry.gpuTemperatureC))
                        : qsTr("Graphics"))
                    : (root.hasTelemetry && root.telemetry && root.telemetry.rootDiskTotalGiB > 0
                        ? qsTr("%1 / %2 GiB")
                            .arg(Math.round(root.telemetry.rootDiskUsedGiB))
                            .arg(Math.round(root.telemetry.rootDiskTotalGiB))
                        : qsTr("Storage"))
                accentColor: Kirigami.Theme.neutralTextColor
                reducedMotion: root.reducedMotion
            }
        }
    }

    PunchiTopBarSection {
        Layout.fillWidth: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing * 0.75

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Load average (1m · 5m · 15m)")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Label {
                objectName: "clockPerfLoadAverage"
                text: root.hasTelemetry && root.telemetry.loadAverageText
                    ? root.telemetry.loadAverageText : qsTr("Unavailable")
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Root filesystem (/)")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Label {
                objectName: "clockPerfRootDisk"
                text: root.hasTelemetry && root.telemetry.rootDiskTotalGiB > 0
                    ? qsTr("%1% · %2 / %3 GiB")
                        .arg(Math.round(root.telemetry.rootDiskPercent))
                        .arg(Math.round(root.telemetry.rootDiskUsedGiB))
                        .arg(Math.round(root.telemetry.rootDiskTotalGiB))
                    : qsTr("Unavailable")
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Graphics sensor")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Label {
                objectName: "clockPerfGpuStatus"
                text: !root.hasGpu
                    ? qsTr("Unavailable")
                    : (root.telemetry.gpuPercent >= 0
                        ? (root.telemetry.gpuTemperatureC >= 0
                            ? qsTr("%1% · %2 °C").arg(Math.round(root.telemetry.gpuPercent)).arg(Math.round(root.telemetry.gpuTemperatureC))
                            : qsTr("%1%").arg(Math.round(root.telemetry.gpuPercent)))
                        : qsTr("%1 °C").arg(Math.round(root.telemetry.gpuTemperatureC)))
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: root.hasGpu ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            Button {
                objectName: "clockPerfSystemMonitor"
                PunchiPointerCursor {}
                icon.name: "utilities-system-monitor"
                text: qsTr("Open System Monitor")
                Accessible.name: text
                onClicked: root.systemMonitorRequested()
            }
        }
    }
}
