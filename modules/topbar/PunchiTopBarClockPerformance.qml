// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "PunchiTelemetryStyle.js" as TelemetryStyle

// Performance tab inside the Clock Balloon displaying gated CPU, memory,
// optional vendor-colored GPU, and root disk telemetry along with System Monitor.
ColumnLayout {
    id: root
    property var telemetry: null
    property var energy: null
    property string powerProfileShortcut: ""
    property bool powerProfileColorEnabled: true
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    property bool reducedMotion: false

    signal systemMonitorRequested()
    signal powerSettingsRequested()

    objectName: "clockPerformanceTab"
    spacing: Kirigami.Units.smallSpacing * 1.5

    readonly property bool hasTelemetry: !!(root.telemetry && root.telemetry.available)
    readonly property bool hasGpu: !!(root.telemetry && root.telemetry.gpuAvailable)
    readonly property string gpuVendor: root.telemetry && root.telemetry.gpuVendor
        ? String(root.telemetry.gpuVendor) : ""
    readonly property string gpuVendorLabel: TelemetryStyle.gpuVendorLabel(root.gpuVendor)
    readonly property color gpuAccentColor: TelemetryStyle.gpuVendorAccent(
        root.gpuVendor, Kirigami.Theme.highlightColor)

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
                Layout.minimumWidth: 0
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
                Layout.minimumWidth: 0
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
                objectName: "clockPerfGpuGauge"
                visible: root.hasGpu
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                title: root.gpuVendorLabel.length > 0
                    ? qsTr("GPU · %1").arg(root.gpuVendorLabel) : qsTr("GPU")
                value: root.hasGpu && root.telemetry ? root.telemetry.gpuPercent : -1
                subtitle: root.hasGpu && root.telemetry && root.telemetry.gpuTemperatureC >= 0
                    ? qsTr("%1 °C").arg(Math.round(root.telemetry.gpuTemperatureC))
                    : (root.gpuVendorLabel.length > 0 ? root.gpuVendorLabel : qsTr("Graphics"))
                accentColor: root.gpuAccentColor
                reducedMotion: root.reducedMotion
            }

            PunchiTopBarTelemetryGauge {
                objectName: "clockPerfDiskGauge"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                title: qsTr("Disk /")
                value: root.hasTelemetry && root.telemetry ? root.telemetry.rootDiskPercent : -1
                subtitle: root.hasTelemetry && root.telemetry && root.telemetry.rootDiskTotalGiB > 0
                    ? qsTr("%1 / %2 GiB")
                        .arg(Math.round(root.telemetry.rootDiskUsedGiB))
                        .arg(Math.round(root.telemetry.rootDiskTotalGiB))
                    : qsTr("Storage")
                accentColor: Kirigami.Theme.neutralTextColor
                reducedMotion: root.reducedMotion
            }
        }
    }

    PunchiTopBarPowerProfileCard {
        Layout.fillWidth: true
        energy: root.energy
        shortcutText: root.powerProfileShortcut
        colorEnabled: root.powerProfileColorEnabled
        powerSaverColor: root.powerSaverColor
        balancedColor: root.balancedColor
        performanceColor: root.performanceColor
        reducedMotion: root.reducedMotion
        onSettingsRequested: root.powerSettingsRequested()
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
                text: {
                    if (!root.hasGpu)
                        return qsTr("Unavailable")
                    const parts = []
                    if (root.gpuVendorLabel.length > 0)
                        parts.push(root.gpuVendorLabel)
                    if (root.telemetry.gpuPercent >= 0)
                        parts.push(qsTr("%1%").arg(Math.round(root.telemetry.gpuPercent)))
                    if (root.telemetry.gpuTemperatureC >= 0)
                        parts.push(qsTr("%1 °C").arg(Math.round(root.telemetry.gpuTemperatureC)))
                    return parts.length > 0 ? parts.join(" · ") : qsTr("Available")
                }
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
