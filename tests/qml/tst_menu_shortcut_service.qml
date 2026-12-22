// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../config"
import "../../services"

TestCase {
    id: test
    name: "PunchiMenuShortcutService"

    Component {
        id: fixture
        Item {
            property alias settings: testSettings
            property alias controller: testController
            property alias policy: testPolicy
            property alias visibility: testVisibility
            property alias info: testInfo
            property alias service: shortcutService
            PunchiShellSettings { id: testSettings }
            PunchiMenuController { id: testController }
            PunchiScreenPolicy {
                id: testPolicy
                settings: testSettings
                primaryScreenName: "DP-1"
                connectedScreens: [
                    {name: "DP-1", x: 0, y: 0, width: 1920, height: 1080},
                    {name: "HDMI-A-1", x: 1920, y: 0, width: 1920, height: 1080}
                ]
            }
            QtObject {
                id: testInfo
                property string current: "DP-1"
                function activeName(): string { return current }
            }
            QtObject {
                id: testVisibility
                property bool available: true
                property var fullscreenScreens: []
                property rect lastQueried: Qt.rect(0, 0, 0, 0)
                function overlapsFullscreen(region: rect): bool {
                    lastQueried = region
                    for (let i = 0; i < fullscreenScreens.length; ++i) {
                        const r = fullscreenScreens[i]
                        const intersects = region.x < r.x + r.width
                            && region.x + region.width > r.x
                            && region.y < r.y + r.height
                            && region.y + region.height > r.y
                        if (intersects) return true
                    }
                    return false
                }
            }
            PunchiMenuShortcutService {
                id: shortcutService
                settings: testSettings
                menuController: testController
                screenPolicy: testPolicy
                screenInfo: testInfo
                windowVisibility: testVisibility
            }
        }
    }

    function test_toggleOffOpensOverFullscreen() {
        const host = createTemporaryObject(fixture, test)
        verify(host !== null)
        host.visibility.fullscreenScreens = [Qt.rect(0, 0, 1920, 1080)]
        host.settings.menuIgnoreShortcutInFullscreen = false

        compare(host.service.toggleMenu(), true)
        compare(host.controller.openScreenKey, "DP-1")
    }

    function test_toggleOnSuppressesOnlyFullscreenTargetScreen() {
        const host = createTemporaryObject(fixture, test)
        verify(host !== null)
        host.visibility.fullscreenScreens = [Qt.rect(0, 0, 1920, 1080)]
        host.settings.menuIgnoreShortcutInFullscreen = true

        // Fullscreen on DP-1 suppresses opening via shortcut.
        host.info.current = "DP-1"
        compare(host.service.toggleMenu(), false)
        compare(host.controller.openScreenKey, "")
        compare(host.visibility.lastQueried, Qt.rect(0, 0, 1920, 1080))

        // Non-fullscreen HDMI-A-1 still opens cleanly.
        host.info.current = "HDMI-A-1"
        compare(host.service.toggleMenu(), true)
        compare(host.controller.openScreenKey, "HDMI-A-1")
        compare(host.visibility.lastQueried, Qt.rect(1920, 0, 1920, 1080))
    }

    function test_toggleOnStillClosesOpenMenuAndFailsOpenWhenUnavailable() {
        const host = createTemporaryObject(fixture, test)
        verify(host !== null)
        host.visibility.fullscreenScreens = [Qt.rect(0, 0, 1920, 1080)]
        host.settings.menuIgnoreShortcutInFullscreen = true

        // Already-open menu always closes even when a fullscreen window sits on the screen.
        verify(host.controller.open("DP-1"))
        compare(host.service.toggleMenu(), true)
        compare(host.controller.openScreenKey, "")

        // Unavailable visibility state fails open instead of locking out the shortcut.
        host.visibility.available = false
        compare(host.service.toggleMenu(), true)
        compare(host.controller.openScreenKey, "DP-1")

        // Closing fade guard still prevents re-opening while mapped.
        host.controller.close()
        host.controller.setMapped("DP-1", true)
        compare(host.service.toggleMenu(), false)
        compare(host.controller.openScreenKey, "")
    }
}
