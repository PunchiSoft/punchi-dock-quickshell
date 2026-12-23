// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/topbar"

TestCase {
    id: test
    name: "PunchiNotificationPopupCard"
    when: windowShown
    visible: true
    width: 480
    height: 360

    Component {
        id: cardFixture
        PunchiNotificationPopupCard {
            width: 336
        }
    }

    function test_actionsAndDefaultBodyClickAndIcons() {
        const card = createTemporaryObject(cardFixture, test, {
            hasTopTail: true,
            entryData: {
                id: 7,
                appName: "setroubleshoot",
                appIcon: "file:///usr/share/icons/hicolor/scalable/apps/setroubleshoot_icon.svg",
                appIconIsFile: true,
                hasDefaultAction: true,
                summary: "SELinux Alert",
                body: "AVC denial detected",
                urgency: 2,
                actions: [
                    {key: "dismiss", label: "Dismiss"},
                    {key: "show", label: "Show"}
                ]
            }
        })
        verify(card !== null)
        const dismissBtn = findChild(card, "fallbackPopupAction-7-dismiss")
        const showBtn = findChild(card, "fallbackPopupAction-7-show")
        const bodyClick = findChild(card, "fallbackPopupBodyClick-7")
        const icon = findChild(card, "fallbackPopupIcon-7")
        verify(dismissBtn !== null && showBtn !== null && bodyClick !== null && icon !== null)
        compare(icon.isMask, false)
        compare(bodyClick.enabled, true)

        const spy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "actionRequested" }', test)
        spy.target = card
        showBtn.clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], 7)
        compare(spy.signalArguments[0][1], "show")

        bodyClick.clicked(null)
        compare(spy.count, 2)
        compare(spy.signalArguments[1][1], "default")

        // Empty appIcon falls back to symbolic bell with mask tinting.
        card.entryData = {
            id: 8,
            appName: "Plain",
            appIcon: "",
            appIconIsFile: false,
            hasDefaultAction: false,
            summary: "Hello",
            body: "World",
            urgency: 1,
            actions: []
        }
        const bell = findChild(card, "fallbackPopupIcon-8")
        const noBodyClick = findChild(card, "fallbackPopupBodyClick-8")
        verify(bell !== null && noBodyClick !== null)
        compare(bell.isMask, true)
        compare(noBodyClick.enabled, false)
    }
}
