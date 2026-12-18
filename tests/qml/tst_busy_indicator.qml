// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtTest
import org.kde.kirigami as Kirigami
import "../../components"

TestCase {
    id: test
    name: "BusyIndicator"
    when: windowShown
    visible: true
    width: 360
    height: 240

    Component {
        id: hostFixture
        Item {
            id: host
            width: 240
            height: 160
            property int clicks: 0
            property alias busy: indicator
            property alias behindButton: btn
            Button {
                id: btn
                objectName: "behindButton"
                anchors.centerIn: parent
                text: "Click through"
                onClicked: host.clicks += 1
            }
            PunchiBusyIndicator {
                id: indicator
                objectName: "testBusy"
                anchors.fill: parent
                statusText: "Loading test content"
            }
        }
    }

    Component {
        id: pairFixture
        Row {
            width: 200
            height: 80
            property alias first: one
            property alias second: two
            PunchiBusyIndicator {
                id: one
                width: 100
                height: 80
                statusText: "First loading"
            }
            PunchiBusyIndicator {
                id: two
                width: 100
                height: 80
                statusText: "Second loading"
            }
        }
    }

    function test_truthTableMotionFallbackFocusAndPassthrough(): void {
        const host = createTemporaryObject(hostFixture, test)
        verify(waitForRendering(host))
        const busy = host.busy
        const spinner = findChild(busy, "busySpinner")
        const fallback = findChild(busy, "busyStaticFallback")
        verify(spinner !== null && fallback !== null)

        // Idle: hidden, not spinning, accessible ignored.
        compare(busy.visible, false)
        compare(busy.spinning, false)
        compare(spinner.running, false)
        compare(fallback.visible, false)
        compare(busy.Accessible.ignored, true)

        // Waiting + hostActive + motion enabled: spinner runs if theme allows motion.
        busy.waiting = true
        busy.hostActive = true
        busy.reducedMotion = false
        compare(busy.visible, true)
        compare(busy.Accessible.ignored, false)
        compare(busy.Accessible.name, "Loading test content")
        compare(spinner.Accessible.ignored, true)
        compare(fallback.Accessible.ignored, true)
        if (Kirigami.Units.longDuration > 1) {
            compare(busy.spinning, true)
            compare(spinner.running, true)
            compare(fallback.visible, false)
        } else {
            compare(busy.spinning, false)
            compare(spinner.running, false)
            compare(fallback.visible, true)
        }

        // Toggling reducedMotion mid-request switches immediately to static fallback.
        busy.reducedMotion = true
        compare(busy.visible, true)
        compare(busy.spinning, false)
        compare(spinner.running, false)
        compare(fallback.visible, true)

        // Hiding hostActive stops immediately even while waiting remains true.
        busy.reducedMotion = false
        busy.hostActive = false
        compare(busy.visible, false)
        compare(busy.spinning, false)
        compare(spinner.running, false)

        // Hiding an ancestor stops spinning immediately (e.g. hidden tab / release interval).
        busy.hostActive = true
        host.visible = false
        compare(busy.visible, false)
        compare(busy.spinning, false)
        compare(spinner.running, false)
        host.visible = true

        // Passive: never intercepts pointer input or takes keyboard focus.
        busy.forceActiveFocus(Qt.TabFocusReason)
        compare(busy.activeFocus, false)
        mouseClick(host.behindButton)
        compare(host.clicks, 1)

        // Size clamps to tight slots without overflowing.
        host.width = 18
        host.height = 18
        verify(busy.indicatorSize <= 18)
    }

    function test_twoIndependentInstancesDoNotInterfere(): void {
        const pair = createTemporaryObject(pairFixture, test)
        verify(waitForRendering(pair))
        pair.first.waiting = true
        pair.first.reducedMotion = true
        pair.second.waiting = false
        compare(pair.first.visible, true)
        compare(pair.first.staticFallbackVisible, true)
        compare(pair.second.visible, false)
        compare(pair.second.spinning, false)

        pair.first.waiting = false
        pair.second.waiting = true
        pair.second.hostActive = false
        compare(pair.first.visible, false)
        compare(pair.second.visible, false)
        pair.second.hostActive = true
        compare(pair.second.visible, true)
    }
}
