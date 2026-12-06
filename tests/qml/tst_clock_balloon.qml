// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtTest
import org.kde.kirigami as Kirigami
import "../../config"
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
