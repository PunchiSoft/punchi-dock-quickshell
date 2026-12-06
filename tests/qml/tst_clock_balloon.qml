// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../modules/topbar"

TestCase {
    id: test
    name: "ClockBalloon"
    visible: true
    when: windowShown
    width: 1280
    height: 800

    Component {
        id: triggerComponent
        PunchiTopBarClockTrigger {
            text: "21:46 · Sat 5 Dec"
        }
    }

    Component {
        id: telemetryComponent
        QtObject {
            property bool available: true
            property real cpuPercent: 34.0
            property real cpuTemperatureC: 58.0
            property real memoryPercent: 62.0
            property real memoryUsedGiB: 9.8
            property real memoryTotalGiB: 15.8
            property real rootDiskPercent: 48.0
            property real rootDiskUsedGiB: 120.0
            property real rootDiskTotalGiB: 250.0
            property bool gpuAvailable: false
            property real gpuPercent: -1
            property real gpuTemperatureC: -1
            property string loadAverageText: "1.12 · 0.98 · 0.85"
            function refresh(): void {}
        }
    }

    Component {
        id: desktopsComponent
        QtObject {
            property bool available: true
            property bool busy: false
            property string currentDesktopId: "d1"
            property int desktopRows: 1
            property var desktops: [
                { id: "d1", position: 0, name: "Main", current: true },
                { id: "d2", position: 1, name: "Code", current: false }
            ]
            readonly property int desktopCount: desktops.length
            property var actions: []
            function switchDesktop(id: string): bool {
                actions.push("switch:" + id)
                currentDesktopId = id
                return true
            }
            function createDesktop(name: string): bool {
                actions.push("create:" + name)
                desktops = desktops.concat([{ id: "d3", position: 2, name: "Work", current: false }])
                return true
            }
            function removeDesktop(id: string): bool {
                actions.push("remove:" + id)
                desktops = desktops.filter(d => d.id !== id)
                return true
            }
        }
    }

    Component {
        id: balloonComponent
        PunchiTopBarClockBalloon {
            width: 540
            height: implicitHeight
            reducedMotion: true
            now: new Date(2026, 11, 5, 21, 46)
            hostInfo: QtObject {
                property string name: "Fedora Linux 45"
                property string logo: "fedora-logo-icon"
                property string sessionName: "plasma · wayland"
                property string uptimeText: "up 1h 23m"
                function refreshUptime(): void {}
            }
        }
    }

    Component {
        id: topBarComponent
        PunchiTopBarView {
            width: 1280
            height: 800
            reducedMotion: true
            now: new Date(2026, 11, 5, 21, 46)
        }
    }

    Component {
        id: mediaComponent
        QtObject {
            property bool available: true
            property bool playing: true
            property string title: "Last Resort"
            property string artist: "Papa Roach"
            property string playerName: "Spotify"
            property string statusText: "Playing"
            property string artwork: ""
            property bool canPlayPause: true
            property bool canPrevious: true
            property bool canNext: true
            property var dispatched: []
            function dispatch(action: string): void { dispatched.push(action) }
        }
    }

    Component {
        id: trayMockComponent
        QtObject {
            property bool available: true
            property var items: [{
                id: "s1",
                itemId: "steam",
                title: "Steam",
                iconSource: "steam",
                hasMenu: true,
                itemIsMenu: false
            }, {
                id: "s2",
                itemId: "chatgpt",
                title: "ChatGPT",
                // Valid 1x1 PNG data URI simulating SNI IconPixmap payload.
                iconSource: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
                hasMenu: true,
                itemIsMenu: false
            }]
            property var menuItems: []
            property string menuItemId: ""
            property var calls: []
            function activate(id: string, x: real, y: real): bool {
                calls.push("activate:" + id)
                return true
            }
            function secondaryActivate(id: string, x: real, y: real): bool { return true }
            function requestMenu(id: string): bool {
                calls.push("menu:" + id)
                return true
            }
            function triggerMenuItem(id: string, c: int): bool { return true }
        }
    }

    Component {
        id: trayControlsComponent
        QtObject {
            property var tray: null
            property var media: null
            property var network: null
            property var bluetooth: null
            property var brightness: null
            property var keyboardBrightness: null
            property var nightLight: null
            property var dnd: null
            property var audio: null
            property var storage: null
            property var energy: null
            property var clipboard: null
            property var themeMode: null
        }
    }

    function test_clockTriggerStandbyPillsAndChromeWidth(): void {
        const trigger = createTemporaryObject(triggerComponent, test)
        verify(trigger !== null)
        verify(waitForRendering(trigger))

        const cpuPill = findChild(trigger, "topBarClockCpuPill")
        const mediaPill = findChild(trigger, "topBarClockMediaPill")
        verify(cpuPill !== null && mediaPill !== null)
        verify(!cpuPill.visible)
        verify(!mediaPill.visible)
        compare(trigger.standbyChromeWidth, 0)

        const baseWidth = trigger.implicitWidth
        trigger.showCpuPill = true
        trigger.cpuPercent = 37
        trigger.showMediaPill = true
        trigger.mediaAvailable = true
        trigger.mediaPlaying = true
        verify(waitForRendering(trigger))
        verify(cpuPill.visible)
        verify(mediaPill.visible)
        verify(trigger.standbyChromeWidth > 0)
        verify(trigger.implicitWidth > baseWidth)

        // Plain mode hides standby pills.
        trigger.recessed = false
        verify(!cpuPill.visible)
        verify(!mediaPill.visible)
        compare(trigger.standbyChromeWidth, 0)
    }

    function test_balloonTabsDashboardHostCalendarAndMpris(): void {
        const media = createTemporaryObject(mediaComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, { media: media })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const tabBar = findChild(balloon, "clockBalloonTabBar")
        const dashTab = findChild(balloon, "clockDashboardTab")
        const perfTab = findChild(balloon, "clockPerformanceTab")
        const mediaTab = findChild(balloon, "clockMediaTab")
        const deskTab = findChild(balloon, "clockDesktopsTab")
        verify(tabBar !== null && tabBar.height >= 24)
        verify(dashTab !== null && dashTab.visible)
        verify(!perfTab.visible && !mediaTab.visible && !deskTab.visible)

        compare(findChild(balloon, "clockDashboardDistroName").text, "Fedora Linux 45")
        compare(findChild(balloon, "clockDashboardHostMeta").text, "plasma · wayland · up 1h 23m")
        compare(findChild(balloon, "clockDashboardMediaTitle").text, "Last Resort")
        compare(findChild(balloon, "clockDashboardMediaSubtitle").text, "Papa Roach")

        // Mini MPRIS transport dispatches through the shared media control facade.
        mouseClick(findChild(balloon, "clockDashboardMediaPlayPause"))
        mouseClick(findChild(balloon, "clockDashboardMediaNext"))
        mouseClick(findChild(balloon, "clockDashboardMediaPrevious"))
        compare(media.dispatched, ["play-pause", "next", "previous"])

        // System monitor launcher signal.
        let monCount = 0
        balloon.systemMonitorRequested.connect(() => { monCount++ })
        mouseClick(findChild(balloon, "clockDashboardMonitorButton"))
        compare(monCount, 1)

        // Calendar navigation inside Dashboard preserves month navigation.
        const cal = findChild(balloon, "topBarCalendar")
        verify(cal !== null && cal.visible)
        compare(cal.displayedMonth, 11)
        mouseClick(findChild(cal, "topBarCalendarPrevious"))
        compare(cal.displayedMonth, 10)
        mouseClick(findChild(cal, "topBarCalendarToday"))
        compare(cal.displayedMonth, 11)

        // Tab buttons and Dashboard quick links switch tabs cleanly.
        mouseClick(findChild(balloon, "clockDashboardOpenPerformance"))
        verify(waitForRendering(balloon))
        compare(balloon.currentTab, 1)
        verify(perfTab.visible && !dashTab.visible)

        mouseClick(findChild(balloon, "clockBalloonTab-media"))
        verify(waitForRendering(balloon))
        compare(balloon.currentTab, 2)
        verify(mediaTab.visible)

        mouseClick(findChild(balloon, "clockBalloonTab-desktops"))
        verify(waitForRendering(balloon))
        compare(balloon.currentTab, 3)
        verify(deskTab.visible)

        mouseClick(findChild(balloon, "clockBalloonTab-dashboard"))
        verify(waitForRendering(balloon))
        compare(balloon.currentTab, 0)
        verify(dashTab.visible)
    }

    function test_performanceTabGaugesAndUnavailableGpuFallback(): void {
        const telemetry = createTemporaryObject(telemetryComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, { telemetry: telemetry })
        verify(balloon !== null)
        mouseClick(findChild(balloon, "clockBalloonTab-performance"))
        verify(waitForRendering(balloon))

        const perfTab = findChild(balloon, "clockPerformanceTab")
        verify(perfTab !== null && perfTab.visible)
        const cpuGauge = findChild(perfTab, "clockPerfCpuGauge")
        const memGauge = findChild(perfTab, "clockPerfMemoryGauge")
        const thirdGauge = findChild(perfTab, "clockPerfThirdGauge")
        verify(cpuGauge !== null && memGauge !== null && thirdGauge !== null)
        compare(Math.round(cpuGauge.animatedValue), 34)
        compare(Math.round(memGauge.animatedValue), 62)
        compare(thirdGauge.title, "Disk /")
        compare(Math.round(thirdGauge.animatedValue), 48)
        compare(findChild(perfTab, "clockPerfLoadAverage").text, "1.12 · 0.98 · 0.85")
        compare(findChild(perfTab, "clockPerfGpuStatus").text, "Unavailable")

        // When GPU telemetry becomes available, third gauge switches to GPU.
        telemetry.gpuAvailable = true
        telemetry.gpuPercent = 71
        telemetry.gpuTemperatureC = 64
        verify(waitForRendering(perfTab))
        compare(thirdGauge.title, "GPU")
        compare(Math.round(thirdGauge.animatedValue), 71)
        compare(findChild(perfTab, "clockPerfGpuStatus").text, "71% · 64 °C")

        let monCalls = 0
        balloon.systemMonitorRequested.connect(() => { monCalls++ })
        mouseClick(findChild(perfTab, "clockPerfSystemMonitor"))
        compare(monCalls, 1)
    }

    function test_desktopsTabAndDashboardSwitcher(): void {
        const desktops = createTemporaryObject(desktopsComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, { desktops: desktops })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        // Dashboard 2x2 desktop tile switches active desktop and keeps screen aspect ratio.
        const dashTile2 = findChild(balloon, "clockDashboardDesktopTile-d2")
        verify(dashTile2 !== null && dashTile2.visible)
        verify(dashTile2.width > dashTile2.height)
        verify(dashTile2.height >= Math.round(dashTile2.width / 2.4) - 4)
        mouseClick(dashTile2)
        compare(desktops.currentDesktopId, "d2")

        // Desktops tab switches, creates, removes desktops and sizes tiles proportionally.
        mouseClick(findChild(balloon, "clockBalloonTab-desktops"))
        verify(waitForRendering(balloon))
        const deskTab = findChild(balloon, "clockDesktopsTab")
        verify(deskTab !== null && deskTab.visible)
        compare(findChild(deskTab, "clockDesktopsHeading").text, "Virtual desktops (2)")
        const deskTile1 = findChild(deskTab, "clockDesktopsTile-d1")
        verify(deskTile1 !== null && deskTile1.visible)
        verify(deskTile1.width > deskTile1.height)
        verify(deskTile1.height >= Math.round(deskTile1.width / deskTab.screenAspectRatio) - 4)

        mouseClick(findChild(deskTab, "clockDesktopsTile-d1"))
        compare(desktops.currentDesktopId, "d1")
        mouseClick(findChild(deskTab, "clockDesktopsAddButton"))
        compare(desktops.desktopCount, 3)
        verify(waitForRendering(deskTab))
        mouseClick(findChild(deskTab, "clockDesktopsRemove-d3"))
        compare(desktops.desktopCount, 2)
    }

    function test_mediaTabControlsAndRealSpectrumGate(): void {
        const media = createTemporaryObject(mediaComponent, test)
        const spectrum = Qt.createQmlObject(
            "import QtQuick; QtObject { property bool available: true; property bool active: true; property var levels: [0.2, 0.6, 0.9, 0.4] }",
            test)
        const balloon = createTemporaryObject(balloonComponent, test, { media: media, spectrum: spectrum })
        verify(balloon !== null)
        mouseClick(findChild(balloon, "clockBalloonTab-media"))
        verify(waitForRendering(balloon))

        const mediaTab = findChild(balloon, "clockMediaTab")
        verify(mediaTab !== null && mediaTab.visible)
        compare(findChild(mediaTab, "clockMediaTitle").text, "Last Resort")
        const bars = findChild(mediaTab, "clockMediaSpectrumBars")
        verify(bars !== null && bars.visible)
        compare(mediaTab.multicolorSpectrum, true)
        const bar0 = findChild(mediaTab, "clockMediaSpectrumBar-0")
        const bar3 = findChild(mediaTab, "clockMediaSpectrumBar-3")
        verify(bar0 !== null && bar3 !== null)
        verify(!Qt.colorEqual(bar0.color, bar3.color))

        mediaTab.multicolorSpectrum = false
        verify(Qt.colorEqual(bar0.color, bar3.color))
        mediaTab.multicolorSpectrum = true

        // When playback stops, the spectrum visualizer hides cleanly.
        media.playing = false
        verify(!bars.visible)

        mouseClick(findChild(mediaTab, "clockMediaNext"))
        compare(media.dispatched, ["next"])
    }

    function test_optInThirdPartyTrayStripStaysHiddenWhenDisabledAndActivatesWhenEnabled(): void {
        const tray = createTemporaryObject(trayMockComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        verify(tray !== null && controls !== null)
        const view = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: false })
        verify(view !== null)
        verify(waitForRendering(view))

        const strip = findChild(view, "topBarThirdPartyTrayStrip")
        verify(strip !== null && !strip.visible)

        view.trayEnabled = true
        verify(waitForRendering(view))
        verify(strip.visible)
        const steamBtn = findChild(view, "topBarTrayItem-steam")
        verify(steamBtn !== null && steamBtn.visible)
        const chatBtn = findChild(view, "topBarTrayItem-chatgpt")
        verify(chatBtn !== null && chatBtn.visible)
        const pixmapImg = findChild(chatBtn, "topBarTrayPixmapImage")
        verify(pixmapImg !== null)
        tryVerify(() => pixmapImg.status === Image.Ready && pixmapImg.visible)
        mouseClick(steamBtn)
        compare(tray.calls, ["activate:s1"])
    }

    function test_topBarClockAlignmentAndPopupModes(): void {
        const view = createTemporaryObject(topBarComponent, test)
        verify(view !== null)
        verify(waitForRendering(view))

        const clock = findChild(view, "topBarClock")
        const quick = findChild(view, "topBarQuickControls")
        verify(clock !== null && quick !== null)

        // Default alignment is centered to the left of Quick controls.
        compare(view.clockAlignment, "center")
        compare(view.clockPopupMode, "balloon")
        const centerPos = clock.mapToItem(view, 0, 0).x
        const quickPos = quick.mapToItem(view, 0, 0).x
        verify(centerPos + clock.width < quickPos)

        // Opening default balloon mounts topBarClockBalloon.
        mouseClick(clock)
        const popup = findChild(view, "topBarCalendarPopup")
        tryCompare(popup, "visible", true)
        verify(findChild(view, "topBarClockBalloon") !== null)
        keyClick(Qt.Key_Escape)
        tryCompare(popup, "visible", false)

        // Switching to classic right alignment & calendar-only mode.
        view.clockAlignment = "right"
        view.clockPopupMode = "calendar"
        verify(waitForRendering(view))
        const rightPos = clock.mapToItem(view, 0, 0).x
        const rightQuickPos = quick.mapToItem(view, 0, 0).x
        verify(rightPos > rightQuickPos)

        mouseClick(clock)
        tryCompare(popup, "visible", true)
        compare(findChild(view, "topBarClockBalloon"), null)
        verify(findChild(view, "topBarCalendar") !== null)
    }
}
