// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../services"

TestCase {
    id: test
    name: "PanelPolicy"
    QtObject {
        id: settings
        property string topBarScreenMode: "dock"
        property var topBarSelectedScreens: []
        property string topBarDesktopMode: "all"
        property var topBarSelectedDesktops: []
        property string topBarActivityMode: "all"
        property var topBarSelectedActivities: []
    }
    QtObject {
        id: dockSettings
        property string screenMode: "selected"
        property var selectedScreens: ["eDP-1"]
    }
    QtObject {
        id: screenA
        property string name: "eDP-1"
        property int x: 0
        property int y: 0
        property int width: 1920
        property int height: 1080
    }
    QtObject {
        id: screenB
        property string name: "HDMI-A-1"
        property int x: 1920
        property int y: 0
        property int width: 1920
        property int height: 1080
    }
    QtObject {
        id: runningApplications
        property bool available: true
        property var virtualDesktops: [{id: "d1", name: "Desktop 1", current: true}]
        property var activities: [{id: "a1", name: "Activity 1", current: true}]
    }
    Component {
        id: screenPolicyComponent
        PunchiPanelScreenPolicy {}
    }
    Component {
        id: desktopPolicyComponent
        PunchiPanelDesktopPolicy {}
    }
    function test_screenModesFollowTheDockOrUsePanelSelection(): void {
        const policy = createTemporaryObject(screenPolicyComponent, test,
            {settings: settings, dockSettings: dockSettings,
                connectedScreens: [screenA, screenB], primaryScreenName: "HDMI-A-1"})
        compare(policy.mode, "selected")
        compare(policy.activeScreens.length, 1)
        compare(policy.activeScreens[0].name, "eDP-1")
        settings.topBarScreenMode = "all"
        compare(policy.activeScreens.length, 2)
        settings.topBarScreenMode = "selected"
        settings.topBarSelectedScreens = ["HDMI-A-1"]
        compare(policy.activeScreens.length, 1)
        compare(policy.activeScreens[0].name, "HDMI-A-1")
        settings.topBarSelectedScreens = ["missing-output"]
        compare(policy.activeScreens.length, 1)
        compare(policy.activeScreens[0].name, "HDMI-A-1")
    }
    function test_desktopAndActivityModesAreIndependent(): void {
        const policy = createTemporaryObject(desktopPolicyComponent, test,
            {settings: settings, runningApplications: runningApplications})
        compare(policy.desktopAllowed, true)
        compare(policy.activityAllowed, true)
        settings.topBarDesktopMode = "selected"
        settings.topBarSelectedDesktops = ["d2"]
        compare(policy.desktopAllowed, false)
        settings.topBarSelectedDesktops = ["d1"]
        compare(policy.desktopAllowed, true)
        settings.topBarActivityMode = "selected"
        settings.topBarSelectedActivities = ["a2"]
        compare(policy.activityAllowed, false)
        settings.topBarSelectedActivities = ["a1"]
        compare(policy.activityAllowed, true)
        runningApplications.available = false
        compare(policy.allowed, true)
    }
}
