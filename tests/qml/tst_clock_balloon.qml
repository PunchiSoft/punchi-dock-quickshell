// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtTest
import org.kde.kirigami as Kirigami
import "../../modules/topbar"
import "../../services"

TestCase {
    id: test
    name: "ClockBalloon"
    visible: true
    when: windowShown
    width: 1280
    height: 800

    Component {
        id: signalSpyComponent
        SignalSpy {}
    }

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
            property var history: []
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
            property string gpuVendor: ""
            property string gpuName: ""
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
        id: energyComponent
        QtObject {
            property bool powerProfilesAvailable: true
            property bool profilePending: false
            property string profileError: ""
            property bool tlpInstalled: false
            property string performanceInhibitedReason: ""
            property string performanceDegradedReason: ""
            property string activeProfile: "balanced"
            property var profiles: [
                { id: "power-saver", known: true, label: "Power Save", inhibited: false },
                { id: "balanced", known: true, label: "Balanced", inhibited: false },
                { id: "performance", known: true, label: "Performance", inhibited: false }
            ]
            property var requestedProfiles: []
            function setProfile(id: string): bool {
                requestedProfiles.push(id)
                activeProfile = id
                return true
            }
        }
    }

    Component {
        id: weatherComponent
        QtObject {
            property bool configured: false
            property string cityName: ""
            property string unitMode: "system"
            property string unitSymbol: "°C"
            property bool searching: false
            property var searchResults: []
            property string searchError: ""
            property bool loadingForecast: false
            property string forecastError: ""
            property bool hasForecast: false
            property int temperature: 0
            property int highTemp: 0
            property int lowTemp: 0
            property string iconName: "weather-none-available"
            property string conditionKey: "unknown"
            property string conditionLabel: ""
            property var dailyForecast: []
            property var searchCalls: []
            property int refreshCalls: 0
            function searchLocations(query: string): void {
                searchCalls.push(query)
                searchResults = [{
                    name: "Los Ángeles",
                    admin1: "Biobío",
                    country: "Chile",
                    displayName: "Los Ángeles, Biobío",
                    latitude: -37.4697,
                    longitude: -72.3537
                }]
            }
            function clearSearch(): void { searchResults = [] }
            function selectLocation(entry: var): void {
                configured = true
                cityName = entry.displayName
                searchResults = []
                hasForecast = true
                temperature = 19
                highTemp = 23
                lowTemp = 11
                iconName = "weather-few-clouds"
                conditionLabel = "Partly cloudy"
                dailyForecast = [
                    { dayLabel: "Mon", iconName: "weather-clear", conditionLabel: "Clear sky", highTemp: 25, lowTemp: 10 },
                    { dayLabel: "Tue", iconName: "weather-few-clouds", conditionLabel: "Partly cloudy", highTemp: 22, lowTemp: 11 },
                    { dayLabel: "Wed", iconName: "weather-showers", conditionLabel: "Rain", highTemp: 17, lowTemp: 9 }
                ]
            }
            function clearLocation(): void {
                configured = false
                cityName = ""
                hasForecast = false
                dailyForecast = []
            }
            function refresh(force: bool): void { refreshCalls++ }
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
                property string sessionSummary: "KDE Plasma 6.8.4 · Wayland"
                property string kernelVersion: "7.3.6-300.fc45"
                property string hostName: "fedora-laptop"
                property string compositorLabel: "KWin · Qt 6.11"
                property string shellLabel: "Quickshell"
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
            property string album: "Infest"
            property string playerName: "Spotify"
            property string playerIconName: "spotify"
            property int playerCount: 2
            property int activePlayerIndex: 0
            property bool canOpenApp: true
            property bool shuffleSupported: true
            property bool shuffle: false
            property bool loopSupported: true
            property string loopState: "none"
            property bool positionSupported: true
            property real position: 60
            property real length: 180
            property bool canSeek: true
            property string statusText: "Playing"
            property string artwork: ""
            property bool canPlayPause: true
            property bool canPrevious: true
            property bool canNext: true
            property var dispatched: []
            function dispatch(action: string): void { dispatched.push(action) }
            function cyclePlayer(): void {
                activePlayerIndex = (activePlayerIndex + 1) % playerCount
                playerName = activePlayerIndex === 1 ? "Firefox" : "Spotify"
                dispatched.push("cyclePlayer")
            }
            function raisePlayer(): bool { dispatched.push("raisePlayer"); return true }
            function toggleShuffle(): bool { shuffle = !shuffle; dispatched.push("shuffle:" + shuffle); return true }
            function cycleLoopState(): bool {
                loopState = loopState === "none" ? "playlist" : (loopState === "playlist" ? "track" : "none")
                dispatched.push("loop:" + loopState)
                return true
            }
            function seekTo(): bool { return true }
        }
    }

    Component {
        id: trayMockComponent
        QtObject {
            property bool available: true
            property ListModel items: ListModel {
                ListElement {
                    itemKey: "s1"; itemId: "steam"; title: "Steam"
                    toolTipText: "Steam"; toolTipTitle: ""; overlayIconSource: ""
                    iconSource: "steam"; hasMenu: true; itemIsMenu: false
                }
                ListElement {
                    itemKey: "s2"; itemId: "chatgpt"; title: "ChatGPT"
                    toolTipText: "ChatGPT"; toolTipTitle: ""; overlayIconSource: ""
                    iconSource: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
                    hasMenu: true; itemIsMenu: false
                }
                ListElement {
                    itemKey: "s3"; itemId: "nomenu"; title: "NoMenuApp"
                    toolTipText: "Time recorded: 00:01"; toolTipTitle: "Recording"; overlayIconSource: ""
                    iconSource: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGPYoqHxHwAEnAIEnCmtCQAAAABJRU5ErkJggg=="
                    hasMenu: false; itemIsMenu: false
                }
            }
            readonly property string nextRecordingIcon: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGN47e39HwAGJwKBcxh4DQAAAABJRU5ErkJggg=="
            function updateRecordingIcon(): void {
                items.setProperty(2, "iconSource", nextRecordingIcon)
            }
            signal menuRequestFinished(string key, int requestId, bool opened)
            property bool deferMenu: false
            property string pendingMenu: ""
            property int pendingRequestId: 0
            property int menuRequestCounter: 0
            property bool emptyMenu: false
            property var menuItems: []
            property string menuItemId: ""
            property int menuSerial: 0
            property var calls: []
            function activate(id: string, x: real, y: real): bool {
                calls.push("activate:" + id)
                return true
            }
            function secondaryActivate(id: string, x: real, y: real): bool {
                calls.push("secondary:" + id)
                return true
            }
            function contextMenu(id: string, x: real, y: real): bool {
                calls.push("contextMenu:" + id)
                return true
            }
            function scroll(id: string, delta: int, horizontal: bool): bool {
                calls.push("scroll:" + id + ":" + delta + ":" + horizontal)
                return true
            }
            function nextMenuRequestId(): int { return ++menuRequestCounter }
            function requestMenu(id: string, requestId: int): bool {
                calls.push("menu:" + id)
                if (pendingRequestId !== 0)
                    menuRequestFinished(pendingMenu, pendingRequestId, false)
                pendingMenu = id
                pendingRequestId = requestId
                if (!deferMenu)
                    finishMenu()
                return true
            }
            function finishMenu(): void {
                const key = pendingMenu
                const requestId = pendingRequestId
                pendingMenu = ""
                pendingRequestId = 0
                if (key.length === 0)
                    return
                if (emptyMenu) {
                    menuRequestFinished(key, requestId, false)
                    return
                }
                menuItemId = key
                menuItems = [
                    { id: 101, separator: false, label: "Recent", enabled: false, hasSubmenu: false, children: [] },
                    { id: 102, separator: false, label: "Chat 1", enabled: true, hasSubmenu: false, children: [] },
                    {
                        id: 115,
                        separator: false,
                        label: "More",
                        enabled: true,
                        hasSubmenu: true,
                        children: [
                            { id: 105, separator: false, label: "Older Chat", enabled: true, hasSubmenu: false, children: [] }
                        ]
                    },
                    { id: 116, separator: true, label: "", enabled: false, hasSubmenu: false, children: [] },
                    { id: 117, separator: false, label: "New Chat", enabled: true, hasSubmenu: false, children: [] },
                    { id: 118, separator: true, label: "", enabled: false, hasSubmenu: false, children: [] },
                    { id: 119, separator: false, label: "Open ChatGPT", enabled: true, hasSubmenu: false, children: [] },
                    { id: 120, separator: true, label: "", enabled: false, hasSubmenu: false, children: [] },
                    { id: 121, separator: false, label: "Quit", enabled: true, hasSubmenu: false, children: [] }
                ]
                menuSerial += 1
                menuRequestFinished(key, requestId, true)
            }
            function requestSubmenu(id: string, menuId: int): bool {
                calls.push("submenu:" + id + ":" + menuId)
                return true
            }
            function triggerMenuItem(id: string, c: int): bool {
                calls.push("trigger:" + id + ":" + c)
                return true
            }
            function closeMenu(id: string, requestId: int): void {
                calls.push("close:" + id)
                if (menuItemId === id) {
                    menuItemId = ""
                    menuItems = []
                }
            }
            function cancelPendingMenu(requestId: int): void {
                if (pendingRequestId === requestId) {
                    pendingMenu = ""
                    pendingRequestId = 0
                }
            }
        }
    }

    Component {
        id: trayControlsComponent
        QtObject {
            property var tray: null
            property var desktopPeek: null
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

        // CPU standby pill keeps a fixed width across 1-, 2-, and 3-digit percentages (0%..100%).
        const stableCpuWidth = cpuPill.implicitWidth
        const stableTriggerWidth = trigger.implicitWidth
        for (const pct of [0, 4, 9, 37, 88, 100]) {
            trigger.cpuPercent = pct
            verify(waitForRendering(trigger))
            compare(cpuPill.implicitWidth, stableCpuWidth)
            compare(trigger.implicitWidth, stableTriggerWidth)
        }

        // Plain mode hides standby pills.
        trigger.recessed = false
        verify(!cpuPill.visible)
        verify(!mediaPill.visible)
        compare(trigger.standbyChromeWidth, 0)

        // Adaptive vertical margin keeps recessed capsule inside bar interior across heights.
        trigger.recessed = true
        trigger.showCpuPill = true
        trigger.showMediaPill = true
        for (const barInterior of [24, 36, 52, 84]) {
            trigger.availableBarHeight = barInterior
            verify(waitForRendering(trigger))
            verify(trigger.implicitHeight <= barInterior - 6)
        }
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
        compare(findChild(balloon, "clockDashboardHostMeta").text, "KDE Plasma 6.8.4 · Wayland")
        compare(findChild(balloon, "clockDashboardHostValue-kernel").text, "7.3.6-300.fc45")
        compare(findChild(balloon, "clockDashboardHostValue-host").text, "fedora-laptop")
        compare(findChild(balloon, "clockDashboardHostValue-compositor").text, "KWin · Qt 6.11")
        compare(findChild(balloon, "clockDashboardHostValue-shell").text, "Quickshell")
        compare(findChild(balloon, "clockDashboardMediaCard"), null)
        const hostCard = findChild(balloon, "clockDashboardHostCard")
        const hostGrid = findChild(balloon, "clockDashboardHostGrid")
        const calCard = findChild(balloon, "clockDashboardCalendarCard")
        verify(hostCard !== null && hostGrid !== null && calCard !== null)
        compare(hostGrid.columns, 4)
        verify(hostCard.width > calCard.width)
        verify(hostCard.mapToItem(balloon, 0, hostCard.height).y <= calCard.mapToItem(balloon, 0, 0).y)

        // System monitor launcher signal.
        let monCount = 0
        balloon.systemMonitorRequested.connect(() => { monCount++ })
        mouseClick(findChild(balloon, "clockDashboardMonitorButton"))
        compare(monCount, 1)

        // Calendar navigation inside Dashboard preserves month navigation and shows ISO week numbers.
        const cal = findChild(balloon, "topBarCalendar")
        verify(cal !== null && cal.visible)
        verify(findChild(cal, "topBarCalendarWeekdayStrip") !== null)
        verify(findChild(cal, "topBarCalendarWeekHeader") !== null)
        verify(findChild(cal, "topBarCalendarWeekColumn") !== null)
        compare(findChild(cal, "topBarCalendarWeekNumber-0").text, "49")
        compare(findChild(cal, "topBarCalendarWeekNumber-4").text, "53")
        compare(findChild(cal, "topBarCalendarWeekNumber-5").text, "1")
        compare(cal.displayedMonth, 11)
        mouseClick(findChild(cal, "topBarCalendarPrevious"))
        compare(cal.displayedMonth, 10)
        mouseClick(findChild(cal, "topBarCalendarToday"))
        compare(cal.displayedMonth, 11)

        // Holiday styling: regular holidays use negativeTextColor, while today+holiday
        // keeps highlightedTextColor with a red border ring and tooltip text.
        const todayIso = cal.isoDate(cal.now)
        cal.holidays = ({
            "2026-12-08": ["Inmaculada Concepción"],
            [todayIso]: ["Navidad"]
        })
        let foundDec8 = false
        let foundToday = false
        for (let i = 0; i < 42; ++i) {
            const cell = findChild(cal, "topBarCalendarDay-" + i)
            if (!cell) continue
            const cellIso = cal.isoDate(cell.cellDate)
            if (cellIso === "2026-12-08") {
                foundDec8 = true
                verify(cell.isHoliday)
                compare(findChild(cal, "topBarCalendarDayLabel-" + i).color,
                    Kirigami.Theme.negativeTextColor)
                compare(cell.holidayText, "Inmaculada Concepción")
                compare(cell.Accessible.description, "Inmaculada Concepción")
            } else if (cellIso === todayIso) {
                foundToday = true
                verify(cell.today && cell.isHoliday)
                const ring = findChild(cal, "topBarCalendarDayRing-" + i)
                compare(ring.border.width, 2)
                compare(ring.border.color, Kirigami.Theme.negativeTextColor)
                compare(findChild(cal, "topBarCalendarDayLabel-" + i).color,
                    Kirigami.Theme.highlightedTextColor)
                compare(cell.holidayText, "Navidad")
                compare(cell.Accessible.description, "Navidad")
            }
        }
        verify(foundDec8 && foundToday)
        cal.holidays = ({})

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

    function test_performanceTooltipsFollowSamplesAndExplainSelection(): void {
        const telemetry = createTemporaryObject(telemetryComponent, test, { history: [
            { age: 30000, cpu: 20, memory: 50, gpu: -1 },
            { age: 0, cpu: 35, memory: 60, gpu: -1 }
        ] })
        const balloon = createTemporaryObject(balloonComponent, test, { telemetry: telemetry })
        verify(waitForRendering(balloon))
        balloon.currentTab = 1
        const cpu = findChild(balloon, "clockPerfCpuGauge")
        const gaugeTip = findChild(cpu, "clockPerfCpuGaugeTooltip")
        const plot = findChild(balloon, "clockPerfPlot")
        const tip = findChild(plot, "clockPerfHistoryTooltip")
        verify(waitForRendering(plot))
        mouseMove(cpu, cpu.width / 2, cpu.height / 2)
        tryCompare(gaugeTip, "opened", true)
        compare(gaugeTip.text, "Click to show only this curve.")
        mouseClick(cpu)
        tryCompare(gaugeTip, "text", "Click to show all curves again.")
        mouseMove(plot, 1, plot.height / 2)
        tryCompare(gaugeTip, "visible", false)
        tryCompare(tip, "opened", true)
        compare(tip.text, "No data for this time. Hover over the curves to see the readings.")
        mouseMove(plot, plot.width / 2, plot.height / 2)
        tryVerify(() => tip.text.includes("CPU: 20%") && tip.text.includes("30 s ago"))
        verify(!tip.text.includes("RAM"))
        const oldX = tip.targetItem.x
        mouseMove(plot, plot.width - 1, plot.height / 2)
        tryVerify(() => tip.text.includes("CPU: 35%") && tip.targetItem.x > oldX)
        verify(tip.opened && tip.width > 0 && tip.height > 0)
        // Check the rendered popup after Qt has applied edge constraints.
        tryVerify(() => Math.abs(tip.contentItem.mapToItem(plot, 0, 0).x
            - tip.leftPadding + tip.pointerX - plot.width) <= 3)
        mouseMove(plot, plot.width / 2, plot.height / 2)
        tryVerify(() => Math.abs(tip.contentItem.mapToItem(plot, 0, 0).x
            - tip.leftPadding + tip.pointerX - plot.width / 2) <= 3)
        mouseMove(balloon, 1, 1)
        tryCompare(tip, "visible", false)
        mouseMove(findChild(balloon, "clockPerfDiskGauge"), 10, 10)
        verify(!findChild(balloon, "clockPerfDiskGaugeSelector").visible)
    }

    function test_historySelectionGapsAndLifetime(): void {
        const telemetry = createTemporaryObject(telemetryComponent, test, { history: [
            { age: 7000, cpu: 30, memory: 60, gpu: -1 },
            { age: 1200, cpu: 40, memory: 61, gpu: -1 },
            { age: 0, cpu: 35, memory: 60, gpu: -1 }
        ] })
        const balloon = createTemporaryObject(balloonComponent, test, { telemetry: telemetry })
        verify(waitForRendering(balloon))
        const frame = balloon.height
        balloon.currentTab = 1
        let history = null
        tryVerify(() => {
            history = findChild(balloon, "clockPerfHistory")
            return history !== null
        })
        const cpu = findChild(balloon, "clockPerfCpuGauge")
        const ram = findChild(balloon, "clockPerfMemoryGauge")
        verify(waitForRendering(history))
        const scroll = findChild(balloon, "clockPerformanceScroll")
        const lastCard = findChild(balloon, "clockPerfDetails")
        tryVerify(() => scroll.contentHeight >= scroll.height - 1
            && Math.abs(lastCard.mapToItem(scroll, 0, lastCard.height).y - scroll.contentHeight) <= 1)
        compare(history.pathFor("cpu").split("M").length, 3)
        verify(history.pathFor("cpu").includes("L"))
        compare(history.pathFor("gpu"), "")
        compare(balloon.height, frame)
        mouseClick(cpu)
        compare(history.selectedMetric, "cpu")
        mouseClick(ram)
        compare(history.selectedMetric, "memory")
        verify(!cpu.selected)
        mouseClick(ram)
        compare(history.selectedMetric, "")
        const selector = findChild(cpu, "clockPerfCpuGaugeSelector")
        selector.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        compare(history.selectedMetric, "cpu")
        const plot = findChild(history, "clockPerfPlot")
        mouseMove(plot, plot.width - 1, plot.height / 2)
        tryVerify(() => history.inspected !== null)
        compare(history.inspected.cpu, 35)
        mouseMove(plot, 1, plot.height / 2)
        tryCompare(history, "inspected", null)
        balloon.currentTab = 2
        tryCompare(findChild(balloon, "clockPerformanceScroll"), "visible", false)
        tryVerify(() => findChild(balloon, "clockPerfHistory") === null)
    }

    function test_desktopWindowRowsUseAvailableHeight(): void {
        const desktops = createTemporaryObject(desktopsComponent, test)
        desktops.createDesktop("Third")
        desktops.desktops = desktops.desktops.concat([{ id: "d4", position: 3, name: "Fourth", current: false }])
        const balloon = createTemporaryObject(balloonComponent, test, { desktops: desktops, width: 700 })
        verify(waitForRendering(balloon))
        const frame = balloon.height
        const windows = []
        for (let i = 0; i < 20; ++i)
            windows.push({ title: "Window " + i, active: i === 0, minimized: i === 19,
                winId: String(i), desktops: ["d1"], width: 100, height: 100 })
        balloon.previewWindows = windows.slice(0, 5)
        balloon.currentTab = 3
        const list = findChild(balloon, "clockDesktopsWindowList")
        tryVerify(() => list.count === 5 && list.rowCount >= 5)
        tryVerify(() => !list.interactive)
        compare(balloon.height, frame)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(list.itemAtIndex(0).Accessible.selected)
        compare(list.height, list.rowCount * (list.itemAtIndex(0).height + list.spacing) - list.spacing)
        balloon.previewWindows = windows
        tryCompare(list, "interactive", true)
        compare(balloon.height, frame)
        balloon.previewWindows = []
        tryCompare(list, "visible", false)
    }

    function test_performanceTabGaugesAndUnavailableGpuFallback(): void {
        const telemetry = createTemporaryObject(telemetryComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, { telemetry: telemetry })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        // Dashboard shows CPU temperature and hides GPU bar when unavailable.
        compare(findChild(balloon, "clockDashboardTelemetryValue-cpu").text, "34% · 58°")
        compare(findChild(balloon, "clockDashboardTelemetryBar-gpu"), null)

        mouseClick(findChild(balloon, "clockBalloonTab-performance"))
        verify(waitForRendering(balloon))

        const perfTab = findChild(balloon, "clockPerformanceTab")
        verify(perfTab !== null && perfTab.visible)
        const cpuGauge = findChild(perfTab, "clockPerfCpuGauge")
        const memGauge = findChild(perfTab, "clockPerfMemoryGauge")
        const gpuGauge = findChild(perfTab, "clockPerfGpuGauge")
        const diskGauge = findChild(perfTab, "clockPerfDiskGauge")
        verify(cpuGauge !== null && memGauge !== null && gpuGauge !== null && diskGauge !== null)
        compare(Math.round(cpuGauge.animatedValue), 34)
        compare(Math.round(memGauge.animatedValue), 62)
        verify(!gpuGauge.visible)
        verify(diskGauge.visible)
        compare(diskGauge.title, "Disk /")
        compare(Math.round(diskGauge.animatedValue), 48)
        compare(findChild(perfTab, "clockPerfLoadAverage").text, "1.12 · 0.98 · 0.85")
        compare(findChild(perfTab, "clockPerfGpuStatus").text, "Unavailable")

        // When GPU telemetry becomes available, 4 gauges appear (CPU, RAM, GPU, Disk /) with vendor accent.
        telemetry.gpuAvailable = true
        telemetry.gpuPercent = 71
        telemetry.gpuTemperatureC = 64
        telemetry.gpuVendor = "nvidia"
        verify(waitForRendering(perfTab))
        verify(gpuGauge.visible)
        verify(diskGauge.visible)
        compare(gpuGauge.title, "GPU · NVIDIA")
        compare(gpuGauge.accentColor, Qt.color("#76b900"))
        compare(Math.round(gpuGauge.animatedValue), 71)
        compare(Math.round(diskGauge.animatedValue), 48)
        compare(findChild(perfTab, "clockPerfGpuStatus").text, "NVIDIA · 71% · 64 °C")

        // AMD and Intel vendor colors update Dashboard bar and Performance gauge cleanly.
        telemetry.gpuVendor = "amd"
        mouseClick(findChild(balloon, "clockBalloonTab-dashboard"))
        verify(waitForRendering(balloon))
        compare(findChild(balloon, "clockDashboardTelemetryLabel-gpu").text, "GPU · AMD")
        compare(findChild(balloon, "clockDashboardTelemetryValue-gpu").text, "71% · 64°")
        compare(findChild(balloon, "clockDashboardTelemetryBar-gpu").color, Qt.color("#e01b24"))

        telemetry.gpuVendor = "intel"
        verify(waitForRendering(balloon))
        compare(findChild(balloon, "clockDashboardTelemetryLabel-gpu").text, "GPU · Intel")
        compare(findChild(balloon, "clockDashboardTelemetryBar-gpu").color, Qt.color("#0071c5"))

        mouseClick(findChild(balloon, "clockBalloonTab-performance"))
        verify(waitForRendering(balloon))
        let monCalls = 0
        balloon.systemMonitorRequested.connect(() => { monCalls++ })
        mouseClick(findChild(perfTab, "clockPerfSystemMonitor"))
        compare(monCalls, 1)
    }

    function test_performanceProfileControlsShareDashboardState(): void {
        const energy = createTemporaryObject(energyComponent, test)
        const telemetry = createTemporaryObject(telemetryComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            energy: energy,
            telemetry: telemetry,
            powerProfileShortcut: "Meta+B"
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const dashboard = findChild(balloon, "clockDashboardTab")
        balloon.currentTab = 1
        verify(waitForRendering(balloon))
        const performance = findChild(balloon, "clockPerformanceTab")
        const card = findChild(performance, "clockDashboardPowerCard")
        verify(card !== null && card.visible)
        const saver = findChild(performance, "clockDashboardPowerProfile-power-saver")
        const balanced = findChild(performance, "clockDashboardPowerProfile-balanced")
        const fast = findChild(performance, "clockDashboardPowerProfile-performance")
        verify(saver !== null && balanced !== null && fast !== null)
        verify(balanced.checked)
        compare(findChild(performance, "clockDashboardPowerShortcut").text, "Meta+B")
        const gauge = findChild(performance, "clockPerfCpuGauge")
        const bottomAction = findChild(performance, "clockPerfSystemMonitor")
        verify(gauge.y < card.y)
        verify(card.y + card.height < bottomAction.mapToItem(performance, 0, 0).y)

        telemetry.gpuAvailable = true
        verify(waitForRendering(performance))
        verify(performance.implicitHeight <= dashboard.implicitHeight)
        telemetry.gpuAvailable = false
        verify(waitForRendering(performance))
        verify(performance.implicitHeight <= dashboard.implicitHeight)

        balloon.width = 430
        verify(waitForRendering(balloon))
        verify(performance.implicitHeight <= dashboard.implicitHeight)
        verify(bottomAction.x + bottomAction.width <= performance.width)

        mouseClick(fast)
        compare(energy.requestedProfiles, ["performance"])
        compare(card.activeColorId, "red")
        // Switching across all 4 tabs keeps the Clock Balloon height anchored
        // to Dashboard (Resumen) with zero vertical resize.
        balloon.currentTab = 0
        verify(waitForRendering(balloon))
        const uniformHeight = balloon.implicitHeight
        for (const tabIdx of [1, 2, 3, 0]) {
            balloon.currentTab = tabIdx
            verify(waitForRendering(balloon))
            compare(balloon.implicitHeight, uniformHeight)
        }
        verify(findChild(dashboard, "clockDashboardPowerProfile-performance").checked)

        energy.activeProfile = "power-saver"
        balloon.currentTab = 1
        verify(waitForRendering(balloon))
        verify(saver.checked)
        compare(card.activeColorId, "blue")

        let settingsCalls = 0
        balloon.powerSettingsRequested.connect(() => { settingsCalls++ })
        mouseClick(findChild(performance, "clockDashboardPowerSettings"))
        compare(settingsCalls, 1)

        energy.profiles = []
        verify(!fast.visible)
        verify(findChild(performance, "clockDashboardPowerUnavailable").visible)
    }

    function test_desktopPreviewsClipToTheHostOutput(): void {
        const desktops = createTemporaryObject(desktopsComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            desktops: desktops,
            previewScreen: Qt.rect(-1000, 0, 1000, 800),
            previewWindows: [
                { x: -1100, y: 100, width: 500, height: 400, desktops: ["d1"], pinned: false },
                { x: -700, y: 400, width: 350, height: 250, desktops: ["d2"], pinned: false },
                { x: 100, y: 100, width: 300, height: 300, desktops: ["d1"], pinned: false }
            ]
        })
        balloon.currentTab = 3
        verify(waitForRendering(balloon))
        const view = findChild(balloon, "clockDesktopsTab")
        compare(view.windowsByDesktop.d1, [Qt.rect(0, 100, 400, 400)])
        compare(view.windowsByDesktop.d2, [Qt.rect(300, 400, 350, 250)])
        const preview = findChild(balloon, "clockDesktopPreview-d1")
        const window = findChild(preview, "clockDesktopPreviewWindow")
        verify(window && window.visible)
        verify(window.x >= 0 && window.x + window.width <= preview.width)
        balloon.previewWindows = []
        compare(findChild(preview, "clockDesktopPreviewWindow"), null)
    }

    Component {
        id: desktopPeekComponent
        QtObject {
            property bool available: true
            property bool pending: false
            property bool showingDesktop: false
            property int calls: 0
            function toggle(): bool {
                ++calls
                return true
            }
        }
    }

    function test_desktopPeekIsAtRightEdgeInBothClockModes(): void {
        const peek = createTemporaryObject(desktopPeekComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { desktopPeek: peek })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))
        const button = findChild(view, "topBarDesktopPeek")
        verify(button && !button.visible)
        view.panelItemModes = { desktopPeek: "shown" }
        tryCompare(button, "visible", true)
        waitForRendering(view)
        const right = button.mapToItem(view, button.width, 0).x
        const clock = findChild(view, "topBarClock")
        verify(right > view.width * 0.95)
        verify(clock.mapToItem(view, clock.width, 0).x <= right - button.width)
        view.clockAlignment = view.clockCentered ? "right" : "center"
        waitForRendering(view)
        fuzzyCompare(button.mapToItem(view, button.width, 0).x, right, 1)
        compare(button.iconName, "user-desktop-symbolic")
        mouseClick(button)
        compare(peek.calls, 1)
        peek.showingDesktop = true
        compare(button.Accessible.checked, true)
        compare(button.toolTipText, "Stop Peeking at Desktop")
        view.openQuickControls()
        tryVerify(() => view.controlsCard !== null)
        const tile = findChild(view.controlsCard, "controlCenterTile-desktopPeek")
        verify(tile !== null)
        compare(findChild(tile, "controlCenterTileIcon").source, "user-desktop-symbolic")
        compare(tile.Accessible.checked, true)
        compare(tile.Accessible.name, button.toolTipText)
    }

    function test_desktopsTabAndDashboardSwitcher(): void {
        const desktops = createTemporaryObject(desktopsComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, { desktops: desktops })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        // Dashboard keeps focus on system cards without duplicating the Desktops switcher.
        compare(findChild(balloon, "clockDashboardDesktopsCard"), null)
        compare(findChild(balloon, "clockDashboardDesktopTile-d2"), null)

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

        // Header actions (Overview, Cube when available, Settings) and window list activation.
        balloon.desktopCubeAvailable = true
        balloon.previewWindows = [
            { winId: "w1", appId: "firefox", title: "Firefox", minimized: false,
              desktops: ["d1"], pinned: false, x: 0, y: 0, width: 400, height: 300 },
            { winId: "w2", appId: "dolphin", title: "Dolphin", minimized: true,
              desktops: ["d1"], pinned: false, x: 0, y: 0, width: 0, height: 0 },
        ]
        verify(waitForRendering(deskTab))
        let overviewCount = 0
        let cubeCount = 0
        let settingsCount = 0
        let activatedWin = ""
        let activatedDesk = ""
        balloon.desktopOverviewRequested.connect(() => { overviewCount++ })
        balloon.desktopCubeRequested.connect(() => { cubeCount++ })
        balloon.desktopSettingsRequested.connect(() => { settingsCount++ })
        balloon.desktopWindowActivateRequested.connect((winId, desktopId) => {
            activatedWin = winId
            activatedDesk = desktopId
        })
        mouseClick(findChild(deskTab, "clockDesktopsOverviewButton"))
        mouseClick(findChild(deskTab, "clockDesktopsCubeButton"))
        mouseClick(findChild(deskTab, "clockDesktopsSettingsButton"))
        compare(overviewCount, 1)
        compare(cubeCount, 1)
        compare(settingsCount, 1)

        const winRow0 = findChild(deskTab, "clockDesktopsWindowRow-0")
        verify(winRow0 !== null && winRow0.visible)
        mouseClick(winRow0)
        compare(activatedWin, "w1")
        compare(activatedDesk, "firefox")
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
        compare(findChild(mediaTab, "clockMediaAlbum").text, "Infest")
        const chip = findChild(mediaTab, "clockMediaPlayerChip")
        const openApp = findChild(mediaTab, "clockMediaOpenApp")
        const shuffleBtn = findChild(mediaTab, "clockMediaShuffle")
        const repeatBtn = findChild(mediaTab, "clockMediaRepeat")
        const handle = findChild(mediaTab, "clockMediaProgressHandle")
        const infoBtn = findChild(mediaTab, "clockMediaSpectrumInfo")
        verify(chip !== null && chip.visible && chip.enabled)
        verify(openApp !== null && openApp.visible)
        verify(shuffleBtn !== null && shuffleBtn.visible)
        verify(repeatBtn !== null && repeatBtn.visible)
        verify(handle !== null && handle.width === 4 && handle.height === 15)
        verify(infoBtn !== null && infoBtn.visible)
        const infoTip = findChild(infoBtn, "clockMediaSpectrumInfoTooltip")
        verify(infoTip !== null)
        compare(infoTip.text, "Monitors playback output only while Media is open; does not use your microphone.")
        verify(infoTip.background && infoTip.background.tailHeight > 0)

        mouseClick(chip)
        compare(media.playerName, "Firefox")
        compare(openApp.Accessible.name, "Bring player window to front")
        const openTip = findChild(openApp, "clockMediaOpenAppTooltip")
        verify(openTip !== null)
        compare(openTip.text, "Bring Firefox to front")
        mouseClick(openApp)
        mouseClick(shuffleBtn)
        compare(media.shuffle, true)
        mouseClick(repeatBtn)
        compare(media.loopState, "playlist")
        mouseClick(repeatBtn)
        compare(media.loopState, "track")
        mouseClick(repeatBtn)
        compare(media.loopState, "none")

        // Unsupported player hides Shuffle/Repeat cleanly.
        media.shuffleSupported = false
        media.loopSupported = false
        verify(!shuffleBtn.visible)
        verify(!repeatBtn.visible)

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

        // When playback stops, the live spectrum visualizer hides and the flat
        // resting baseline holds the exact same slot height without motion.
        const slot = findChild(mediaTab, "clockMediaSpectrumSlot")
        const baseline = findChild(mediaTab, "clockMediaSpectrumIdleBaseline")
        const playingSlotHeight = slot.height
        media.playing = false
        verify(!bars.visible)
        verify(baseline !== null && baseline.visible)
        compare(slot.height, playingSlotHeight)
        const progressRow = findChild(mediaTab, "clockMediaProgressRow")
        verify(progressRow !== null && progressRow.visible)

        // Switching between a long titled track with album and a short single-line
        // track without album must keep card height and transport button Y identical
        // and keep the player chip cleanly inside the card top edge.
        const metadataCol = findChild(mediaTab, "clockMediaMetadataColumn")
        const nextBtn = findChild(mediaTab, "clockMediaNext")
        const longHeight = mediaTab.implicitHeight
        const longNextY = nextBtn.mapToItem(mediaTab, 0, 0).y
        media.title = "Odín"
        media.artist = "Destripando la Historia"
        media.album = ""
        verify(waitForRendering(balloon))
        compare(mediaTab.implicitHeight, longHeight)
        compare(nextBtn.mapToItem(mediaTab, 0, 0).y, longNextY)
        verify(metadataCol.mapToItem(mediaTab, 0, 0).y >= 0)
        verify(findChild(mediaTab, "clockMediaChipRow").mapToItem(mediaTab, 0, 0).y >= 0)
        media.title = "A very long song title that elides cleanly on one reserved line without shifting controls"
        media.album = "Album Name"
        verify(waitForRendering(balloon))
        compare(mediaTab.implicitHeight, longHeight)
        compare(nextBtn.mapToItem(mediaTab, 0, 0).y, longNextY)

        mouseClick(findChild(mediaTab, "clockMediaNext"))
        verify(media.dispatched.indexOf("next") >= 0)
    }

    function test_trayPressSurvivesIconUpdate(): void {
        const tray = createTemporaryObject(trayMockComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: true })
        verify(waitForRendering(view))
        const recording = findChild(view, "topBarTrayItem-nomenu")
        const neighbor = findChild(view, "topBarTrayItem-steam")
        verify(recording !== null && neighbor !== null)
        const pixmap = findChild(recording, "topBarTrayPixmapImage")
        const fallback = findChild(recording, "topBarTrayThemeIcon")
        tryCompare(pixmap, "status", Image.Ready)
        const fallbackChanges = createTemporaryObject(signalSpyComponent, test,
            { target: fallback, signalName: "visibleChanged" })
        mousePress(recording)
        verify(recording.pressed)
        tray.updateRecordingIcon()
        const current = findChild(view, "topBarTrayItem-nomenu")
        mouseRelease(current)
        compare(tray.calls, ["activate:s3"])
        compare(current, recording)
        compare(findChild(view, "topBarTrayItem-steam"), neighbor)
        tryCompare(pixmap, "status", Image.Ready)
        compare(pixmap.source.toString(), tray.nextRecordingIcon)
        compare(fallbackChanges.count, 0)
    }

    function test_trayTooltipAndKeyboardSurviveRoleChanges(): void {
        const tray = createTemporaryObject(trayMockComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: true })
        verify(waitForRendering(view))
        const recording = findChild(view, "topBarTrayItem-nomenu")
        const tooltip = findChild(recording, "topBarTrayTooltip")
        recording.forceActiveFocus(Qt.TabFocusReason)
        mouseMove(recording)
        const initialIcon = tray.items.get(2).iconSource
        for (let frame = 0; frame < 6; ++frame)
            tray.items.setProperty(2, "iconSource", frame % 2 ? initialIcon : tray.nextRecordingIcon)
        tryVerify(() => tooltip.opened)
        tray.items.setProperty(2, "toolTipText", "Time recorded: 00:02")
        compare(tooltip.text, "Time recorded: 00:02")
        verify(tooltip.opened && recording.activeFocus)
        keyClick(Qt.Key_Space)
        compare(tray.calls, ["activate:s3"])
    }

    function test_trayMenuAnchorsAndClearsPendingRequests(): void {
        const tray = createTemporaryObject(trayMockComponent, test, { deferMenu: true })
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: true })
        verify(waitForRendering(view))
        const button = findChild(view, "topBarTrayItem-chatgpt")
        const popup = findChild(view, "topBarTrayMenuPopup")
        mouseClick(button, button.width / 2, button.height / 2, Qt.RightButton)
        compare(view.pendingTrayKey, "s2")
        const bitmap = tray.items.get(1).iconSource
        tray.items.setProperty(1, "iconSource", "media-record")
        tray.finishMenu()
        tryVerify(() => popup.visible)
        compare(popup.anchorItem, button)
        tray.items.setProperty(1, "iconSource", bitmap)
        compare(popup.anchorItem, button)
        tray.items.remove(0)
        compare(popup.anchorItem, button)
        verify(popup.visible)
        tray.items.remove(0)
        tryCompare(popup, "visible", false)

        tray.items.setProperty(0, "hasMenu", true)
        const recording = findChild(view, "topBarTrayItem-nomenu")
        tray.emptyMenu = true
        mouseClick(recording, recording.width / 2, recording.height / 2, Qt.RightButton)
        tray.finishMenu()
        compare(view.pendingTrayKey, "")
        verify(!popup.visible)
        verify(!tray.calls.includes("activate:s3"))

        tray.emptyMenu = false
        mouseClick(recording, recording.width / 2, recording.height / 2, Qt.RightButton)
        compare(view.pendingTrayKey, "s3")
        view.trayEnabled = false
        compare(view.pendingTrayKey, "")
        tray.finishMenu()
        verify(!popup.visible)
    }

    function test_sameTrayItemRequestedOnTwoBarsOpensOnlyOnLatestBar(): void {
        const tray = createTemporaryObject(trayMockComponent, test, { deferMenu: true })
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        const first = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: true })
        const second = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: true })
        verify(waitForRendering(second))
        first.requestTrayMenu("s2")
        second.requestTrayMenu("s2")
        compare(first.pendingTrayKey, "")
        compare(second.pendingTrayKey, "s2")
        tray.finishMenu()
        const firstPopup = findChild(first, "topBarTrayMenuPopup")
        const secondPopup = findChild(second, "topBarTrayMenuPopup")
        tryVerify(() => secondPopup.visible)
        verify(!firstPopup.visible)
        compare(secondPopup.anchorItem, findChild(second, "topBarTrayItem-chatgpt"))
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

        // Right-click opens balloon tray menu with separators, disabled row, and submenu.
        mouseClick(chatBtn, chatBtn.width / 2, chatBtn.height / 2, Qt.RightButton)
        const trayPopup = findChild(view, "topBarTrayMenuPopup")
        verify(trayPopup !== null)
        tryCompare(trayPopup, "visible", true)
        verify(view.popupOpen)
        verify(view.popupRegion.width > 0 && view.popupRegion.height > 0)

        const recentRow = findChild(trayPopup.contentItem, "topBarTrayMenuRow-101")
        const sepRow = findChild(trayPopup.contentItem, "topBarTrayMenuSeparator-116")
        const moreRow = findChild(trayPopup.contentItem, "topBarTrayMenuRow-115")
        verify(recentRow !== null && !recentRow.enabled)
        verify(sepRow !== null && sepRow.visible)
        verify(moreRow !== null && moreRow.enabled)

        // Clicking More opens lateral submenu and sets submenuRegion.
        verify(waitForRendering(trayPopup.contentItem))
        mouseClick(moreRow)
        const submenuPanel = findChild(trayPopup.contentItem, "topBarTraySubmenu")
        verify(submenuPanel !== null)
        tryCompare(submenuPanel, "visible", true)
        verify(waitForRendering(submenuPanel))
        verify(view.submenuRegion.width > 0 && view.submenuRegion.height > 0)
        verify(tray.calls.indexOf("submenu:s2:115") >= 0)

        // Clicking submenu child triggers DBusMenu command and closes balloon.
        const olderChatRow = findChild(trayPopup.contentItem, "topBarTraySubmenuRow-105")
        verify(olderChatRow !== null)
        mouseClick(olderChatRow)
        tryCompare(trayPopup, "visible", false)
        verify(tray.calls.indexOf("trigger:s2:105") >= 0)

        // Middle-click dispatches SecondaryActivate; right-click without menu dispatches ContextMenu; wheel dispatches Scroll.
        const noMenuBtn = findChild(view, "topBarTrayItem-nomenu")
        verify(noMenuBtn !== null)
        mouseClick(noMenuBtn, noMenuBtn.width / 2, noMenuBtn.height / 2, Qt.MiddleButton)
        verify(tray.calls.indexOf("secondary:s3") >= 0)
        mouseClick(noMenuBtn, noMenuBtn.width / 2, noMenuBtn.height / 2, Qt.RightButton)
        verify(tray.calls.indexOf("contextMenu:s3") >= 0)
        mouseWheel(noMenuBtn, noMenuBtn.width / 2, noMenuBtn.height / 2, 0, 120)
        verify(tray.calls.indexOf("scroll:s3:120:false") >= 0)
    }

    function test_discoverNotifierTrayButtonRespectsTraySwitchAndUpdatesInPlace(): void {
        const tray = createTemporaryObject(trayMockComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        verify(tray !== null && controls !== null)
        tray.items.clear()
        tray.items.append({
            itemKey: ":1.293/StatusNotifierItem",
            itemId: "Notificador de Discover_org.kde.DiscoverNotifier",
            title: "Actualizaciones",
            toolTipTitle: "Actualizaciones",
            toolTipText: "Actualizaciones\nHay actualizaciones de seguridad disponibles",
            overlayIconSource: "",
            iconSource: "update-low",
            hasMenu: true,
            itemIsMenu: false
        })

        const view = createTemporaryObject(topBarComponent, test, { controls: controls, trayEnabled: false })
        verify(view !== null)
        verify(waitForRendering(view))
        const strip = findChild(view, "topBarThirdPartyTrayStrip")
        verify(strip !== null && !strip.visible)
        compare(findChild(view, "topBarTrayItem-Notificador de Discover_org.kde.DiscoverNotifier"), null)

        view.trayEnabled = true
        verify(waitForRendering(view))
        verify(strip.visible)
        const discoverBtn = findChild(view, "topBarTrayItem-Notificador de Discover_org.kde.DiscoverNotifier")
        verify(discoverBtn !== null && discoverBtn.visible)
        const icon = findChild(discoverBtn, "topBarTrayThemeIcon")
        verify(icon !== null && icon.visible)
        compare(icon.source, "update-low")
        compare(discoverBtn.tooltipLabel, "Actualizaciones\nHay actualizaciones de seguridad disponibles")

        // Left-click routes Activate through the existing tray host.
        mouseClick(discoverBtn)
        compare(tray.calls, ["activate::1.293/StatusNotifierItem"])

        // Icon and tooltip updates apply in place on the same button instance.
        tray.items.setProperty(0, "iconSource", "update-high")
        tray.items.setProperty(0, "toolTipText", "Actualizaciones\nActualización crítica")
        compare(findChild(view, "topBarTrayItem-Notificador de Discover_org.kde.DiscoverNotifier"), discoverBtn)
        compare(icon.source, "update-high")
        compare(discoverBtn.tooltipLabel, "Actualizaciones\nActualización crítica")

        // Right-click opens the DBusMenu balloon.
        mouseClick(discoverBtn, discoverBtn.width / 2, discoverBtn.height / 2, Qt.RightButton)
        const trayPopup = findChild(view, "topBarTrayMenuPopup")
        tryCompare(trayPopup, "visible", true)

        // Removing Discover (Passive / unregister) hides the strip cleanly.
        tray.items.remove(0)
        tryCompare(strip, "visible", false)
        compare(findChild(view, "topBarTrayItem-Notificador de Discover_org.kde.DiscoverNotifier"), null)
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

    function test_powerProfileSelectorShortcutKeycapsAndSettingsSignal(): void {
        const energy = createTemporaryObject(energyComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            energy: energy,
            powerProfileShortcut: "Meta+B"
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const shortcutRow = findChild(balloon, "clockDashboardPowerShortcut")
        verify(shortcutRow !== null && shortcutRow.visible)
        compare(shortcutRow.text, "Meta+B")
        compare(shortcutRow.shortcutTokens.map(t => t.label), ["Meta", "B"])
        verify(findChild(balloon, "clockDashboardPowerShortcut-cap-0") !== null)
        verify(findChild(balloon, "clockDashboardPowerShortcut-cap-1") !== null)

        const perfBtn = findChild(balloon, "clockDashboardPowerProfile-performance")
        const balBtn = findChild(balloon, "clockDashboardPowerProfile-balanced")
        const saverBtn = findChild(balloon, "clockDashboardPowerProfile-power-saver")
        const powerCard = findChild(balloon, "clockDashboardPowerCard")
        verify(balBtn.checked)
        verify(!perfBtn.checked)
        compare(powerCard.activeColorId, "normal")
        compare(powerCard.activeTinted, false)
        compare(powerCard.color, Qt.alpha(powerCard.activeAccentColor, 0.12))
        compare(powerCard.border.color, Qt.alpha(powerCard.activeAccentColor, 0.35))
        const balancedFill = String(powerCard.color)

        mouseClick(perfBtn)
        compare(energy.requestedProfiles, ["performance"])
        compare(energy.activeProfile, "performance")
        verify(perfBtn.checked)
        compare(powerCard.activeColorId, "red")
        compare(powerCard.activeTinted, true)
        compare(powerCard.color, Qt.alpha(powerCard.activeAccentColor, 0.12))
        compare(powerCard.border.color, Qt.alpha(powerCard.activeAccentColor, 0.35))
        verify(String(powerCard.color) !== balancedFill)
        const performanceFill = String(powerCard.color)

        mouseClick(saverBtn)
        compare(energy.activeProfile, "power-saver")
        compare(powerCard.activeColorId, "blue")
        compare(powerCard.activeTinted, true)
        compare(powerCard.color, Qt.alpha(powerCard.activeAccentColor, 0.12))
        verify(String(powerCard.color) !== performanceFill)

        // User-configured profile color overrides apply immediately.
        balloon.powerSaverColor = "green"
        compare(powerCard.activeColorId, "green")
        compare(powerCard.color, Qt.alpha(powerCard.activeAccentColor, 0.12))
        balloon.powerProfileColorEnabled = false
        compare(powerCard.activeColorId, "normal")
        compare(powerCard.activeTinted, false)
        verify(!powerCard.cardTinted)
        verify(String(powerCard.color) !== balancedFill)

        let settingsCalls = 0
        balloon.powerSettingsRequested.connect(() => { settingsCalls++ })
        mouseClick(findChild(balloon, "clockDashboardPowerSettings"))
        compare(settingsCalls, 1)

        // Clearing shortcut hides keycaps cleanly.
        balloon.powerProfileShortcut = ""
        verify(waitForRendering(balloon))
        verify(!shortcutRow.visible)
    }

    function test_weatherUnconfiguredSearchSelectionForecastAndNativeLaunchers(): void {
        const weather = createTemporaryObject(weatherComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            weather: weather,
            plasmaWeatherAvailable: true,
            kweatherAvailable: false
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const unconfigured = findChild(balloon, "clockDashboardWeatherUnconfigured")
        const notice = findChild(balloon, "clockDashboardWeatherUnconfiguredNotice")
        const calCard = findChild(balloon, "clockDashboardCalendarCard")
        const weatherCard = findChild(balloon, "clockDashboardWeatherCard")
        const cal = findChild(balloon, "topBarCalendar")
        verify(unconfigured !== null && unconfigured.visible)
        verify(calCard !== null && weatherCard !== null && cal !== null)
        // Wide two-column Dashboard must never let the calendar overlap right-column cards.
        verify(cal.calendarWidth <= calCard.width)
        verify(calCard.mapToItem(balloon, calCard.width, 0).x <= weatherCard.mapToItem(balloon, 0, 0).x)
        compare(notice.text,
            "No weather location is configured yet. Choose a city here for local forecasts, or open KDE's Weather widget or Regional Settings.")

        let plasmaCalls = 0
        let regionalCalls = 0
        balloon.plasmaWeatherRequested.connect(() => { plasmaCalls++ })
        balloon.regionalSettingsRequested.connect(() => { regionalCalls++ })

        mouseClick(findChild(balloon, "clockDashboardWeatherOpenKdeWidget"))
        compare(plasmaCalls, 1)
        mouseClick(findChild(balloon, "clockDashboardWeatherRegionalButton"))
        compare(regionalCalls, 1)

        // Expanding inline location picker shows Notice B and allows city search & selection.
        const configureBtn = findChild(balloon, "clockDashboardWeatherConfigure")
        verify(configureBtn !== null)
        compare(configureBtn.text, "Configure")
        mouseClick(configureBtn)
        const drawer = findChild(balloon, "clockDashboardWeatherDrawer")
        tryCompare(drawer, "opacity", 1.0)
        verify(waitForRendering(balloon))
        compare(findChild(balloon, "clockDashboardWeatherDrawerNote").text,
            "KDE's Weather widget manages its own panel stations via Plasma services, while cities chosen here use Open-Meteo and follow KDE regional units.")

        const searchInput = findChild(balloon, "clockDashboardWeatherSearchInput")
        const searchSubmit = findChild(balloon, "clockDashboardWeatherSearchSubmit")
        tryVerify(() => searchSubmit.width > 0 && searchSubmit.height > 0)
        searchInput.text = "Los Ángeles"
        mouseClick(searchSubmit)
        compare(weather.searchCalls, ["Los Ángeles"])

        verify(waitForRendering(balloon))
        const firstResult = findChild(balloon, "clockDashboardWeatherResult-0")
        verify(firstResult !== null && firstResult.visible)
        tryVerify(() => firstResult.width > 0 && firstResult.height > 0)
        mouseClick(firstResult)

        verify(waitForRendering(balloon))
        verify(!unconfigured.visible)
        compare(findChild(balloon, "clockDashboardWeatherCity").text, "Los Ángeles, Biobío")
        compare(findChild(balloon, "clockDashboardWeatherTemp").text, "19°C")
        compare(findChild(balloon, "clockDashboardWeatherCondition").text, "Partly cloudy")
        verify(findChild(balloon, "clockDashboardWeatherDay-0").visible)
        verify(findChild(balloon, "clockDashboardWeatherDay-2").visible)
    }

    Component {
        id: weatherServiceComponent
        PunchiWeatherService {}
    }

    function test_weatherServiceHandlesNonJsArraySequences(): void {
        // Qt exposes C++ QVariantList as sequence objects where Array.isArray() is false.
        const sequenceProvider = Qt.createQmlObject(`
            import QtQml
            QtObject {
                property bool defaultCelsius: true
                property bool searching: false
                property var searchResults: ({
                    length: 1,
                    0: {
                        name: "Santiago",
                        admin1: "Santiago Metropolitan",
                        country: "Chile",
                        displayName: "Santiago, Santiago Metropolitan",
                        latitude: -33.4569,
                        longitude: -70.6483
                    }
                })
                property string searchError: ""
                property bool loadingForecast: false
                property var forecast: ({
                    valid: true,
                    temperature: 22,
                    highTemp: 26,
                    lowTemp: 12,
                    iconName: "weather-clear",
                    conditionKey: "clear",
                    daily: {
                        length: 2,
                        0: { dayOfWeek: 1, iconName: "weather-clear", conditionKey: "clear", highTemp: 26, lowTemp: 12 },
                        1: { dayOfWeek: 2, iconName: "weather-clouds", conditionKey: "cloudy", highTemp: 23, lowTemp: 11 }
                    }
                })
                property string forecastError: ""
                function searchLocations(query) {}
                function clearSearch() {}
                function fetchForecast(lat, lon, celsius) {}
                function clearForecast() {}
            }
        `, test)
        const fakeSettings = Qt.createQmlObject(`
            import QtQml
            QtObject {
                property string topBarWeatherUnit: "system"
                property var topBarWeatherLocation: ({
                    configured: true,
                    name: "Santiago",
                    admin1: "Santiago Metropolitan",
                    country: "Chile",
                    displayName: "Santiago, Santiago Metropolitan",
                    latitude: -33.4569,
                    longitude: -70.6483
                })
            }
        `, test)
        const service = createTemporaryObject(weatherServiceComponent, test, {
            provider: sequenceProvider,
            settings: fakeSettings
        })
        verify(service !== null)
        compare(service.searchResults.length, 1)
        compare(service.searchResults[0].name, "Santiago")
        compare(service.dailyForecast.length, 2)
        compare(service.dailyForecast[0].highTemp, 26)
        sequenceProvider.destroy()
        fakeSettings.destroy()
    }

    function test_weatherSearchDebounceFiresOnTyping(): void {
        const weather = createTemporaryObject(weatherComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            weather: weather,
            plasmaWeatherAvailable: true,
            kweatherAvailable: false
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        mouseClick(findChild(balloon, "clockDashboardWeatherConfigure"))
        const drawer = findChild(balloon, "clockDashboardWeatherDrawer")
        tryCompare(drawer, "opacity", 1.0)
        const searchInput = findChild(balloon, "clockDashboardWeatherSearchInput")
        tryVerify(() => searchInput.width > 0 && searchInput.height > 0)
        mouseClick(searchInput)
        searchInput.forceActiveFocus()
        keyClick(Qt.Key_S)
        keyClick(Qt.Key_A)
        keyClick(Qt.Key_N)
        tryVerify(() => weather.searchCalls.length === 1 && weather.searchCalls[0].toLowerCase() === "san", 2000)
        const firstResult = findChild(balloon, "clockDashboardWeatherResult-0")
        verify(firstResult !== null && firstResult.visible)
    }

    function test_weatherResultsViewportBoundsHeightAndEnablesScroll(): void {
        const weather = createTemporaryObject(weatherComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            weather: weather,
            plasmaWeatherAvailable: true,
            kweatherAvailable: false
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        mouseClick(findChild(balloon, "clockDashboardWeatherConfigure"))
        const drawer = findChild(balloon, "clockDashboardWeatherDrawer")
        tryCompare(drawer, "opacity", 1.0)

        const viewport = findChild(balloon, "clockDashboardWeatherResultsViewport")
        const resultsList = findChild(balloon, "clockDashboardWeatherResultsList")
        verify(viewport !== null && resultsList !== null)

        const many = []
        for (let i = 0; i < 8; ++i) {
            many.push({
                name: "City " + i,
                admin1: "Region " + i,
                country: "Country " + i,
                displayName: "City " + i + ", Region " + i,
                latitude: -33.4 + i * 0.1,
                longitude: -70.6 + i * 0.1
            })
        }
        weather.searchResults = many
        tryVerify(() => viewport.height > 0 && viewport.contentHeight > viewport.height)
        verify(viewport.interactive)
        verify(viewport.clip)

        weather.searchResults = [many[0]]
        tryVerify(() => viewport.height === viewport.contentHeight && viewport.height > 0)
        verify(!viewport.interactive)
    }

    function test_clockTriggerWeatherPillToggle(): void {
        const trigger = createTemporaryObject(triggerComponent, test, {
            showWeatherPill: true,
            weatherConfigured: false,
            weatherHasForecast: false
        })
        verify(trigger !== null)
        verify(waitForRendering(trigger))

        const pill = findChild(trigger, "topBarClockWeatherPill")
        verify(pill !== null && !pill.visible)

        trigger.weatherConfigured = true
        trigger.weatherHasForecast = true
        trigger.weatherTemp = 19
        trigger.weatherIcon = "weather-few-clouds"
        verify(waitForRendering(trigger))
        verify(pill.visible)

        trigger.showWeatherPill = false
        verify(waitForRendering(trigger))
        verify(!pill.visible)
    }

    function test_mediaArtworkStylesAndMotion(): void {
        const media = createTemporaryObject(mediaComponent, test, {
            artwork: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
            playing: true
        })
        const balloon = createTemporaryObject(balloonComponent, test, {
            media: media,
            currentTab: 2,
            reducedMotion: false
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const frame = findChild(balloon, "clockMediaArtworkContainer")
        const layer = findChild(balloon, "clockMediaArtworkLayer")
        const cassette = findChild(balloon, "clockMediaCassetteOverlay")
        const cdOverlay = findChild(balloon, "clockMediaCdOverlay")
        const leftReel = findChild(balloon, "clockMediaCassetteLeftReel")
        const rightReel = findChild(balloon, "clockMediaCassetteRightReel")
        verify(frame !== null && layer !== null && cassette !== null
            && cdOverlay !== null && leftReel !== null && rightReel !== null)

        const baseSlotWidth = frame.width
        verify(baseSlotWidth > 0)
        verify(!cassette.visible && !cdOverlay.visible)
        compare(layer.rotation, 0)

        balloon.mediaArtworkStyle = "cassette"
        verify(waitForRendering(balloon))
        verify(cassette.visible && !cdOverlay.visible)
        compare(frame.width, baseSlotWidth)
        compare(findChild(balloon, "clockMediaCassetteLabel").text, "SIDE A · Infest")
        tryVerify(() => leftReel.rotation > 0 && rightReel.rotation > 0)

        balloon.mediaArtworkStyle = "cd"
        verify(waitForRendering(balloon))
        verify(cdOverlay.visible && !cassette.visible)
        compare(frame.width, baseSlotWidth)
        tryVerify(() => layer.rotation > 0)

        media.playing = false
        const pausedAngle = layer.rotation
        wait(40)
        compare(layer.rotation, pausedAngle)

        media.playing = true
        balloon.mediaArtworkStyle = "rounded"
        verify(waitForRendering(balloon))
        compare(layer.rotation, 0)
        verify(!cassette.visible && !cdOverlay.visible)
    }

    function test_dashboardAdaptsBetweenThreeTwoAndOneColumnLayouts(): void {
        const telemetry = createTemporaryObject(telemetryComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            width: Math.round(Kirigami.Units.gridUnit * 42),
            telemetry: telemetry
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))
        const dash = findChild(balloon, "clockDashboardTab")
        verify(dash !== null)
        compare(dash.threeColumnLayout, true)
        compare(findChild(balloon, "clockDashboardWeatherCard").verticalCompact, true)

        balloon.width = Math.round(Kirigami.Units.gridUnit * 30)
        wait(0)
        compare(dash.threeColumnLayout, false)
        compare(dash.wideLayout, true)
        compare(findChild(balloon, "clockDashboardWeatherCard").verticalCompact, false)

        balloon.width = Math.round(Kirigami.Units.gridUnit * 22)
        wait(0)
        compare(dash.threeColumnLayout, false)
        compare(dash.wideLayout, false)
    }

    function test_weatherCardAtmosphereBackdropAdaptsToConditionAndReducedMotion(): void {
        const weather = createTemporaryObject(weatherComponent, test)
        const balloon = createTemporaryObject(balloonComponent, test, {
            weather: weather,
            reducedMotion: true
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const card = findChild(balloon, "clockDashboardWeatherCard")
        const atmosphere = findChild(card, "clockDashboardWeatherAtmosphere")
        const watermark = findChild(card, "clockDashboardWeatherWatermark")
        verify(card !== null && atmosphere !== null && watermark !== null)

        compare(card.atmosphereKind, "none")
        compare(watermark.opacity, 0)

        weather.configured = true
        weather.hasForecast = true
        weather.conditionKey = "clear"
        weather.iconName = "weather-clear"
        wait(0)
        compare(card.atmosphereKind, "clear-day")
        verify(watermark.opacity > 0.05)

        weather.iconName = "weather-clear-night"
        wait(0)
        compare(card.atmosphereKind, "clear-night")

        weather.conditionKey = "rain"
        weather.iconName = "weather-showers"
        wait(0)
        compare(card.atmosphereKind, "rain")

        card.pickerOpen = true
        wait(0)
        compare(watermark.opacity, 0)
    }

    function test_desktopsStripPaginationDotsAndAutoScroll(): void {
        const desktops = createTemporaryObject(desktopsComponent, test, {
            desktops: [
                { id: "d1", position: 0, name: "Main", current: true },
                { id: "d2", position: 1, name: "Code", current: false },
                { id: "d3", position: 2, name: "Web", current: false },
                { id: "d4", position: 3, name: "Mail", current: false },
            ]
        })
        const balloon = createTemporaryObject(balloonComponent, test, {
            desktops: desktops,
            reducedMotion: true
        })
        verify(balloon !== null)
        balloon.currentTab = 3
        verify(waitForRendering(balloon))

        const deskTab = findChild(balloon, "clockDesktopsTab")
        const pagesRow = findChild(deskTab, "clockDesktopsPages")
        verify(deskTab !== null && pagesRow !== null)
        compare(deskTab.pageCount, 1)
        compare(pagesRow.visible, false)

        // Adding a 5th desktop activates pagination and advances to the new page.
        mouseClick(findChild(deskTab, "clockDesktopsAddButton"))
        verify(waitForRendering(deskTab))
        compare(desktops.desktopCount, 5)
        compare(deskTab.pageCount, 2)
        compare(pagesRow.visible, true)
        compare(deskTab.currentPage, 1)

        const prevBtn = findChild(deskTab, "clockDesktopsPrevPage")
        const nextBtn = findChild(deskTab, "clockDesktopsNextPage")
        const dot0 = findChild(deskTab, "clockDesktopsPage-0")
        const dot1 = findChild(deskTab, "clockDesktopsPage-1")
        verify(prevBtn !== null && nextBtn !== null && dot0 !== null && dot1 !== null)
        verify(prevBtn.enabled)
        verify(!nextBtn.enabled)

        mouseClick(prevBtn)
        compare(deskTab.currentPage, 0)
        verify(!prevBtn.enabled)
        verify(nextBtn.enabled)

        mouseClick(dot1)
        compare(deskTab.currentPage, 1)
    }

    Component {
        id: trayOverflowMockComponent
        QtObject {
            property bool available: true
            property ListModel allItems: ListModel {
                ListElement {
                    itemKey: "k1"; itemId: "steam"; title: "Steam"
                    toolTipText: "Steam"; toolTipTitle: "Steam"; overlayIconSource: ""
                    status: "Active"; needsAttention: false
                    iconSource: "steam"; hasMenu: true; itemIsMenu: false
                }
                ListElement {
                    itemKey: "k2"; itemId: "telegram"; title: "Telegram"
                    toolTipText: "Telegram"; toolTipTitle: "Telegram"; overlayIconSource: ""
                    status: "Passive"; needsAttention: false
                    iconSource: "telegram"; hasMenu: true; itemIsMenu: false
                }
                ListElement {
                    itemKey: "k3"; itemId: "discord"; title: "Discord"
                    toolTipText: "Discord — 1 mention"; toolTipTitle: "Discord"; overlayIconSource: ""
                    status: "NeedsAttention"; needsAttention: true
                    iconSource: "discord"; hasMenu: true; itemIsMenu: false
                }
            }
            property var items: allItems
            signal menuRequestFinished(string key, int requestId, bool opened)
            property int menuRequestCounter: 0
            property var menuItems: []
            property string menuItemId: ""
            property int menuSerial: 0
            property var calls: []
            function nextMenuRequestId(): int { return ++menuRequestCounter }
            function activate(id: string, x: real, y: real): bool { calls.push("activate:" + id); return true }
            function secondaryActivate(id: string, x: real, y: real): bool { calls.push("secondary:" + id); return true }
            function contextMenu(id: string, x: real, y: real): bool { calls.push("contextMenu:" + id); return true }
            function scroll(id: string, delta: int, horizontal: bool): bool { calls.push("scroll:" + id); return true }
            function requestMenu(id: string, requestId: int): bool {
                calls.push("menu:" + id)
                menuItemId = id
                menuItems = [{ id: 1, separator: false, label: "Show", enabled: true, hasSubmenu: false, children: [] }]
                menuSerial += 1
                menuRequestFinished(id, requestId, true)
                return true
            }
            function triggerMenuItem(id: string, commandId: int): bool { calls.push("trigger:" + id + ":" + commandId); return true }
            function closeMenu(id: string, requestId: int): void { menuItemId = ""; menuItems = [] }
            function cancelPendingMenu(requestId: int): void {}
        }
    }

    function test_trayHiddenOverflowAndPerAppVisibility(): void {
        const tray = createTemporaryObject(trayOverflowMockComponent, test)
        const controls = createTemporaryObject(trayControlsComponent, test, { tray: tray })
        const view = createTemporaryObject(topBarComponent, test, {
            controls: controls,
            trayEnabled: true,
            trayItemModes: ({ discord: "hidden" })
        })
        verify(waitForRendering(view))

        const steamBtn = findChild(view, "topBarTrayItem-steam")
        const telegramBtn = findChild(view, "topBarTrayItem-telegram")
        const discordBtn = findChild(view, "topBarTrayItem-discord")
        const overflowBtn = findChild(view, "topBarTrayOverflowButton")
        const attentionDot = findChild(view, "topBarTrayOverflowAttentionDot")
        verify(steamBtn !== null && steamBtn.visible)
        verify(telegramBtn !== null && !telegramBtn.visible)
        verify(discordBtn !== null && !discordBtn.visible)
        verify(overflowBtn !== null && overflowBtn.visible)
        verify(attentionDot !== null && attentionDot.visible)

        // Clicking chevron opens the hidden-icons popup listing Passive + Hidden apps.
        const overflowPopup = findChild(view, "topBarTrayOverflowPopup")
        verify(overflowPopup !== null && !overflowPopup.visible)
        mouseClick(overflowBtn)
        tryVerify(() => overflowPopup.visible && view.trayOverflowContent !== null)

        const hiddenTelegram = findChild(view.trayOverflowContent, "topBarTrayHiddenItem-telegram")
        const hiddenDiscord = findChild(view.trayOverflowContent, "topBarTrayHiddenItem-discord")
        const hiddenSteam = findChild(view.trayOverflowContent, "topBarTrayHiddenItem-steam")
        verify(hiddenTelegram !== null && hiddenTelegram.visible)
        verify(hiddenDiscord !== null && hiddenDiscord.visible)
        verify(hiddenSteam !== null && !hiddenSteam.visible)

        // Left-clicking a hidden app activates it and closes the overflow popup.
        mouseClick(hiddenTelegram)
        compare(tray.calls, ["activate:k2"])
        tryVerify(() => !overflowPopup.openRequested)

        // Re-open overflow and right-click Discord to open its DBusMenu anchored to the chevron.
        mouseClick(overflowBtn)
        tryVerify(() => overflowPopup.visible && view.trayOverflowContent !== null)
        const hiddenDiscord2 = findChild(view.trayOverflowContent, "topBarTrayHiddenItem-discord")
        verify(hiddenDiscord2 !== null && hiddenDiscord2.visible)
        const menuPopup = findChild(view, "topBarTrayMenuPopup")
        mouseClick(hiddenDiscord2, hiddenDiscord2.width / 2, hiddenDiscord2.height / 2, Qt.RightButton)
        tryVerify(() => menuPopup.visible)
        compare(menuPopup.anchorItem, overflowBtn)
        verify(!overflowPopup.openRequested)

        // Quick-pinning from the overflow popup requests "shown" mode for that app.
        let requestedModes = []
        view.trayItemModeRequested.connect((appKey, mode) => requestedModes.push(appKey + "=" + mode))
        mouseClick(overflowBtn)
        tryVerify(() => overflowPopup.visible && view.trayOverflowContent !== null)
        const pinTelegram = findChild(view.trayOverflowContent, "topBarTrayHiddenPin-telegram")
        verify(pinTelegram !== null && pinTelegram.visible)
        mouseClick(pinTelegram)
        compare(requestedModes, ["telegram=shown"])

        // Pinning both hidden apps promotes them to the bar, hides the chevron and closes overflow.
        view.trayItemModes = ({ telegram: "shown", discord: "shown" })
        tryVerify(() => telegramBtn.visible && discordBtn.visible)
        verify(!overflowBtn.visible)
        verify(!overflowPopup.openRequested)
    }

    Component {
        id: keyboardLayoutMockComponent
        QtObject {
            property bool available: true
            property var layouts: [
                { index: 0, shortName: "latam", displayName: "", longName: "Español (latinoamericano)", badge: "LATAM", current: true },
                { index: 1, shortName: "us", displayName: "US", longName: "English (US)", badge: "US", current: false }
            ]
            property int layoutCount: layouts.length
            property int currentIndex: 0
            property string currentShortName: layouts[currentIndex] ? layouts[currentIndex].shortName : ""
            property string currentDisplayName: layouts[currentIndex] ? layouts[currentIndex].badge : ""
            property string currentLongName: layouts[currentIndex] ? layouts[currentIndex].longName : ""
            property var calls: []
            function setLayout(idx: int): bool {
                calls.push("set:" + idx)
                if (idx < 0 || idx >= layouts.length) return false
                currentIndex = idx
                layouts = layouts.map((entry, i) => Object.assign({}, entry, { current: i === idx }))
                return true
            }
            function switchToNextLayout(): bool {
                calls.push("next")
                return setLayout((currentIndex + 1) % layouts.length)
            }
            function switchToPreviousLayout(): bool {
                calls.push("prev")
                return setLayout((currentIndex + layouts.length - 1) % layouts.length)
            }
        }
    }

    Component {
        id: keyboardControlsComponent
        QtObject {
            property var keyboardLayout: null
            property var tray: null
            property var network: null
            property var bluetooth: null
            property var audio: null
            property var brightness: null
            property var media: null
            property var storage: null
            property var dnd: null
            property var clipboard: null
            property var energy: null
            property var clock: null
            property var telemetry: null
            property var desktops: null
            property var spectrum: null
            property var weather: null
        }
    }

    function test_keyboardLayoutIndicatorAndSwitcherBalloon(): void {
        const kb = createTemporaryObject(keyboardLayoutMockComponent, test)
        const controls = createTemporaryObject(keyboardControlsComponent, test, { keyboardLayout: kb })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-keyboard")
        verify(indicator !== null && indicator.visible)
        compare(indicator.text, "LATAM")

        // Left-clicking opens the layout selector balloon and lets the user pick English (US).
        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        const row1 = findChild(entryPopup.contentItem, "topBarKeyboardLayoutRow-1")
        verify(row1 !== null && row1.visible)
        mouseClick(row1)
        compare(kb.calls, ["set:1"])
        compare(indicator.text, "US")

        // Middle-click and scroll wheel switch directly without reopening the popup.
        mouseClick(indicator, indicator.width / 2, indicator.height / 2, Qt.MiddleButton)
        compare(kb.calls, ["set:1", "next", "set:0"])
        compare(indicator.text, "LATAM")

        mouseWheel(indicator, indicator.width / 2, indicator.height / 2, 0, -120)
        compare(kb.calls, ["set:1", "next", "set:0", "next", "set:1"])
        compare(indicator.text, "US")

        // Settings gear emits settingsModuleRequested("keyboard").
        let requestedModules = []
        view.settingsModuleRequested.connect(module => requestedModules.push(module))
        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        const settingsBtn = findChild(entryPopup.contentItem, "topBarKeyboardSettings")
        verify(settingsBtn !== null)
        mouseClick(settingsBtn)
        compare(requestedModules, ["keyboard"])

        // Automatic hides a single-layout host; Always show forces it visible; Hidden hides it.
        kb.layouts = [
            { index: 0, shortName: "latam", displayName: "", longName: "Español (latinoamericano)", badge: "LATAM", current: true }
        ]
        kb.layoutCount = 1
        kb.currentIndex = 0
        tryVerify(() => !indicator.visible)

        view.panelItemModes = ({ keyboard: "shown" })
        tryVerify(() => indicator.visible)

        view.panelItemModes = ({ keyboard: "hidden" })
        tryVerify(() => !indicator.visible)
    }

    Component {
        id: kdeConnectMockComponent
        QtObject {
            property bool available: true
            property var devices: [
                {
                    id: "pixel8", name: "Pixel 8", type: "smartphone", iconName: "smartphone",
                    paired: true, reachable: true, batteryCharge: 84, batteryCharging: false,
                    canPing: true, canRing: true, canBrowse: true
                },
                {
                    id: "tabs9", name: "Galaxy Tab", type: "tablet", iconName: "tablet",
                    paired: true, reachable: false, batteryCharge: -1, batteryCharging: false,
                    canPing: false, canRing: false, canBrowse: false
                }
            ]
            property int deviceCount: devices.length
            property int reachableCount: 1
            property string statusText: "Pixel 8 · 84%"
            property var calls: []
            function pingDevice(id: string): bool { calls.push("ping:" + id); return true }
            function ringDevice(id: string): bool { calls.push("ring:" + id); return true }
            function browseDevice(id: string): bool { calls.push("browse:" + id); return true }
        }
    }

    Component {
        id: kdeConnectControlsComponent
        QtObject {
            property var kdeConnect: null
            property bool kdeConnectAppAvailable: true
            property var keyboardLayout: null
            property var tray: null
            property var network: null
            property var bluetooth: null
            property var audio: null
            property var brightness: null
            property var media: null
            property var storage: null
            property var dnd: null
            property var clipboard: null
            property var energy: null
            property var clock: null
            property var telemetry: null
            property var desktops: null
            property var spectrum: null
            property var weather: null
        }
    }

    function test_kdeConnectIndicatorAndDeviceBalloon(): void {
        const kc = createTemporaryObject(kdeConnectMockComponent, test)
        const controls = createTemporaryObject(kdeConnectControlsComponent, test, { kdeConnect: kc })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-kdeconnect")
        verify(indicator !== null && indicator.visible)

        // Left-clicking opens the KDE Connect balloon with connected device actions.
        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))

        const pingBtn = findChild(entryPopup.contentItem, "topBarKdeConnectPing-pixel8")
        const ringBtn = findChild(entryPopup.contentItem, "topBarKdeConnectRing-pixel8")
        const browseBtn = findChild(entryPopup.contentItem, "topBarKdeConnectBrowse-pixel8")
        const offlinePing = findChild(entryPopup.contentItem, "topBarKdeConnectPing-tabs9")
        verify(pingBtn !== null && pingBtn.visible)
        verify(ringBtn !== null && ringBtn.visible)
        verify(browseBtn !== null && browseBtn.visible)
        verify(offlinePing !== null && !offlinePing.visible)

        mouseClick(pingBtn)
        compare(kc.calls, ["ping:pixel8"])

        // Re-open and test Ring, Browse, and Open KDE Connect app signal.
        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarKdeConnectRing-pixel8"))
        compare(kc.calls, ["ping:pixel8", "ring:pixel8"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarKdeConnectBrowse-pixel8"))
        compare(kc.calls, ["ping:pixel8", "ring:pixel8", "browse:pixel8"])

        let openAppCount = 0
        view.kdeConnectRequested.connect(() => { openAppCount++ })
        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarKdeConnectOpenApp"))
        compare(openAppCount, 1)

        // Automatic hides when reachableCount drops to 0; Always show pins it; Hidden hides it.
        kc.reachableCount = 0
        tryVerify(() => !indicator.visible)

        view.panelItemModes = ({ kdeconnect: "shown" })
        tryVerify(() => indicator.visible)

        view.panelItemModes = ({ kdeconnect: "hidden" })
        tryVerify(() => !indicator.visible)
    }

    Component {
        id: plasmaVaultMockComponent
        QtObject {
            property bool available: true
            property var vaults: [
                {
                    device: "/vault/work.enc", name: "Work", mountPoint: "/home/user/Vaults/Work",
                    status: 1, statusKey: "opened", statusText: "Unlocked", message: "",
                    isOpened: true, isClosed: false, isBusy: false, isDeviceMissing: false,
                    isError: false, isOfflineOnly: false
                },
                {
                    device: "/vault/taxes.enc", name: "Taxes", mountPoint: "/home/user/Vaults/Taxes",
                    status: 2, statusKey: "closed", statusText: "Locked", message: "",
                    isOpened: false, isClosed: true, isBusy: false, isDeviceMissing: false,
                    isError: false, isOfflineOnly: true
                }
            ]
            property int vaultCount: vaults.length
            property int openCount: 1
            property bool hasOpenVaults: openCount > 0
            property string statusText: "1 vault unlocked"
            property var calls: []
            function openVault(device: string): bool { calls.push("open:" + device); return true }
            function closeVault(device: string): bool { calls.push("close:" + device); return true }
            function forceCloseVault(device: string): bool { calls.push("forceClose:" + device); return true }
            function openVaultInFileManager(device: string): bool { calls.push("browse:" + device); return true }
            function configureVault(device: string): bool { calls.push("configure:" + device); return true }
            function requestNewVault(): bool { calls.push("new"); return true }
            function requestImportVault(): bool { calls.push("import"); return true }
            function closeAllVaults(): bool { calls.push("closeAll"); return true }
        }
    }

    Component {
        id: plasmaVaultControlsComponent
        QtObject {
            property var plasmaVault: null
            property var kdeConnect: null
            property var keyboardLayout: null
            property var tray: null
            property var network: null
            property var bluetooth: null
            property var audio: null
            property var brightness: null
            property var media: null
            property var storage: null
            property var dnd: null
            property var clipboard: null
            property var energy: null
            property var clock: null
            property var telemetry: null
            property var desktops: null
            property var spectrum: null
            property var weather: null
        }
    }

    function test_plasmaVaultIndicatorAndBalloon(): void {
        const pv = createTemporaryObject(plasmaVaultMockComponent, test)
        const controls = createTemporaryObject(plasmaVaultControlsComponent, test, { plasmaVault: pv })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-vault")
        verify(indicator !== null && indicator.visible)

        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))

        const browse0 = findChild(entryPopup.contentItem, "topBarVaultBrowse-0")
        const browse1 = findChild(entryPopup.contentItem, "topBarVaultBrowse-1")
        const toggle0 = findChild(entryPopup.contentItem, "topBarVaultToggle-0")
        const toggle1 = findChild(entryPopup.contentItem, "topBarVaultToggle-1")
        const config0 = findChild(entryPopup.contentItem, "topBarVaultConfigure-0")
        const lockAll = findChild(entryPopup.contentItem, "topBarVaultLockAll")
        const createBtn = findChild(entryPopup.contentItem, "topBarVaultCreate")
        const importBtn = findChild(entryPopup.contentItem, "topBarVaultImport")
        verify(browse0 !== null && browse0.visible)
        verify(browse1 !== null && !browse1.visible)
        verify(toggle0 !== null && toggle1 !== null && config0 !== null)
        verify(lockAll !== null && lockAll.visible)
        verify(createBtn !== null && importBtn !== null)

        mouseClick(browse0)
        compare(pv.calls, ["browse:/vault/work.enc"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultToggle-0"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultToggle-1"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc", "open:/vault/taxes.enc"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultConfigure-0"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc",
            "open:/vault/taxes.enc", "configure:/vault/work.enc"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultLockAll"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc",
            "open:/vault/taxes.enc", "configure:/vault/work.enc", "closeAll"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultCreate"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc",
            "open:/vault/taxes.enc", "configure:/vault/work.enc", "closeAll", "new"])

        mouseClick(indicator)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))
        mouseClick(findChild(entryPopup.contentItem, "topBarVaultImport"))
        compare(pv.calls, ["browse:/vault/work.enc", "close:/vault/work.enc",
            "open:/vault/taxes.enc", "configure:/vault/work.enc", "closeAll", "new", "import"])

        // Automatic hides when no vaults exist; Always show pins it; Hidden hides it.
        pv.vaults = []
        pv.openCount = 0
        tryVerify(() => !indicator.visible)

        view.panelItemModes = ({ vault: "shown" })
        tryVerify(() => indicator.visible)

        view.panelItemModes = ({ vault: "hidden" })
        tryVerify(() => !indicator.visible)
    }

    Component {
        id: cameraMockComponent
        QtObject {
            property bool available: true
            property bool hasCameras: true
            property bool inUse: false
            property int cameraCount: cameras.length
            property int activeCameraCount: inUse ? 1 : 0
            property var cameras: [
                {
                    id: 64, name: "Integrated Camera",
                    stateKey: inUse ? "running" : "suspended",
                    stateText: inUse ? "In use" : "Standby",
                    inUse: inUse
                }
            ]
            property var activeApps: inUse ? [{ id: 101, name: "Firefox" }] : []
            property string statusText: inUse ? "Integrated Camera in use" : "Integrated Camera · Idle"
        }
    }

    Component {
        id: cameraControlsComponent
        QtObject {
            property var camera: null
            property var printers: null
            property var keyLocks: null
            property var plasmaVault: null
            property var kdeConnect: null
            property var keyboardLayout: null
            property var tray: null
            property var network: null
            property var bluetooth: null
            property var audio: null
            property var brightness: null
            property var media: null
            property var storage: null
            property var dnd: null
            property var clipboard: null
            property var energy: null
            property var clock: null
            property var telemetry: null
            property var desktops: null
            property var spectrum: null
            property var weather: null
        }
    }

    function test_cameraPrivacyIndicatorAndBalloon(): void {
        const cam = createTemporaryObject(cameraMockComponent, test)
        const controls = createTemporaryObject(cameraControlsComponent, test, { camera: cam })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-camera")
        verify(indicator !== null)
        // Automatic stays hidden while no camera is active.
        verify(!indicator.visible)

        // When a camera activates, the indicator appears with its alert accent color.
        cam.inUse = true
        tryVerify(() => indicator.visible)
        compare(indicator.hasAccentColor, true)
        compare(indicator.iconName, "camera-on-symbolic")

        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))

        const row0 = findChild(entryPopup.contentItem, "topBarCameraRow-0")
        const appsSection = findChild(entryPopup.contentItem, "topBarCameraAppsSection")
        const app0 = findChild(entryPopup.contentItem, "topBarCameraApp-0")
        verify(row0 !== null && row0.visible)
        verify(appsSection !== null && appsSection.visible)
        verify(app0 !== null && app0.visible)

        // Turning camera off hides it in Automatic, pins it idle in Always show, hides in Hidden.
        entryPopup.close()
        cam.inUse = false
        tryVerify(() => !indicator.visible)

        view.panelItemModes = ({ camera: "shown" })
        tryVerify(() => indicator.visible)
        compare(indicator.hasAccentColor, false)
        compare(indicator.iconName, "camera-off-symbolic")

        view.panelItemModes = ({ camera: "hidden" })
        tryVerify(() => !indicator.visible)
    }

    function test_printersIndicatorAndBalloon(): void {
        const mockPrinters = Qt.createQmlObject(`
            import QtQuick
            QtObject {
                property bool available: true
                property bool hasPrinters: false
                property bool printing: false
                property bool hasError: false
                property int printerCount: 0
                property int activeJobCount: 0
                property bool queueAppAvailable: true
                property bool settingsAvailable: true
                property var printers: []
                property var jobs: []
                property string statusText: "No printers"
                property string lastError: ""
                property int refreshCalls: 0
                property string lastCancelled: ""
                function refresh() { refreshCalls += 1 }
                function cancelJob(printerName, jobId) {
                    lastCancelled = printerName + ":" + jobId
                    return true
                }
                function openQueue() { return true }
                function openSettings() { return true }
            }
        `, test)
        const controls = createTemporaryObject(cameraControlsComponent, test, { printers: mockPrinters })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-printers")
        verify(indicator !== null)
        // Automatic hides when no printers are configured.
        verify(!indicator.visible)

        // Adding a printer with an active job surfaces the indicator with accent tint.
        mockPrinters.hasPrinters = true
        mockPrinters.printerCount = 1
        mockPrinters.activeJobCount = 1
        mockPrinters.printing = true
        mockPrinters.statusText = "1 active job"
        mockPrinters.printers = [{
            name: "office-hp", displayName: "Office HP", location: "Floor 2",
            state: "printing", stateText: "Printing", stateReasons: "",
            isDefault: true, acceptingJobs: true, hasError: false
        }]
        mockPrinters.jobs = [{
            id: 7, printerName: "office-hp", title: "Report.pdf",
            user: "alice", state: "processing", stateText: "Printing", sizeBytes: 4096
        }]
        tryVerify(() => indicator.visible)
        compare(indicator.hasAccentColor, true)
        compare(indicator.iconName, "printer-symbolic")

        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))

        const row0 = findChild(entryPopup.contentItem, "topBarPrinterRow-0")
        const job0 = findChild(entryPopup.contentItem, "topBarPrintJobRow-0")
        const cancelBtn = findChild(entryPopup.contentItem, "topBarPrintJobCancel-0")
        verify(row0 !== null && row0.visible)
        verify(job0 !== null && job0.visible)
        verify(cancelBtn !== null && cancelBtn.visible)
        mouseClick(cancelBtn)
        compare(mockPrinters.lastCancelled, "office-hp:7")

        entryPopup.close()
        mockPrinters.hasError = true
        tryVerify(() => indicator.iconName === "printer-error-symbolic")

        view.panelItemModes = ({ printers: "hidden" })
        tryVerify(() => !indicator.visible)
        view.panelItemModes = ({ printers: "shown" })
        mockPrinters.hasPrinters = false
        mockPrinters.activeJobCount = 0
        tryVerify(() => indicator.visible)
        mockPrinters.destroy()
    }

    function test_keyLocksIndicatorAndBalloon(): void {
        const mockLocks = Qt.createQmlObject(`
            import QtQuick
            QtObject {
                property bool available: true
                property bool capsLock: false
                property bool numLock: false
                property bool anyLockOn: capsLock || numLock
                property string badgeText: capsLock && numLock ? "CAPS · NUM" : (capsLock ? "CAPS" : (numLock ? "NUM" : ""))
                property string statusText: anyLockOn ? "Locks active" : "Locks off"
                property string inputMethodName: "IBus"
                property bool inputMethodConfigAvailable: true
                property bool accessibilitySettingsAvailable: true
                property bool keyboardSettingsAvailable: true
                property int a11yCalls: 0
                function openInputMethodSettings() { return true }
                function openAccessibilitySettings() { a11yCalls += 1; return true }
                function openKeyboardSettings() { return true }
            }
        `, test)
        const controls = createTemporaryObject(cameraControlsComponent, test, { keyLocks: mockLocks })
        const view = createTemporaryObject(topBarComponent, test, { controls: controls })
        verify(waitForRendering(view))

        const indicator = findChild(view, "panelIndicator-keylocks")
        verify(indicator !== null)
        // Automatic keeps the panel clean (even when Num Lock or Caps Lock is on);
        // toggles appear via the transient centered KDE OSD instead.
        verify(!indicator.visible)
        mockLocks.numLock = true
        mockLocks.capsLock = true
        wait(0)
        verify(!indicator.visible)

        // Show in panel displays an icon-only KDE symbolic button (no NUM/CAPS text pill).
        view.panelItemModes = ({ keylocks: "shown" })
        tryVerify(() => indicator.visible)
        compare(indicator.showLabel, false)
        compare(indicator.iconName, "input-caps-on-symbolic")
        compare(indicator.hasAccentColor, true)

        mouseClick(indicator)
        const entryPopup = findChild(view, "topBarEntryPopup")
        verify(entryPopup !== null)
        tryCompare(entryPopup, "opened", true)
        verify(waitForRendering(entryPopup.contentItem))

        const capsChip = findChild(entryPopup.contentItem, "topBarCapsLockChip")
        const imStatus = findChild(entryPopup.contentItem, "topBarInputMethodStatus")
        const imIcon = findChild(entryPopup.contentItem, "topBarInputMethodSettings-icon")
        const a11yIcon = findChild(entryPopup.contentItem, "topBarDwellClickSettings-icon")
        const kbIcon = findChild(entryPopup.contentItem, "topBarKeyboardLocksSettings-icon")
        const imLabel = findChild(entryPopup.contentItem, "topBarInputMethodSettings-label")
        const a11yLabel = findChild(entryPopup.contentItem, "topBarDwellClickSettings-label")
        const kbLabel = findChild(entryPopup.contentItem, "topBarKeyboardLocksSettings-label")
        const dwellBtn = findChild(entryPopup.contentItem, "topBarDwellClickSettings")
        verify(capsChip !== null && capsChip.visible)
        verify(imStatus !== null && imStatus.text.indexOf("IBus") >= 0)
        verify(dwellBtn !== null && dwellBtn.visible)
        // All three action rows share the exact same leading icon size and vertical axis,
        // and literal PlainText preserves '&' instead of treating it as a mnemonic.
        verify(imIcon !== null && a11yIcon !== null && kbIcon !== null)
        verify(imLabel !== null && a11yLabel !== null && kbLabel !== null)
        compare(imIcon.width, a11yIcon.width)
        compare(a11yIcon.width, kbIcon.width)
        compare(imIcon.height, a11yIcon.height)
        compare(a11yIcon.height, kbIcon.height)
        compare(imIcon.mapToItem(entryPopup.contentItem, 0, 0).x,
                a11yIcon.mapToItem(entryPopup.contentItem, 0, 0).x)
        compare(a11yIcon.mapToItem(entryPopup.contentItem, 0, 0).x,
                kbIcon.mapToItem(entryPopup.contentItem, 0, 0).x)
        compare(imLabel.mapToItem(entryPopup.contentItem, 0, 0).x,
                a11yLabel.mapToItem(entryPopup.contentItem, 0, 0).x)
        compare(a11yLabel.mapToItem(entryPopup.contentItem, 0, 0).x,
                kbLabel.mapToItem(entryPopup.contentItem, 0, 0).x)
        compare(a11yLabel.text, "Accessibility & Dwell Clicking")
        mouseClick(dwellBtn)
        compare(mockLocks.a11yCalls, 1)

        entryPopup.close()
        mockLocks.capsLock = false
        tryVerify(() => indicator.iconName === "input-keyboard-symbolic")
        compare(indicator.hasAccentColor, false)

        view.panelItemModes = ({ keylocks: "hidden" })
        tryVerify(() => !indicator.visible)
        mockLocks.destroy()
    }

    Component {
        id: delayedWeatherProviderComponent
        QtObject {
            property bool defaultCelsius: true
            property bool searching: false
            property var searchResults: []
            property string searchError: ""
            property bool loadingForecast: false
            property string forecastError: ""
            property var forecast: ({ valid: false })
            property int fetchCalls: 0
            property string lastRequestedKey: ""
            function searchLocations(query) {
                searching = true
            }
            function clearSearch() {
                searching = false
                searchResults = []
                searchError = ""
            }
            function clearForecast() {
                loadingForecast = false
                forecast = ({ valid: false })
                forecastError = ""
            }
            function fetchForecast(lat, lon, celsius) {
                fetchCalls += 1
                lastRequestedKey = Number(lat).toFixed(4) + "," + Number(lon).toFixed(4) + ":" + (celsius ? "c" : "f")
                loadingForecast = true
                forecastError = ""
            }
            function resolveForecast(temp, keyOverride) {
                loadingForecast = false
                forecastError = ""
                forecast = {
                    valid: true,
                    fetchKey: keyOverride !== undefined ? keyOverride : lastRequestedKey,
                    temperature: temp,
                    highTemp: temp + 4,
                    lowTemp: temp - 3,
                    iconName: "weather-clear",
                    conditionKey: "clear",
                    daily: [
                        { dayOfWeek: 1, iconName: "weather-clear", conditionKey: "clear", highTemp: temp + 4, lowTemp: temp - 3 },
                        { dayOfWeek: 2, iconName: "weather-clouds", conditionKey: "cloudy", highTemp: temp + 2, lowTemp: temp - 2 },
                        { dayOfWeek: 3, iconName: "weather-showers", conditionKey: "rain", highTemp: temp, lowTemp: temp - 4 }
                    ]
                }
            }
            function failForecast() {
                loadingForecast = false
                forecastError = "network-error"
            }
        }
    }

    Component {
        id: weatherServiceFixtureComponent
        PunchiWeatherService {}
    }

    Component {
        id: weatherSettingsFixtureComponent
        QtObject {
            property var topBarWeatherLocation: ({ configured: false })
            property string topBarWeatherUnit: "celsius"
        }
    }

    function test_weatherCenteredBusyIndicatorAndForecastIdentity(): void {
        const provider = createTemporaryObject(delayedWeatherProviderComponent, test)
        const settings = createTemporaryObject(weatherSettingsFixtureComponent, test)
        settings.topBarWeatherUnit = "celsius"
        settings.topBarWeatherLocation = {
            configured: true,
            name: "Santiago",
            admin1: "Región Metropolitana",
            country: "Chile",
            displayName: "Santiago, Chile",
            latitude: -33.4489,
            longitude: -70.6693
        }
        const service = createTemporaryObject(weatherServiceFixtureComponent, test, {
            provider: provider,
            settings: settings
        })
        const controls = createTemporaryObject(cameraControlsComponent, test, { weather: service })
        const view = createTemporaryObject(topBarComponent, test, {
            controls: controls,
            reducedMotion: false
        })
        verify(waitForRendering(view))

        // Open the Clock Balloon on Dashboard tab while forecast is still pending.
        const clockBtn = findChild(view, "topBarClock")
        verify(clockBtn !== null)
        mouseClick(clockBtn)
        const popup = findChild(view, "topBarCalendarPopup")
        verify(popup !== null)
        tryCompare(popup, "opened", true)
        verify(waitForRendering(popup.contentItem))

        // Trigger initial forecast load cleanly and inspect busy indicator.
        service.refresh(true)
        compare(service.loadingForecast, true)
        compare(service.hasForecast, false)

        const body = findChild(popup.contentItem, "clockDashboardWeatherBody")
        const busy = findChild(popup.contentItem, "clockDashboardWeatherBusy")
        const conditionLabel = findChild(popup.contentItem, "clockDashboardWeatherCondition")
        verify(body !== null && busy !== null && conditionLabel !== null)
        verify(waitForRendering(popup.contentItem))

        // Centered within 1 logical pixel; no duplicate Updating... label visible.
        compare(busy.visible, true)
        compare(conditionLabel.visible, false)
        const center = busy.mapToItem(body, busy.width / 2, busy.height / 2)
        verify(Math.abs(center.x - body.width / 2) <= 1.0)
        verify(Math.abs(center.y - body.height / 2) <= 1.0)

        // Reduced motion switches to static fallback immediately.
        view.reducedMotion = true
        compare(busy.spinning, false)
        compare(busy.staticFallbackVisible, true)
        view.reducedMotion = false

        // Switching to Performance tab stops busy indicator immediately.
        const perfTab = findChild(popup.contentItem, "clockBalloonTab-performance")
        verify(perfTab !== null)
        mouseClick(perfTab)
        compare(busy.visible, false)
        compare(busy.spinning, false)

        // Returning to Dashboard resumes busy indicator while request is still pending.
        const dashTab = findChild(popup.contentItem, "clockBalloonTab-dashboard")
        mouseClick(dashTab)
        compare(busy.visible, true)

        // Forecast arrives: busy stops and forecast renders.
        provider.resolveForecast(22)
        compare(service.hasForecast, true)
        compare(busy.visible, false)
        compare(conditionLabel.visible, true)
        compare(service.temperature, 22)

        // Refreshing the SAME city & unit keeps existing forecast visible (no busy overlay).
        service.refresh(true)
        compare(service.loadingForecast, true)
        compare(service.hasForecast, true)
        compare(busy.visible, false)
        provider.resolveForecast(23)
        compare(service.temperature, 23)

        // Switching unit (°C -> °F) invalidates stale Celsius forecast immediately and shows busy.
        settings.topBarWeatherUnit = "fahrenheit"
        tryCompare(service, "loadingForecast", true)
        compare(service.hasForecast, false)
        compare(busy.visible, true)
        provider.resolveForecast(73)
        compare(service.hasForecast, true)
        compare(busy.visible, false)
        compare(service.temperature, 73)

        // Switching to a different city also invalidates stale forecast until new city resolves.
        settings.topBarWeatherLocation = {
            configured: true,
            name: "Valdivia",
            admin1: "Los Ríos",
            country: "Chile",
            displayName: "Valdivia, Chile",
            latitude: -39.8142,
            longitude: -73.2459
        }
        tryCompare(service, "loadingForecast", true)
        compare(service.hasForecast, false)
        compare(busy.visible, true)

        // Error ends busy immediately and shows retry; Retry re-enters busy loading.
        provider.failForecast()
        compare(busy.visible, false)
        const errorRow = findChild(popup.contentItem, "clockDashboardWeatherErrorRow")
        const retryBtn = findChild(popup.contentItem, "clockDashboardWeatherRetry")
        verify(errorRow !== null && errorRow.visible && retryBtn !== null)
        tryVerify(() => retryBtn.width > 0 && retryBtn.height > 0)
        verify(waitForRendering(popup.contentItem))
        wait(Kirigami.Units.shortDuration + 50)
        mouseClick(retryBtn)
        compare(busy.visible, true)

        // Closing popup stops busy indicator immediately during 1-second loader retention.
        popup.close()
        tryCompare(busy, "visible", false)
        compare(busy.spinning, false)
    }

    function test_cityPickerDropdownKeepsDashboardGeometryStableAndHandlesWidthsAndNames(): void {
        const makeWeather = function() {
            return Qt.createQmlObject(`
                import QtQuick
                QtObject {
                    property bool configured: true
                    property bool hasForecast: true
                    property bool loadingForecast: false
                    property string forecastError: ""
                    property bool searching: false
                    property string searchError: ""
                    property string resultsQuery: ""
                    property var searchResults: []
                    property var location: ({
                        configured: true,
                        name: "San Pedro de la Paz",
                        admin1: "Biobío",
                        country: "Chile",
                        displayName: "San Pedro de la Paz, Chile",
                        latitude: -36.8408,
                        longitude: -73.1031
                    })
                    property string cityName: "San Pedro de la Paz"
                    property int temperature: 17
                    property int highTemp: 21
                    property int lowTemp: 11
                    property string temperatureText: "17°"
                    property string conditionLabel: "Partly cloudy"
                    property string conditionKey: "partly-cloudy"
                    property string iconName: "weather-few-clouds"
                    property var dailyForecast: []
                    property string unitMode: "system"
                    property bool useFahrenheit: false
                    property string lastQuery: ""
                    property int searchCalls: 0
                    property int clearSearchCalls: 0
                    property var selectedLocation: null
                    function searchLocations(query) {
                        lastQuery = query
                        searchCalls += 1
                    }
                    function selectLocation(entry) {
                        selectedLocation = entry
                        location = entry
                        cityName = String(entry.name || entry.displayName || "")
                        configured = true
                        searchResults = []
                    }
                    function clearSearch() {
                        clearSearchCalls += 1
                        searchResults = []
                        searching = false
                        searchError = ""
                        resultsQuery = ""
                    }
                    function clearLocation() {
                        configured = false
                        hasForecast = false
                        cityName = ""
                        location = ({})
                    }
                }
            `, test)
        }

        const longCities = [
            { name: "San Pedro de la Paz", admin1: "Biobío", country: "Chile", latitude: -36.8408, longitude: -73.1031 },
            { name: "Santiago", admin1: "Región Metropolitana", country: "Chile", latitude: -33.4489, longitude: -70.6693 },
            { name: "Santiago", admin1: "Galicia", country: "Spain", latitude: 42.8782, longitude: -8.5448 },
            { name: "Reykjavík", admin1: "", country: "Iceland", latitude: 64.1466, longitude: -21.9426 },
            { name: "Singapore", admin1: "", country: "Singapore", latitude: 1.3521, longitude: 103.8198 },
            { name: "Puerto Montt", admin1: "Los Lagos", country: "Chile", latitude: -41.4693, longitude: -72.9424 },
            { name: "Valparaíso", admin1: "Valparaíso", country: "Chile", latitude: -33.0472, longitude: -71.6127 },
            { name: "Concepción", admin1: "Biobío", country: "Chile", latitude: -36.8270, longitude: -73.0498 }
        ]

        // 1) Verify standalone widths (42, 30, 22 gridUnits): 0 loaded forms at rest,
        //    stable Dashboard geometry (<= 1px), and clamped drop-down bounds.
        const widths = [42, 30, 22]
        for (let i = 0; i < widths.length; i++) {
            const weather = makeWeather()
            const balloon = createTemporaryObject(balloonComponent, test, {
                width: Kirigami.Units.gridUnit * widths[i],
                weather: weather,
                hostActive: true,
                reducedMotion: true
            })
            verify(balloon !== null)
            verify(waitForRendering(balloon))

            const dashboard = findChild(balloon, "clockDashboardTab")
            const weatherCard = findChild(balloon, "clockDashboardWeatherCard")
            const calendarCard = findChild(balloon, "clockDashboardCalendarCard")
            const loader = findChild(balloon, "clockDashboardWeatherPickerLoader")
            const overlay = findChild(balloon, "clockDashboardWeatherPickerOverlay")
            verify(dashboard !== null && weatherCard !== null && calendarCard !== null)
            verify(loader !== null && overlay !== null)

            // 0 loaded forms at rest
            compare(loader.active, false)
            compare(loader.item, null)
            compare(findChild(balloon, "clockDashboardWeatherDrawer"), null)

            const baseWeatherHeight = weatherCard.height
            const baseDashboardHeight = dashboard.height
            const baseCalendarY = calendarCard.y

            const editTrigger = findChild(balloon, "clockDashboardWeatherEditLocation")
            const compactTrigger = findChild(balloon, "clockDashboardWeatherEditLocationCompact")
            const trigger = (editTrigger && editTrigger.visible) ? editTrigger : compactTrigger
            verify(trigger !== null && trigger.visible)
            mouseClick(trigger)
            tryCompare(loader, "active", true)
            verify(loader.item !== null)
            wait(0)

            const drawer = findChild(overlay, "clockDashboardWeatherDrawer")
            const scrim = findChild(overlay, "clockDashboardWeatherPickerScrim")
            const closeBtn = findChild(drawer, "clockDashboardWeatherPickerClose")
            verify(drawer !== null && scrim !== null && closeBtn !== null && closeBtn.visible)
            // Theme-aware flat translucent scrim (no offscreen blur).
            compare(scrim.visible, true)
            verify(scrim.color.a > 0.2 && scrim.color.a < 0.7)
            // Centered within overlay bounds (clamped safely on narrow widths).
            verify(drawer.x >= 0)
            verify(drawer.y >= 0)
            verify(drawer.x + drawer.width <= overlay.width + 1)
            verify(drawer.y + drawer.height <= overlay.height + 1)
            const expectedX = Math.max(drawer.edgeMargin, (overlay.width - drawer.width) / 2)
            const expectedY = Math.max(drawer.edgeMargin, (overlay.height - drawer.height) / 2)
            verify(Math.abs(drawer.x - expectedX) <= 2)
            verify(Math.abs(drawer.y - expectedY) <= 2)
            if (widths[i] === 42)
                verify(drawer.width > weatherCard.width)

            // Dashboard geometry remains unchanged while open, searching, and showing 0/1/8 results.
            verify(Math.abs(weatherCard.height - baseWeatherHeight) <= 1)
            verify(Math.abs(dashboard.height - baseDashboardHeight) <= 1)
            verify(Math.abs(calendarCard.y - baseCalendarY) <= 1)

            // Searching shows shared PunchiBusyIndicator while keeping input enabled.
            const input = findChild(drawer, "clockDashboardWeatherSearchInput")
            const searchBusy = findChild(drawer, "clockDashboardWeatherSearchBusy")
            verify(input !== null && searchBusy !== null)
            weather.searching = true
            wait(0)
            compare(searchBusy.visible, true)
            compare(input.enabled, true)
            verify(Math.abs(weatherCard.height - baseWeatherHeight) <= 1)
            verify(Math.abs(dashboard.height - baseDashboardHeight) <= 1)

            // 0 results, 1 result, and 8 results keep Dashboard geometry stable and drawer clamped.
            weather.searching = false
            weather.searchResults = []
            wait(0)
            verify(Math.abs(dashboard.height - baseDashboardHeight) <= 1)

            weather.searchResults = [longCities[0]]
            wait(0)
            verify(Math.abs(dashboard.height - baseDashboardHeight) <= 1)

            weather.searchResults = longCities
            wait(0)
            verify(Math.abs(weatherCard.height - baseWeatherHeight) <= 1)
            verify(Math.abs(dashboard.height - baseDashboardHeight) <= 1)
            verify(Math.abs(calendarCard.y - baseCalendarY) <= 1)
            verify(drawer.x >= 0 && drawer.y >= 0)
            verify(drawer.x + drawer.width <= overlay.width + 1)
            verify(drawer.y + drawer.height <= overlay.height + 1)

            // Verify structured 2-line rendering, duplicate disambiguation, missing region,
            // current full location readout, single scrollbar, and stale resultsQuery rejection on 42gu pass.
            if (widths[i] === 42) {
                const outerScroll = findChild(drawer, "clockDashboardWeatherPickerScroll")
                verify(outerScroll !== null)
                compare(outerScroll.interactive, false)
                const currentLoc = findChild(drawer, "clockDashboardWeatherCurrentLocation")
                verify(currentLoc !== null && currentLoc.visible)
                compare(currentLoc.text, "San Pedro de la Paz · Biobío · Chile")

                const row0 = findChild(drawer, "clockDashboardWeatherResult-0")
                const name0 = findChild(drawer, "clockDashboardWeatherResultName-0")
                const reg0 = findChild(drawer, "clockDashboardWeatherResultRegion-0")
                compare(name0.text, "San Pedro de la Paz")
                compare(reg0.text, "Biobío · Chile")
                compare(row0.Accessible.name, "San Pedro de la Paz, Biobío · Chile")

                const reg1 = findChild(drawer, "clockDashboardWeatherResultRegion-1")
                const reg2 = findChild(drawer, "clockDashboardWeatherResultRegion-2")
                compare(reg1.text, "Región Metropolitana · Chile")
                compare(reg2.text, "Galicia · Spain")

                const reg3 = findChild(drawer, "clockDashboardWeatherResultRegion-3")
                compare(reg3.visible, true)
                compare(reg3.text, "Iceland")

                // Singapore has no admin1 and country === name -> secondary line hidden.
                const reg4 = findChild(drawer, "clockDashboardWeatherResultRegion-4")
                compare(reg4.visible, false)

                // Stale resultsQuery is rejected when a newer query was submitted.
                input.text = "San"
                drawer.submitSearch(true)
                weather.resultsQuery = "old-query"
                wait(0)
                compare(drawer.searchResults.length, 0)
                weather.resultsQuery = "San"
                wait(0)
                compare(drawer.searchResults.length, 8)

                // Keyboard navigation Down/Down/Enter selects second result with coordinates intact.
                input.forceActiveFocus()
                keyClick(Qt.Key_Down)
                keyClick(Qt.Key_Down)
                compare(drawer.selectedResultIndex, 1)
                keyClick(Qt.Key_Return)
                tryCompare(loader, "active", false)
                compare(loader.item, null)
                verify(weather.selectedLocation !== null)
                compare(weather.selectedLocation.name, "Santiago")
                compare(weather.selectedLocation.admin1, "Región Metropolitana")
                compare(weather.selectedLocation.latitude, -33.4489)
                compare(weather.selectedLocation.longitude, -70.6693)
            } else {
                // Tab switch closes and unloads picker cleanly.
                balloon.currentTab = 1
                tryCompare(loader, "active", false)
                compare(loader.item, null)
            }
            balloon.destroy()
            weather.destroy()
        }

        // 2) Full TopBarView integration: 2-step Escape and backdrop no-click-through.
        const visibleEditTrigger = function(scope) {
            const fullBtn = findChild(scope, "clockDashboardWeatherEditLocation")
            const compactBtn = findChild(scope, "clockDashboardWeatherEditLocationCompact")
            return (fullBtn && fullBtn.visible) ? fullBtn : compactBtn
        }
        const viewWeather = makeWeather()
        const viewControls = createTemporaryObject(cameraControlsComponent, test, { weather: viewWeather })
        const view = createTemporaryObject(topBarComponent, test, {
            width: 1280,
            height: 760,
            controls: viewControls,
            reducedMotion: true
        })
        verify(view !== null)
        verify(waitForRendering(view))

        const clockBtn = findChild(view, "topBarClock")
        const popup = findChild(view, "topBarCalendarPopup")
        verify(clockBtn !== null && popup !== null)
        mouseClick(clockBtn)
        tryCompare(popup, "opened", true)
        verify(waitForRendering(popup.contentItem))

        const loader = findChild(popup.contentItem, "clockDashboardWeatherPickerLoader")
        const overlay = findChild(popup.contentItem, "clockDashboardWeatherPickerOverlay")
        const editBtn = visibleEditTrigger(popup.contentItem)
        verify(loader !== null && overlay !== null && editBtn !== null && editBtn.visible)
        compare(loader.active, false)

        mouseClick(editBtn)
        tryCompare(loader, "active", true)
        compare(popup.escapeOwnedByChild, true)
        const searchInput = findChild(overlay, "clockDashboardWeatherSearchInput")
        verify(searchInput !== null)
        tryCompare(searchInput, "activeFocus", true)

        // 1st Escape dismisses drop-down, restores focus to trigger, keeps clock popup open.
        keyClick(Qt.Key_Escape)
        tryCompare(loader, "active", false)
        compare(loader.item, null)
        compare(popup.opened, true)
        compare(popup.escapeOwnedByChild, false)
        tryCompare(editBtn, "activeFocus", true)

        // 2nd Escape closes the outer clock popup.
        keyClick(Qt.Key_Escape)
        tryCompare(popup, "opened", false)

        // Re-open, open picker, click backdrop over Performance tab: closes picker without
        // switching tabs (no click-through).
        mouseClick(clockBtn)
        tryCompare(popup, "opened", true)
        verify(waitForRendering(popup.contentItem))
        const editBtn2 = visibleEditTrigger(popup.contentItem)
        const loader2 = findChild(popup.contentItem, "clockDashboardWeatherPickerLoader")
        const backdrop2 = findChild(popup.contentItem, "clockDashboardWeatherPickerBackdrop")
        const dashboard2 = findChild(popup.contentItem, "clockDashboardTab")
        const perfTabBtn = findChild(popup.contentItem, "clockBalloonTab-performance")
        const desktopsTabBtn = findChild(popup.contentItem, "clockBalloonTab-desktops")
        verify(editBtn2 !== null && editBtn2.visible && loader2 !== null && backdrop2 !== null
            && dashboard2 !== null && perfTabBtn !== null && desktopsTabBtn !== null)

        mouseClick(editBtn2)
        tryCompare(loader2, "active", true)
        wait(0)
        const drawer2 = findChild(popup.contentItem, "clockDashboardWeatherDrawer")
        verify(drawer2 !== null)
        // Pick an underlying tab button that is not covered by the drawer itself so the
        // backdrop receives the click and blocks click-through to the underlying tab button.
        const targetTab = (drawer2.x + drawer2.width < backdrop2.width - 16) ? desktopsTabBtn : perfTabBtn
        const pt = targetTab.mapToItem(backdrop2, targetTab.width / 2, targetTab.height / 2)
        verify(pt.x < drawer2.x || pt.x > drawer2.x + drawer2.width
            || pt.y < drawer2.y || pt.y > drawer2.y + drawer2.height)
        mouseClick(backdrop2, pt.x, pt.y)
        tryCompare(loader2, "active", false)
        compare(loader2.item, null)
        compare(dashboard2.visible, true)
        compare(targetTab.checked, false)
        compare(popup.opened, true)

        // Clicking explicit Close (x) button dismisses picker and restores focus to trigger.
        mouseClick(editBtn2)
        tryCompare(loader2, "active", true)
        const closeBtn2 = findChild(popup.contentItem, "clockDashboardWeatherPickerClose")
        verify(closeBtn2 !== null && closeBtn2.visible)
        compare(closeBtn2.role, "close")
        compare(closeBtn2.fallbackIconName, "window-close")
        compare(closeBtn2.text, "")
        compare(closeBtn2.display, AbstractButton.IconOnly)
        mouseClick(closeBtn2)
        tryCompare(loader2, "active", false)
        compare(loader2.item, null)
        compare(popup.opened, true)
        tryCompare(editBtn2, "activeFocus", true)
        popup.close()
        viewWeather.destroy()
    }

    function test_cityPickerTwentyCyclesReleaseFormDelegatesAndTimers(): void {
        const weather = Qt.createQmlObject(`
            import QtQuick
            QtObject {
                property bool configured: true
                property bool hasForecast: true
                property bool loadingForecast: false
                property string forecastError: ""
                property bool searching: false
                property string searchError: ""
                property string resultsQuery: ""
                property var searchResults: []
                property var location: ({
                    configured: true,
                    name: "Santiago",
                    admin1: "Región Metropolitana",
                    country: "Chile",
                    latitude: -33.4489,
                    longitude: -70.6693
                })
                property string cityName: "Santiago"
                property int temperature: 20
                property int highTemp: 24
                property int lowTemp: 12
                property string temperatureText: "20°"
                property string conditionLabel: "Clear"
                property string conditionKey: "clear"
                property string iconName: "weather-clear"
                property var dailyForecast: []
                property string unitMode: "system"
                property bool useFahrenheit: false
                function searchLocations(query) {
                    resultsQuery = query
                    searching = false
                }
                function selectLocation(entry) { location = entry }
                function clearSearch() { searchResults = []; searching = false; resultsQuery = "" }
                function clearLocation() {}
            }
        `, test)
        const eightCities = []
        for (let i = 0; i < 8; i++) {
            eightCities.push({
                name: "City " + i,
                admin1: "Region " + i,
                country: "Country " + i,
                latitude: -30 - i,
                longitude: -70 - i
            })
        }

        const balloon = createTemporaryObject(balloonComponent, test, {
            width: Kirigami.Units.gridUnit * 42,
            weather: weather,
            hostActive: true,
            reducedMotion: true
        })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const loader = findChild(balloon, "clockDashboardWeatherPickerLoader")
        const overlay = findChild(balloon, "clockDashboardWeatherPickerOverlay")
        const fullBtn = findChild(balloon, "clockDashboardWeatherEditLocation")
        const compactBtn = findChild(balloon, "clockDashboardWeatherEditLocationCompact")
        const editBtn = (fullBtn && fullBtn.visible) ? fullBtn : compactBtn
        verify(loader !== null && overlay !== null && editBtn !== null && editBtn.visible)

        let firstOpenMs = -1
        for (let cycle = 0; cycle < 20; cycle++) {
            const t0 = Date.now()
            mouseClick(editBtn)
            tryCompare(loader, "active", true)
            verify(loader.item !== null)
            if (cycle === 0)
                firstOpenMs = Date.now() - t0

            const drawer = findChild(overlay, "clockDashboardWeatherDrawer")
            const input = findChild(drawer, "clockDashboardWeatherSearchInput")
            verify(drawer !== null && input !== null)
            input.text = "Ci"
            drawer.submitSearch(true)
            weather.searchResults = eightCities
            wait(0)
            verify(findChild(overlay, "clockDashboardWeatherResult-7") !== null)

            drawer.dismiss(false)
            tryCompare(loader, "active", false)
            compare(loader.item, null)
            tryVerify(() => findChild(overlay, "clockDashboardWeatherDrawer") === null)
            compare(findChild(overlay, "clockDashboardWeatherResult-0"), null)
            compare(findChild(overlay, "clockDashboardWeatherResult-7"), null)
        }
        console.log("Punchi city picker first-open latency (ms):", firstOpenMs)
        verify(firstOpenMs >= 0)
        weather.destroy()
    }

    function test_tabBarSettingsButtonRoutesContextualSectionAndKeepsFocus(): void {
        const balloon = createTemporaryObject(balloonComponent, test)
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const tabBar = findChild(balloon, "clockBalloonTabBar")
        const gear = findChild(balloon, "clockBalloonSettingsButton")
        const tooltip = findChild(gear, "clockBalloonSettingsTooltip")
        const dashTab = findChild(balloon, "clockBalloonTab-dashboard")
        const perfTab = findChild(balloon, "clockBalloonTab-performance")
        const mediaTab = findChild(balloon, "clockBalloonTab-media")
        const deskTab = findChild(balloon, "clockBalloonTab-desktops")
        verify(tabBar !== null && gear !== null && tooltip !== null)
        compare(gear.Accessible.role, Accessible.Button)
        compare(gear.display, AbstractButton.IconOnly)
        fuzzyCompare(gear.height, tabBar.height, 2)
        // Tabs stay side-by-side inside the tab bar capsule, separated from the framed gear button.
        verify(dashTab.x < perfTab.x && perfTab.x < mediaTab.x && mediaTab.x < deskTab.x)
        verify(tabBar.x + tabBar.width < gear.x)

        const emitted = []
        balloon.settingsRequested.connect(function(section) { emitted.push(section) })
        // Framed header gear always opens the start of Dashboard & Media from every tab.
        for (const tab of [0, 1, 2, 3]) {
            balloon.currentTab = tab
            compare(gear.Accessible.name, "Dashboard settings")
            compare(tooltip.text, "Dashboard settings")
            const before = emitted.length
            mouseClick(gear)
            compare(emitted.length, before + 1)
            compare(emitted[emitted.length - 1], "dashboard")
        }

        // Hovering the header gear does not steal keyboard focus from the active tab.
        dashTab.forceActiveFocus(Qt.TabFocusReason)
        verify(dashTab.activeFocus)
        mouseMove(gear)
        verify(dashTab.activeFocus)
        verify(!gear.activeFocus)

        // Keyboard Space and Return activate the header gear button.
        balloon.currentTab = 2
        gear.forceActiveFocus(Qt.TabFocusReason)
        verify(gear.activeFocus)
        const beforeKeys = emitted.length
        keyClick(Qt.Key_Space)
        compare(emitted.length, beforeKeys + 1)
        compare(emitted[emitted.length - 1], "dashboard")
        balloon.currentTab = 0
        keyClick(Qt.Key_Return)
        compare(emitted.length, beforeKeys + 2)
        compare(emitted[emitted.length - 1], "dashboard")

        // No redundant settings gear sits inside the Media tab.
        balloon.currentTab = 2
        verify(waitForRendering(balloon))
        const mediaTabItem = findChild(balloon, "clockMediaTab")
        verify(findChild(mediaTabItem, "clockMediaSettingsButton") === null)
    }

    function test_tabBarLabelsAreCenteredAndEqualWidth() {
        const balloon = createTemporaryObject(balloonComponent, test, { width: 620 })
        verify(balloon !== null)
        verify(waitForRendering(balloon))

        const tabIds = [
            "clockBalloonTab-dashboard",
            "clockBalloonTab-performance",
            "clockBalloonTab-media",
            "clockBalloonTab-desktops"
        ]
        const widths = []
        for (let i = 0; i < tabIds.length; ++i) {
            const btn = findChild(balloon, tabIds[i])
            const lbl = findChild(btn, tabIds[i] + "-label")
            verify(btn !== null && lbl !== null)
            widths.push(btn.width)
            const lblPos = lbl.mapToItem(btn, 0, 0)
            const lblCenter = lblPos.x + lbl.width / 2
            const btnCenter = btn.width / 2
            verify(Math.abs(lblCenter - btnCenter) <= 1.5)
        }
        const minW = Math.min.apply(null, widths)
        const maxW = Math.max.apply(null, widths)
        verify(maxW - minW <= 2)
    }
}
