// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "../../components"
import "PunchiTelemetryStyle.js" as TelemetryStyle

// Dashboard tab inside the Clock Balloon. Places the host identity card across
// the full top row and pairs the compact monthly calendar on the bottom left
// with telemetry, power profile, and weather cards on the bottom right.
ColumnLayout {
    id: root
    property date now: new Date()
    property var hostInfo: null
    property var telemetry: null
    property var energy: null
    property var holidays: null
    property string powerProfileShortcut: ""
    property bool powerProfileColorEnabled: true
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    property var weather: null
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool hostActive: true
    property bool reducedMotion: false
    property bool weatherPickerOpen: false

    signal weatherPickerToggleRequested(Item anchor)
    signal tabRequested(int index)
    signal systemMonitorRequested()
    signal powerSettingsRequested()
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal weatherUnitChanged(string unit)

    objectName: "clockDashboardTab"
    readonly property bool threeColumnLayout: width >= Kirigami.Units.gridUnit * 36
    readonly property bool wideLayout: width >= Kirigami.Units.gridUnit * 26
    spacing: Kirigami.Units.smallSpacing * 1.5

    function openCurrentMonth(): void {
        calendar.openCurrentMonth()
    }
    function focusFirst(): void {
        calendar.focusFirst()
    }
    function focusWeatherTrigger(preferredAnchor: Item): void {
        weatherCard.focusTrigger(preferredAnchor)
    }

    PunchiTopBarSection {
        objectName: "clockDashboardHostCard"
        Layout.fillWidth: true
        clip: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: Kirigami.Units.cornerRadius * 1.5
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                    Layout.alignment: Qt.AlignVCenter

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        source: root.hostInfo && root.hostInfo.logo ? root.hostInfo.logo : "distributor-logo"
                        fallback: "distributor-logo"
                        width: Kirigami.Units.iconSizes.medium
                        height: Kirigami.Units.iconSizes.medium
                        Accessible.ignored: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    Label {
                        objectName: "clockDashboardDistroName"
                        text: root.hostInfo && root.hostInfo.name ? root.hostInfo.name : qsTr("KDE Plasma")
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }

                    Label {
                        objectName: "clockDashboardHostMeta"
                        readonly property string summaryPart: root.hostInfo && root.hostInfo.sessionSummary
                            ? String(root.hostInfo.sessionSummary)
                            : (root.hostInfo && root.hostInfo.sessionName ? String(root.hostInfo.sessionName) : "")
                        text: summaryPart
                        visible: text.length > 0
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                }

                AbstractButton {
                    id: uptimeMonitorButton
                    objectName: "clockDashboardMonitorButton"
                    readonly property string uptimeLabel: root.hostInfo && root.hostInfo.uptimeText
                        ? String(root.hostInfo.uptimeText) : qsTr("System Monitor")
                    PunchiPointerCursor {}
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    leftPadding: Kirigami.Units.smallSpacing * 1.5
                    rightPadding: Kirigami.Units.smallSpacing * 1.5
                    topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                    bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                    implicitWidth: uptimePillLabel.implicitWidth + leftPadding + rightPadding
                    implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.3,
                        uptimePillLabel.implicitHeight + topPadding + bottomPadding)
                    Layout.alignment: Qt.AlignTop
                    Accessible.name: qsTr("Open System Monitor")
                    Accessible.description: uptimeLabel
                    Accessible.role: Accessible.Button
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardMonitorTooltip"
                        targetItem: uptimeMonitorButton
                        text: qsTr("Open System Monitor")
                        visible: uptimeMonitorButton.hovered
                    }
                    onClicked: root.systemMonitorRequested()
                    contentItem: Label {
                        id: uptimePillLabel
                        text: uptimeMonitorButton.uptimeLabel
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: height / 2
                        color: uptimeMonitorButton.pressed
                            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                            : (uptimeMonitorButton.hovered
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                                : Qt.alpha(Kirigami.Theme.highlightColor, 0.12))
                        border.width: 1
                        border.color: uptimeMonitorButton.visualFocus
                            ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.highlightColor, 0.32)
                    }
                }
            }

            GridLayout {
                id: hostGrid
                objectName: "clockDashboardHostGrid"
                Layout.fillWidth: true
                columns: root.wideLayout ? 4 : 2
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [
                        {
                            key: "kernel",
                            label: qsTr("KERNEL"),
                            value: root.hostInfo && root.hostInfo.kernelVersion
                                ? String(root.hostInfo.kernelVersion) : qsTr("—")
                        },
                        {
                            key: "host",
                            label: qsTr("HOST"),
                            value: root.hostInfo && root.hostInfo.hostName
                                ? String(root.hostInfo.hostName) : qsTr("—")
                        },
                        {
                            key: "compositor",
                            label: qsTr("COMPOSITOR"),
                            value: root.hostInfo && root.hostInfo.compositorLabel
                                ? String(root.hostInfo.compositorLabel) : qsTr("—")
                        },
                        {
                            key: "shell",
                            label: qsTr("SHELL"),
                            value: root.hostInfo && root.hostInfo.shellLabel
                                ? String(root.hostInfo.shellLabel) : qsTr("Quickshell")
                        }
                    ]
                    delegate: Rectangle {
                        id: hostTile
                        required property var modelData
                        objectName: "clockDashboardHostTile-" + modelData.key
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: hostTileCol.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: Kirigami.Units.cornerRadius
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                        ColumnLayout {
                            id: hostTileCol
                            anchors.fill: parent
                            anchors.margins: Kirigami.Units.smallSpacing
                            spacing: 1

                            Label {
                                text: hostTile.modelData.label
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                font.weight: Font.DemiBold
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }

                            Label {
                                objectName: "clockDashboardHostValue-" + hostTile.modelData.key
                                text: hostTile.modelData.value
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }

    GridLayout {
        Layout.fillWidth: true
        columns: root.threeColumnLayout ? 3 : (root.wideLayout ? 2 : 1)
        columnSpacing: Kirigami.Units.smallSpacing * 1.5
        rowSpacing: Kirigami.Units.smallSpacing * 1.5

        ColumnLayout {
            id: centerCol
            Layout.column: root.threeColumnLayout ? 1 : 0
            Layout.row: 0
            Layout.rowSpan: root.threeColumnLayout ? 1 : (root.wideLayout ? 2 : 1)
            Layout.fillWidth: true
            Layout.fillHeight: root.threeColumnLayout
            Layout.minimumWidth: root.wideLayout
                ? Math.max(calendar.calendarWidth + Kirigami.Units.mediumSpacing * 2,
                    Kirigami.Units.gridUnit * (root.threeColumnLayout ? 14 : 13))
                : 0
            Layout.preferredWidth: root.threeColumnLayout
                ? Math.round(root.width * 0.43)
                : (root.wideLayout ? Math.round(root.width * 0.44) : root.width)
            Layout.alignment: root.threeColumnLayout ? Qt.AlignLeft : Qt.AlignTop
            spacing: Kirigami.Units.smallSpacing * 1.5

            PunchiTopBarSection {
                objectName: "clockDashboardCalendarCard"
                Layout.fillWidth: true
                Layout.fillHeight: root.wideLayout
                clip: true
                padding: Kirigami.Units.mediumSpacing

                PunchiTopBarCalendar {
                    id: calendar
                    now: root.now
                    holidayService: root.holidays
                    compact: true
                    fillHeight: root.wideLayout
                    Layout.fillWidth: true
                    Layout.fillHeight: root.wideLayout
                }
            }

            PunchiTopBarPowerProfileCard {
                Layout.fillWidth: true
                compactIconsOnly: true
                energy: root.energy
                shortcutText: root.powerProfileShortcut
                colorEnabled: root.powerProfileColorEnabled
                powerSaverColor: root.powerSaverColor
                balancedColor: root.balancedColor
                performanceColor: root.performanceColor
                reducedMotion: root.reducedMotion
                onSettingsRequested: root.powerSettingsRequested()
            }
        }

        PunchiTopBarSection {
            objectName: "clockDashboardTelemetryCard"
            Layout.column: root.threeColumnLayout ? 2 : (root.wideLayout ? 1 : 0)
            Layout.row: root.threeColumnLayout ? 0 : (root.wideLayout ? 0 : 1)
            Layout.fillWidth: true
            Layout.fillHeight: root.threeColumnLayout
            Layout.minimumWidth: root.threeColumnLayout ? Kirigami.Units.gridUnit * 12 : 0
            Layout.preferredWidth: root.threeColumnLayout
                ? Math.round(root.width * 0.29)
                : (root.wideLayout ? Math.round(root.width * 0.56) : root.width)
            Layout.alignment: root.threeColumnLayout ? Qt.AlignLeft : Qt.AlignTop
            padding: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Label {
                    text: qsTr("System Status")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                ToolButton {
                    id: openPerformanceBtn
                    objectName: "clockDashboardOpenPerformance"
                    PunchiPointerCursor {}
                    icon.name: "go-next"
                    Accessible.name: qsTr("Open performance details")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardPerformanceTooltip"
                        targetItem: openPerformanceBtn
                        text: qsTr("Performance")
                        visible: openPerformanceBtn.hovered
                    }
                    onClicked: root.tabRequested(1)
                }
            }

            GridLayout {
                id: telemetryGrid
                objectName: "clockDashboardTelemetryGrid"
                readonly property bool hasTelemetry: !!(root.telemetry && root.telemetry.available)
                readonly property bool hasGpu: !!(root.telemetry && root.telemetry.gpuAvailable)
                readonly property string gpuVendor: root.telemetry && root.telemetry.gpuVendor
                    ? String(root.telemetry.gpuVendor) : ""
                readonly property string gpuVendorLabel: TelemetryStyle.gpuVendorLabel(gpuVendor)
                Layout.fillWidth: true
                columns: root.threeColumnLayout ? 1 : (hasGpu ? 2 : 3)
                columnSpacing: Kirigami.Units.smallSpacing * 1.5
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: {
                        const t = root.telemetry
                        const hasTel = !!(t && t.available)
                        const hasGpuNow = !!(t && t.gpuAvailable)
                        const cpuPct = hasTel && t.cpuPercent >= 0 ? Math.round(t.cpuPercent) : -1
                        const cpuTemp = hasTel && t.cpuTemperatureC >= 0 ? Math.round(t.cpuTemperatureC) : -1
                        const ramPct = hasTel && t.memoryPercent >= 0 ? Math.round(t.memoryPercent) : -1
                        const ramUsed = hasTel && t.memoryUsedGiB >= 0 ? Number(t.memoryUsedGiB).toFixed(1) : ""
                        const ramTotal = hasTel && t.memoryTotalGiB > 0 ? Number(t.memoryTotalGiB).toFixed(1) : ""
                        const diskPct = hasTel && t.rootDiskPercent >= 0 ? Math.round(t.rootDiskPercent) : -1
                        const diskUsed = hasTel && t.rootDiskUsedGiB >= 0 ? Math.round(t.rootDiskUsedGiB) : -1
                        const diskTotal = hasTel && t.rootDiskTotalGiB > 0 ? Math.round(t.rootDiskTotalGiB) : -1
                        const items = [
                            {
                                key: "cpu",
                                label: qsTr("CPU"),
                                value: cpuPct,
                                reading: cpuPct >= 0
                                    ? (cpuTemp >= 0 ? qsTr("%1% · %2°").arg(cpuPct).arg(cpuTemp) : qsTr("%1%").arg(cpuPct))
                                    : (cpuTemp >= 0 ? qsTr("%1°").arg(cpuTemp) : qsTr("—")),
                                detail: cpuTemp >= 0 ? qsTr("%1 °C").arg(cpuTemp) : ""
                            },
                            {
                                key: "ram",
                                label: qsTr("RAM"),
                                value: ramPct,
                                reading: ramPct >= 0 ? qsTr("%1%").arg(ramPct) : qsTr("—"),
                                detail: ramTotal.length > 0 ? qsTr("%1 / %2 GiB").arg(ramUsed).arg(ramTotal) : ""
                            }
                        ]
                        if (hasGpuNow) {
                            const gpuPct = t.gpuPercent >= 0 ? Math.round(t.gpuPercent) : -1
                            const gpuTemp = t.gpuTemperatureC >= 0 ? Math.round(t.gpuTemperatureC) : -1
                            items.push({
                                key: "gpu",
                                label: telemetryGrid.gpuVendorLabel.length > 0
                                    ? qsTr("GPU · %1").arg(telemetryGrid.gpuVendorLabel) : qsTr("GPU"),
                                value: gpuPct,
                                reading: gpuPct >= 0
                                    ? (gpuTemp >= 0 ? qsTr("%1% · %2°").arg(gpuPct).arg(gpuTemp) : qsTr("%1%").arg(gpuPct))
                                    : (gpuTemp >= 0 ? qsTr("%1°").arg(gpuTemp) : qsTr("—")),
                                detail: gpuTemp >= 0 ? qsTr("%1 °C").arg(gpuTemp) : ""
                            })
                        }
                        items.push({
                            key: "disk",
                            label: qsTr("Disk"),
                            value: diskPct,
                            reading: diskPct >= 0 ? qsTr("%1%").arg(diskPct) : qsTr("—"),
                            detail: diskTotal > 0 ? qsTr("%1 / %2 GiB").arg(diskUsed).arg(diskTotal) : ""
                        })
                        return items
                    }
                    delegate: RowLayout {
                        id: metricCol
                        required property var modelData
                        readonly property color barColor: modelData.key === "ram"
                            ? Kirigami.Theme.positiveTextColor
                            : (modelData.key === "disk"
                                ? Kirigami.Theme.neutralTextColor
                                : (modelData.key === "gpu"
                                    ? TelemetryStyle.gpuVendorAccent(
                                        telemetryGrid.gpuVendor, Kirigami.Theme.highlightColor)
                                    : Kirigami.Theme.highlightColor))
                        readonly property real clampedValue: modelData.value >= 0
                            ? Math.max(0, Math.min(100, modelData.value)) : 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            visible: root.threeColumnLayout
                            Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 2.1)
                            Layout.preferredHeight: Layout.preferredWidth
                            Layout.alignment: Qt.AlignVCenter

                            Shape {
                                id: ringShape
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                                    strokeWidth: 3.5
                                    capStyle: ShapePath.RoundCap
                                    PathAngleArc {
                                        centerX: ringShape.width / 2
                                        centerY: ringShape.height / 2
                                        radiusX: Math.max(4, ringShape.width / 2 - 3)
                                        radiusY: radiusX
                                        startAngle: -90
                                        sweepAngle: 360
                                    }
                                }
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: metricCol.barColor
                                    strokeWidth: 3.5
                                    capStyle: ShapePath.RoundCap
                                    PathAngleArc {
                                        centerX: ringShape.width / 2
                                        centerY: ringShape.height / 2
                                        radiusX: Math.max(4, ringShape.width / 2 - 3)
                                        radiusY: radiusX
                                        startAngle: -90
                                        sweepAngle: 360 * (metricCol.clampedValue / 100)
                                    }
                                }
                            }

                            Label {
                                anchors.centerIn: parent
                                text: metricCol.modelData.value >= 0
                                    ? qsTr("%1%").arg(metricCol.modelData.value) : qsTr("—")
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(6, Kirigami.Theme.smallFont.pointSize - 1)
                                font.weight: Font.DemiBold
                                textFormat: Text.PlainText
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    objectName: "clockDashboardTelemetryLabel-" + metricCol.modelData.key
                                    text: metricCol.modelData.label
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    font.weight: root.threeColumnLayout ? Font.DemiBold : Font.Normal
                                    color: root.threeColumnLayout ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Label {
                                    objectName: "clockDashboardTelemetryValue-" + metricCol.modelData.key
                                    text: metricCol.modelData.reading
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    font.weight: Font.DemiBold
                                    textFormat: Text.PlainText
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.max(4, Math.round(Kirigami.Units.smallSpacing * 1.1))
                                radius: height / 2
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                                Rectangle {
                                    objectName: "clockDashboardTelemetryBar-" + metricCol.modelData.key
                                    width: metricCol.modelData.value >= 0
                                        ? Math.max(0, Math.min(parent.width,
                                            parent.width * (metricCol.modelData.value / 100)))
                                        : 0
                                    height: parent.height
                                    radius: parent.radius
                                    color: metricCol.barColor
                                }
                            }

                            Label {
                                visible: root.threeColumnLayout
                                    && (metricCol.modelData.key === "ram" || metricCol.modelData.key === "disk")
                                    && metricCol.modelData.detail.length > 0
                                text: metricCol.modelData.detail
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }

            Item {
                visible: root.threeColumnLayout
                Layout.fillHeight: true
            }

            ColumnLayout {
                visible: root.threeColumnLayout
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing * 0.5
                spacing: 2

                Label {
                    visible: !!(root.telemetry && root.telemetry.loadAverageText)
                    text: root.telemetry && root.telemetry.loadAverageText
                        ? qsTr("Load avg: %1").arg(root.telemetry.loadAverageText) : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                Label {
                    visible: !!(root.hostInfo && root.hostInfo.uptimeText)
                    text: root.hostInfo && root.hostInfo.uptimeText
                        ? qsTr("Uptime: %1").arg(root.hostInfo.uptimeText) : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                Button {
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.smallSpacing * 0.5
                    PunchiPointerCursor {}
                    icon.name: "utilities-system-monitor"
                    text: qsTr("Open System Monitor")
                    onClicked: root.systemMonitorRequested()
                }
            }
        }

        PunchiTopBarWeatherCard {
            id: weatherCard
            Layout.column: root.threeColumnLayout ? 0 : (root.wideLayout ? 1 : 0)
            Layout.row: root.threeColumnLayout ? 0 : (root.wideLayout ? 1 : 2)
            Layout.fillWidth: true
            Layout.fillHeight: root.threeColumnLayout
            Layout.minimumWidth: root.threeColumnLayout ? Kirigami.Units.gridUnit * 10 : 0
            Layout.preferredWidth: root.threeColumnLayout
                ? Math.round(root.width * 0.28)
                : (root.wideLayout ? Math.round(root.width * 0.56) : root.width)
            Layout.alignment: root.threeColumnLayout ? Qt.AlignLeft : Qt.AlignTop
            verticalCompact: root.threeColumnLayout
            weather: root.weather
            plasmaWeatherAvailable: root.plasmaWeatherAvailable
            kweatherAvailable: root.kweatherAvailable
            hostActive: root.hostActive
            reducedMotion: root.reducedMotion
            pickerOpen: root.weatherPickerOpen
            onPickerToggleRequested: anchor => root.weatherPickerToggleRequested(anchor)
            onPlasmaWeatherRequested: root.plasmaWeatherRequested()
            onRegionalSettingsRequested: root.regionalSettingsRequested()
            onKweatherRequested: root.kweatherRequested()
            onUnitPreferenceChanged: unit => root.weatherUnitChanged(unit)
        }
    }
}
