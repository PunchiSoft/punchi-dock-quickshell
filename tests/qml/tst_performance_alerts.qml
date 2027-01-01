// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import QtQuick.Controls
import "../../config"
import "../../config/PunchiPerformanceAlerts.js" as Alerts
import "../../modules/topbar"
import "../../modules/topbar/PunchiTelemetryCurve.js" as Curve
import "../../modules/settings"

TestCase {
    id: test
    name: "PerformanceAlerts"
    visible: true
    when: windowShown
    width: 700
    height: 560
    Component {
        id: preferences
        PunchiPerformanceAlertSettings {
            width: 640
            settings: PunchiShellSettings {}
        }
    }
    Component {
        id: performance
        PunchiTopBarClockPerformance {
            width: 680
            reducedMotion: true
            telemetry: QtObject {
                property bool available: true
                property var history: []
                property bool gpuAvailable: true
                property real cpuPercent: 100
                property real memoryPercent: 55
                property real gpuPercent: 100
                property real rootDiskPercent: 84
                property real rootDiskTotalGiB: 97
                property real rootDiskUsedGiB: 81
                property real cpuTemperatureC: 50
                property real gpuTemperatureC: 45
            }
        }
    }
    function test_thresholds() {
        verify(Alerts.valid({}))
        verify(!Alerts.valid({ cpuTemp: [70, 70, 95] }))
        verify(!Alerts.valid({ disk: [80, 90, 101] }))
        verify(!Alerts.valid({ memory: [50, "70", 90] }))
        const samples = [{ age: 2400, memory: 86 }, { age: 1200, memory: 87 }, { age: 0, memory: 86 }]
        compare(Alerts.severity(samples, "memory", {}), 2)
        compare(Alerts.severity(samples, "memory", {memory: false}), 0)
        compare(Alerts.severity(samples, "memory", {memory: [85, 90, 99]}), 1)
        compare(Alerts.severity(samples.slice(1), "memory", {}), 0)
        compare(Alerts.severity([{age: 4000, disk: 85}, {age: 0, disk: 85}], "disk", {}), 0)
        compare(Alerts.severity([{age: 1000, disk: 96}, {age: 0, disk: 94}], "disk", {}), 3)
        compare(Alerts.severity([{age: 1000, disk: 96}, {age: 0, disk: -1}], "disk", {}), 0)
    }
    function test_alertTooltipsUseIndividualLimits() {
        const page = createTemporaryObject(performance, test)
        page.telemetry.history = [2400, 1200, 0].map(age => ({
            age: age, cpu: 100, gpu: 100, cpuTemp: 86, gpuTemp: 94, disk: 84, memory: 81
        }))
        const disk = findChild(page, "clockPerfDiskGauge")
        const tip = findChild(page, "clockPerfDiskGaugeTooltip")
        verify(waitForRendering(page))
        mouseMove(disk, disk.width / 2, disk.height / 2)
        tryCompare(tip, "opened", true)
        compare(tip.text, "Attention · Disk /\n84% of space used. Alert threshold: 80%.\n16 GiB available.")
        verify(!disk.selectable)
        page.alertPreferences = {disk: [81, 90, 95]}
        verify(tip.text.includes("threshold: 81%"))
        page.telemetry.rootDiskTotalGiB = -1
        verify(!tip.text.includes("GiB"))
        page.alertPreferences = {disk: false}
        tryCompare(tip, "visible", false)
        const cpu = findChild(page, "clockPerfCpuGaugeTooltip")
        verify(cpu.text.includes("Warning · CPU\nTemperature: 86 °C. Alert threshold: 85 °C."))
        verify(cpu.text.endsWith("Click to show only this curve."))
        verify(findChild(page, "clockPerfGpuGaugeTooltip").text.includes("Critical · GPU\nTemperature: 94 °C. Alert threshold: 90 °C."))
        verify(findChild(page, "clockPerfMemoryGaugeTooltip").text.includes("81% of memory in use. Alert threshold: 75%."))
    }
    function test_highestSeverityAndRecovery() {
        const page = createTemporaryObject(performance, test)
        const disk = findChild(page, "clockPerfDiskGauge")
        const cpu = findChild(page, "clockPerfCpuGauge")
        const gpu = findChild(page, "clockPerfGpuGauge")
        const samples = [2400,1200,0].map(age => ({age: age, cpu: 100, gpu: 100, cpuTemp: 50, gpuTemp: 45, disk: 84, memory: 55}))
        page.telemetry.history = samples
        compare(page.alertState.highest, 1)
        compare(disk.severity, 1)
        compare(cpu.severity, 0)
        compare(gpu.severity, 0)
        page.telemetry.history = samples.map(s => Object.assign({}, s, {gpuTemp: 94}))
        compare(page.alertState.highest, 3)
        compare(gpu.severity, 3)
        verify(!page.alertState.shouldPulse)
        verify(page.alertState.summary.includes("GPU"))
        page.alertPreferences = {gpuTemp: false}
        compare(page.alertState.highest, 1)
        page.alertPreferences = {enabled: false}
        compare(page.alertState.highest, 0)
        compare(page.alertState.summary, "")
        page.alertPreferences = {}
        page.visible = false
        compare(page.alertState.highest, 0)
    }
    function test_pulseStopsWithReducedMotionOrHiddenPage() {
        const page = createTemporaryObject(performance, test, {reducedMotion: false})
        page.telemetry.history = [{age: 0, disk: 96}]
        const alerts = page.alertState
        compare(alerts.highest, 3)
        if (alerts.motion)
            tryVerify(() => alerts.pulse > 0)
        page.reducedMotion = true
        compare(alerts.shouldPulse, false)
        compare(alerts.pulse, 0)
        page.alertPreferences = {animate: false}
        page.reducedMotion = false
        compare(alerts.shouldPulse, false)
        compare(alerts.highest, 3)
        page.visible = false
        compare(alerts.pulse, 0)
    }
    function test_customizationAndRestore() {
        const ui = createTemporaryObject(preferences, test)
        const mode = findChild(ui, "performanceAlertMode")
        mode.activated(1)
        const limit = findChild(ui, "performanceAlertLimit-0")
        verify(limit instanceof Slider)
        compare(limit.value, 75)
        compare(limit.stepSize, 1)
        compare(limit.to, 120)
        compare(limit.to, findChild(ui, "performanceAlertLimit-2").to)
        compare(findChild(ui, "performanceAlertLimit-0Value").text, "75 °C")
        limit.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Left)
        keyClick(Qt.Key_Left)
        compare(ui.settings.topBarPerformanceAlerts.cpuTemp, [73,85,95])
        keyClick(Qt.Key_End)
        compare(limit.value, 84)
        compare(ui.settings.topBarPerformanceAlerts.cpuTemp, [84,85,95])
        keyClick(Qt.Key_End)
        compare(limit.value, 84)
        findChild(ui, "performanceAlertLimit-0ResetButton").click()
        compare(limit.value, 75)
        keyClick(Qt.Key_Left)
        keyClick(Qt.Key_Left)
        const saved = JSON.parse(JSON.stringify(ui.settings.snapshot()))
        mode.activated(2)
        compare(ui.settings.topBarPerformanceAlerts.cpuTemp, false)
        verify(ui.settings.restore(saved))
        compare(ui.settings.topBarPerformanceAlerts.cpuTemp, [73,85,95])
        mode.activated(0)
        compare(ui.settings.topBarPerformanceAlerts.cpuTemp, undefined)
        compare(limit.value, 75)
    }
    function test_sliderPointerAndSensorIsolation() {
        const ui = createTemporaryObject(preferences, test)
        const mode = findChild(ui, "performanceAlertMode")
        const sensor = findChild(ui, "performanceAlertSensor")
        sensor.currentIndex = 3
        mode.activated(1)
        const limit = findChild(ui, "performanceAlertLimit-0")
        verify(waitForRendering(ui))
        compare(limit.to, 100)
        for (let i = 0; i < 3; ++i) {
            const name = "performanceAlertLimit-" + i
            const min = findChild(ui, name + "MinimumMarker")
            const max = findChild(ui, name + "MaximumMarker")
            const rec = findChild(ui, name + "RecommendedMarker")
            verify(min.visible && rec.visible && max.visible)
            fuzzyCompare((rec.x - min.x) / (max.x - min.x), [0.8, 0.9, 0.95][i], 0.005)
            const caption = findChild(ui, name + "NearMinimumLabel")
            const maximum = findChild(ui, name + "MaximumLabel")
            verify(caption.x + caption.width <= maximum.x || caption.y >= maximum.height)
            verify(findChild(ui, name + "GuideMarker-0").visible)
            verify(findChild(ui, name + "GuideMarker-1").visible)
        }
        mouseClick(limit, limit.width - 2, limit.height / 2)
        compare(ui.settings.topBarPerformanceAlerts.disk, [89,90,95])
        compare(limit.value, 89)
        mouseClick(limit, limit.width / 2, limit.height / 2)
        compare(ui.settings.topBarPerformanceAlerts.disk, [50,90,95])
        sensor.currentIndex = 0
        compare(mode.currentIndex, 0)
        compare(limit.value, 75)
        verify(!limit.enabled)
        sensor.currentIndex = 3
        compare(mode.currentIndex, 1)
        compare(limit.value, 50)
        compare(findChild(ui, "performanceAlertLimit-0Value").text, "50 %")
        mouseClick(findChild(ui, "performanceAlertLimit-0NearMinimumLabel"))
        compare(limit.value, 80)
    }
    function test_curveAndFillBreakAtGaps() {
        const samples = [10, 90, 10, -1, 50, 60].map((v,i) => ({age: (5-i)*1200, cpu: v}))
        const paths = Curve.paths(samples, "cpu", 600, 100, 60000, 3500)
        compare(paths.stroke.split("M").length, 3)
        compare(paths.stroke.split("C").length, 3)
        compare(paths.fill.split("Z").length, 3)
        verify(!paths.stroke.includes("NaN"))
        const empty = Curve.paths([], "cpu", 600, 100, 60000, 3500)
        compare(empty.stroke, "")
        compare(empty.fill, "")
    }
}
