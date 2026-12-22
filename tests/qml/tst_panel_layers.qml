// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiPanelLayers.js" as PunchiPanelLayers
import "../../services"
import "../../components"

TestCase {
    id: test
    name: "PanelLayers"
    Component { id: controllerComponent; PunchiMenuController {} }
    Component {
        id: scopedReserveComponent
        PunchiMenuTopBarReserve {
            required property var testController
            required property string testScreen
            menuController: testController
            screenKey: testScreen
            topBarOverMenu: true
        }
    }
    Component {
        id: publisherComponent
        PunchiTopBarStatePublisher {
            required property var testController
            menuController: testController
            screenKey: "A"
            visible: true
            effectiveHeight: 64
        }
    }
    Component {
        id: reserveComponent
        PunchiMenuTopBarReserve {
            required property var testController
            menuController: testController
            screenKey: "screen-a"
            topBarOverMenu: true
        }
    }
    function test_menuReserveFollowsLiveTopBarState(): void {
        const controller = createTemporaryObject(controllerComponent, test)
        const reserve = createTemporaryObject(reserveComponent, test,
            {testController: controller})
        controller.setTopBarState("screen-a", false, 64)
        compare(reserve.topBarVisible, false)
        compare(reserve.reserve, 0)
        controller.setTopBarState("screen-b", true, 64)
        compare(reserve.reserve, 0)
        controller.setTopBarState("screen-a", true, 64)
        compare(reserve.topBarVisible, true)
        compare(reserve.effectiveHeight, 64)
        compare(reserve.reserve, 64)
        controller.setTopBarState("screen-a", false, 64)
        compare(reserve.reserve, 0)
        controller.setTopBarState("screen-a", true, 48)
        compare(reserve.reserve, 48)
    }
    function test_publisherMovesAndPreservesReplacementState(): void {
        const controller = createTemporaryObject(controllerComponent, test)
        const reserveA = createTemporaryObject(scopedReserveComponent, test,
            {testController: controller, testScreen: "A"})
        const reserveB = createTemporaryObject(scopedReserveComponent, test,
            {testController: controller, testScreen: "B"})
        const first = createTemporaryObject(publisherComponent, test,
            {testController: controller, screenKey: "A", visible: true, effectiveHeight: 64})
        const firstOwner = first.owner
        const second = createTemporaryObject(publisherComponent, test,
            {testController: controller, screenKey: "A", visible: true, effectiveHeight: 48})
        compare(reserveA.reserve, 48)
        compare(reserveB.reserve, 0)

        // The first publisher is revoked only on A. Moving it to B must still
        // publish 64 px there, while A keeps the replacement's 48 px.
        first.screenKey = "B"
        compare(reserveA.reserve, 48)
        compare(reserveB.reserve, 64)
        const revokedOnA = controller.revokedTopBarOwners["A"] || []
        verify(revokedOnA.indexOf(firstOwner) >= 0)
        first.screenKey = ""
        compare(reserveA.reserve, 48)
        compare(reserveB.reserve, 0)

        // Once the leaving publisher is destroyed, its revocation record is
        // released; the replacement on A remains authoritative.
        first.destroy()
        wait(0)
        const releasedOnA = controller.revokedTopBarOwners["A"] || []
        compare(releasedOnA.indexOf(firstOwner), -1)
        compare(reserveA.reserve, 48)
        compare(reserveB.reserve, 0)
        second.destroy()
    }
    function test_independentSwitchCombinations(): void {
        compare(PunchiPanelLayers.menuUsesTop(false, false, false), true)
        compare(PunchiPanelLayers.menuUsesTop(false, true, false), true)
        compare(PunchiPanelLayers.menuUsesTop(false, true, true), true)
        compare(PunchiPanelLayers.menuUsesTop(true, true, false), true)
        compare(PunchiPanelLayers.menuUsesTop(true, true, true), true)
        compare(PunchiPanelLayers.topBarUsesOverlay(true, false), false)
        compare(PunchiPanelLayers.topBarUsesOverlay(true, true), true)
        compare(PunchiPanelLayers.topBarUsesOverlay(false, true), false)
        compare(PunchiPanelLayers.menuTopReserve(false, true, 48), 0)
        compare(PunchiPanelLayers.menuTopReserve(true, true, 48), 48)
        compare(PunchiPanelLayers.menuTopReserve(true, false, 48), 0)
        compare(PunchiPanelLayers.dockHiddenByMenu(false, false), false)
        compare(PunchiPanelLayers.dockHiddenByMenu(true, false), true)
        compare(PunchiPanelLayers.dockHiddenByMenu(true, true), false)
        compare(PunchiPanelLayers.dockHiddenByMenu(false, true), false)
    }
}
