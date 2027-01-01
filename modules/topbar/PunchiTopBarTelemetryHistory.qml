// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import "PunchiTelemetryCurve.js" as Curve
import org.kde.kirigami as Kirigami
import "../../components"

PunchiTopBarSection {
    id: root
    objectName: "clockPerfHistory"
    required property var samples
    required property var gauges
    required property string selectedMetric
    readonly property var metrics: ["cpu", "memory", "gpu"]
    readonly property int windowMs: 60000
    // Allow the slower 2.5 s standby cadence. Never bridge a suspended provider.
    readonly property int gapMs: 3500

    function pathFor(metric: string): string {
        return Curve.paths(root.samples, metric, plot.width, plot.height, root.windowMs, root.gapMs).stroke
    }

    readonly property var latest: root.samples.length ? root.samples[root.samples.length - 1] : null
    readonly property var inspected: {
        if (!pointer.hovered || plot.width <= 0)
            return null
        const age = root.windowMs * (1 - pointer.point.position.x / plot.width)
        let nearest = null
        let distance = root.gapMs / 2
        for (const s of root.samples) {
            const delta = Math.abs(age - s.age)
            if (delta < distance) {
                distance = delta
                nearest = s
            }
        }
        return nearest
    }
    readonly property string hoveredMetric: {
        if (!root.inspected || root.selectedMetric)
            return ""
        let closest = ""
        let distance = Kirigami.Units.smallSpacing * 2
        for (const key of root.metrics) {
            const value = root.inspected[key]
            if (!Number.isFinite(value) || value < 0 || !root.gauges[root.metrics.indexOf(key)].visible)
                continue
            const delta = Math.abs(plot.height * (1 - value / 100) - pointer.point.position.y)
            if (delta < distance) {
                closest = key
                distance = delta
            }
        }
        return closest
    }

    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: qsTr("Recent activity")
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Label {
            text: qsTr("Last 60 seconds")
            font: Kirigami.Theme.smallFont
        }
    }

    Item {
        id: plot
        objectName: "clockPerfPlot"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 4
        Layout.margins: Kirigami.Units.smallSpacing
        Layout.leftMargin: scaleMetrics.advanceWidth + Kirigami.Units.mediumSpacing
        TextMetrics {
            id: scaleMetrics
            font: Kirigami.Theme.smallFont
            text: "100%"
        }
        Repeater {
            model: 3
            Rectangle {
                required property int index
                width: plot.width
                height: 1
                y: Math.round(index * (plot.height - 1) / 2)
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
                Label {
                    anchors.right: parent.left
                    anchors.rightMargin: Kirigami.Units.mediumSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    text: (100 - parent.index * 50) + "%"
                    font: Kirigami.Theme.smallFont
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.75)
                }
            }
        }
        Repeater {
            model: root.metrics
            Shape {
                id: trace
                required property string modelData
                required property int index
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                readonly property var paths: Curve.paths(root.samples, modelData, width, height, root.windowMs, root.gapMs)
                readonly property color ink: root.gauges[index].accentColor
                visible: root.gauges[index].visible && (!root.selectedMetric || root.selectedMetric === modelData)
                opacity: root.hoveredMetric && root.hoveredMetric !== modelData ? 0.32 : 1
                // Make the first reading visible even before a segment exists.
                Rectangle {
                    readonly property var reading: root.inspected ?? root.latest
                    readonly property real value: reading?.[trace.modelData] ?? -1
                    visible: value >= 0
                    width: root.inspected ? 8 : 5
                    height: width
                    radius: width / 2
                    x: (reading ? plot.width * (1 - reading.age / root.windowMs) : 0) - radius
                    y: plot.height * (1 - value / 100) - radius
                    color: root.gauges[trace.index].accentColor
                    border.color: Kirigami.Theme.backgroundColor
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; x2: 0; y1: 0; y2: trace.height
                        GradientStop { position: 0; color: Qt.alpha(trace.ink, 0.18) }
                        GradientStop { position: 1; color: Qt.alpha(trace.ink, 0.015) }
                    }
                    PathSvg { path: trace.paths.fill }
                }
                ShapePath {
                    capStyle: ShapePath.RoundCap
                    strokeWidth: root.hoveredMetric === trace.modelData ? 3 : 2
                    strokeColor: root.gauges[trace.index].accentColor
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: trace.paths.stroke }
                }
            }
        }
        HoverHandler { id: pointer }
        Rectangle {
            visible: !!root.inspected
            width: 1
            height: plot.height
            x: root.inspected ? plot.width * (1 - root.inspected.age / root.windowMs) : 0
            color: Kirigami.Theme.textColor
        }
        // Keep the balloon above the plot and align its tail with the
        // inspected timestamp. A new reading must not restart the hover delay.
        Item {
            id: timeAnchor
            width: 1
            height: plot.height
            x: root.inspected ? plot.width * (1 - root.inspected.age / root.windowMs)
                              : Math.max(0, Math.min(plot.width, pointer.point.position.x))
            onXChanged: if (historyTip.visible) historyTip.reposition()
        }
        PunchiBalloonTooltip {
            id: historyTip
            objectName: "clockPerfHistoryTooltip"
            parent: timeAnchor
            targetItem: timeAnchor
            visible: plot.visible && pointer.hovered
            delay: Math.min(120, Kirigami.Units.toolTipDelay)
            textFormat: Text.PlainText
            readonly property string missing: qsTr("No data for this time. Hover over the curves to see the readings.")
            text: {
                if (!root.inspected)
                    return missing
                const readings = [qsTr("%1 s ago").arg(Math.round(root.inspected.age / 1000))]
                for (let i = 0; i < root.metrics.length; ++i) {
                    const key = root.metrics[i]
                    const value = root.inspected[key]
                    if (Number.isFinite(value) && value >= 0 && root.gauges[i].visible && (!root.selectedMetric || root.selectedMetric === key))
                        readings.push(qsTr("%1: %2%").arg(root.gauges[i].title).arg(Math.round(value)))
                }
                return readings.length > 1 ? readings.join("  ·  ") : missing
            }
        }
    }
}
