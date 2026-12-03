// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../../config"
import "../../services"
import "../../modules/topbar"

TestCase {
    id: test
    name: "TopBarControls"
    when: windowShown
    visible: true
    width: 1280
    height: 800
    QtObject {
        id: mediaPlayerA
        property bool isPlaying: true
        property bool canControl: true
        property bool canGoNext: true
        property bool canGoPrevious: false
        property bool canPlay: true
        property bool canPause: true
        property string identity: "Player A"
        property string trackTitle: "Track A"
        property string trackArtist: "Artist A"
        property int nextCalls: 0
        property int previousCalls: 0
        property int toggleCalls: 0
        function next() { nextCalls++ }
        function previous() { previousCalls++ }
        function togglePlaying() { toggleCalls++ }
    }
    QtObject {
        id: mediaPlayerB
        property bool isPlaying: false
        property bool canControl: true
        property bool canGoNext: false
        property bool canGoPrevious: true
        property bool canPlay: true
        property bool canPause: true
        property string identity: "Player B"
        property string trackTitle: "Track B"
        property string trackArtist: "Artist B"
        property int nextCalls: 0
        property int previousCalls: 0
        property int toggleCalls: 0
        function next() { nextCalls++ }
        function previous() { previousCalls++ }
        function togglePlaying() { toggleCalls++ }
    }
    QtObject {
        id: notificationProvider
        property bool available: true
        property bool reading: false
        property bool valid: true
        property string lastError: ""
        property bool inhibited: false
    }
    QtObject {
        id: mediaProvider
        property var players: []
    }
    QtObject {
        id: brightnessProvider
        property bool available: true
        property bool pending: false
        property var displays: [{
            id: "display0", label: "Built-in display", internal: true,
            brightness: 4000, maximum: 10000, percent: 40
        }]
        property var calls: []
        property int lastPercent: -1
        function setPercent(displayId, percent) {
            calls.push(displayId + ":" + percent)
            lastPercent = percent
            return true
        }
    }
    QtObject {
        id: audioProvider
        property bool available: true
        property bool ready: true
        property string nodeId: "sink-1"
        property string description: "Test output"
        property real volume: 0.4
        property bool muted: false
        property real lastVolume: -1
        property bool lastMuted: false
        function setVolume(value) { lastVolume = value; volume = value; return true }
        function setMuted(value) { lastMuted = value; muted = value; return true }
    }
    QtObject {
        id: networkProvider
        property bool available: true
        property bool wirelessEnabled: false
        property bool wirelessHardwareEnabled: true
        property bool connected: false
        property string connectionName: ""
        property var networks: []
        property bool lastRequest: false
        property bool scannerEnabled: false
        property bool scannerSupported: true
        property bool devicePresent: true
        property int scannerCalls: 0
        function setWirelessEnabled(enabled) { lastRequest = enabled; return true }
        function setScannerEnabled(enabled) {
            if (!scannerSupported || (enabled && !devicePresent)) return false
            scannerCalls++
            scannerEnabled = enabled
            return true
        }
        function isSecure(network) { return !!network && network.secure !== false }
        function securityName(network) {
            return network ? (network.secure === false ? "Open" : "WPA2") : ""
        }
        signal changed()
    }
    QtObject {
        id: bluetoothProvider
        property bool available: true
        property int adapterCount: 2
        property string adapterName: "hci0"
        property bool powered: false
        property bool blocked: false
        property var devices: []
        property bool lastRequest: false
        function setPowered(powered) { lastRequest = powered; return true }
        signal changed()
    }
    QtObject {
        id: storageFake
        property bool available: true
        property var devices: [{
            id: "/org/freedesktop/UDisks2/drives/Test",
            name: "Test stick",
            volumes: [
                {path: "/org/freedesktop/UDisks2/block_devices/sdb1", label: "Photos", mounted: true, size: 1000},
                {path: "/org/freedesktop/UDisks2/block_devices/sdb2", label: "Backup", mounted: false, size: 1000}
            ],
            mountedCount: 1,
            protectedMounted: false,
            canRemove: true,
            ejectable: true
        }]
        property bool pending: false
        property string pendingTarget: ""
        property string lastOperation: ""
        property string lastTarget: ""
        property bool lastSuccess: false
        property string lastError: ""
        property var calls: []
        function unmountVolume(path) {
            calls.push("unmount:" + path)
            lastOperation = "unmount"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function clearResult() {
            lastOperation = ""
            lastTarget = ""
            lastSuccess = false
            lastError = ""
        }
        function removeDrive(path) {
            calls.push("remove:" + path)
            lastOperation = "remove"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function refresh() {}
    }
    QtObject {
        id: fakeControls
        property var dnd: PunchiDoNotDisturbService { provider: notificationProvider }
        property var media: PunchiMediaControlService { provider: mediaProvider }
        property var brightness: PunchiBrightnessControlService { provider: brightnessProvider }
        property var audio: PunchiAudioControlService { provider: audioProvider }
        property var network: PunchiNetworkControlService { provider: networkProvider }
        property var bluetooth: PunchiBluetoothControlService { provider: bluetoothProvider }
        property var storage: storageFake
    }
    Component { id: spyComponent; SignalSpy {} }
    Component {
        id: fixture
        PunchiTopBarView {
            width: 1280
            height: 800
            now: new Date(2026, 10, 27, 18, 7)
            controls: fakeControls
        }
    }
    function openControls(view): void {
        view.openQuickControls()
        tryCompare(findChild(view, "topBarQuickControlsPopup"), "visible", true)
        verify(waitForRendering(view))
    }
    function resetFakes(): void {
        notificationProvider.available = true
        notificationProvider.reading = false
        notificationProvider.valid = true
        notificationProvider.lastError = ""
        notificationProvider.inhibited = false
        mediaProvider.players = []
        mediaPlayerA.isPlaying = true
        mediaPlayerA.nextCalls = 0
        mediaPlayerA.previousCalls = 0
        mediaPlayerA.toggleCalls = 0
        mediaPlayerB.isPlaying = false
        mediaPlayerB.nextCalls = 0
        mediaPlayerB.previousCalls = 0
        mediaPlayerB.toggleCalls = 0
        brightnessProvider.available = true
        brightnessProvider.displays = [{
            id: "display0", label: "Built-in display", internal: true,
            brightness: 4000, maximum: 10000, percent: 40
        }]
        brightnessProvider.calls = []
        brightnessProvider.lastPercent = -1
        audioProvider.volume = 0.4
        audioProvider.muted = false
        audioProvider.nodeId = "sink-1"
        audioProvider.lastVolume = -1
        networkProvider.available = true
        networkProvider.wirelessEnabled = false
        networkProvider.wirelessHardwareEnabled = true
        networkProvider.connected = false
        networkProvider.connectionName = ""
        networkProvider.networks = []
        networkProvider.lastRequest = false
        networkProvider.scannerEnabled = false
        networkProvider.scannerSupported = true
        networkProvider.devicePresent = true
        networkProvider.scannerCalls = 0
        bluetoothProvider.powered = false
        bluetoothProvider.blocked = false
        bluetoothProvider.available = true
        bluetoothProvider.devices = []
        bluetoothProvider.lastRequest = false
        storageFake.devices = [{
            id: "/org/freedesktop/UDisks2/drives/Test",
            name: "Test stick",
            volumes: [
                {path: "/org/freedesktop/UDisks2/block_devices/sdb1", label: "Photos", mounted: true, size: 1000},
                {path: "/org/freedesktop/UDisks2/block_devices/sdb2", label: "Backup", mounted: false, size: 1000}
            ],
            mountedCount: 1,
            protectedMounted: false,
            canRemove: true,
            ejectable: true
        }]
        storageFake.pending = false
        storageFake.lastOperation = ""
        storageFake.lastSuccess = false
        storageFake.lastError = ""
        storageFake.calls = []
    }
    function test_connectivityDetailsKeepActionsAndFocusSeparate(): void {
        resetFakes()
        networkProvider.networks = [{name: "Test Wi-Fi", connected: true}]
        bluetoothProvider.devices = [{name: "Test Bluetooth", connected: false, paired: true}]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const card = findChild(view, "topBarControlsCard")
        verify(card !== null)
        compare(card.reducedMotion, true, "the view must forward its reduced-motion state")
        const wifiTile = findChild(view, "topBarWifiSection")
        const wifi = findChild(wifiTile, "topBarControlDetails")
        const bluetooth = findChild(findChild(view, "topBarBluetoothSection"), "topBarControlDetails")
        const list = findChild(view, "topBarConnectivityEntries")
        const back = findChild(view, "topBarConnectivityBack")
        const detail = findChild(view, "topBarConnectivityDetail")
        const surface = findChild(view, "topBarDetailSurface")
        verify(wifi !== null && bluetooth !== null && list !== null && back !== null)
        verify(detail !== null && surface !== null)
        verify(detail.z > surface.z, "the detail must paint above its expanding surface")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        tryCompare(back, "activeFocus", true)
        compare(list.count, 1)
        compare(list.model[0].name, "Test Wi-Fi")
        keyClick(Qt.Key_Escape)
        tryCompare(wifi, "activeFocus", true)
        mouseClick(bluetooth)
        tryCompare(back, "activeFocus", true)
        compare(list.count, 1)
        compare(list.model[0].name, "Test Bluetooth")
        view.closePopups()
        openControls(view)
        verify(!list.visible)
    }
    function test_splitKeepsContextStableAndCollapsesToUtilities(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, controlCenterLayout: "split"
        })
        openControls(view)
        verify(view.controlCenterSize.split)
        const secondary = findChild(view, "controlCenterSecondary")
        verify(secondary.visible)
        const media = findChild(view, "topBarMediaControl")
        const contextParent = media.parent.parent
        const left = secondary.x
        const tile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(tile, "topBarControlTitle"))
        tryCompare(findChild(view, "topBarConnectivityBack"), "activeFocus", true)
        compare(secondary.x, left)
        compare(media.parent.parent, contextParent)
        keyClick(Qt.Key_Escape)
        view.width = 500
        tryCompare(secondary, "visible", false)
        verify(waitForRendering(view))
        compare(view.controlCenterLayout, "split")
        const utilities = findChild(view, "controlCenterOpenUtilities")
        verify(utilities.visible)
        mouseClick(utilities)
        const back = findChild(view, "controlCenterUtilitiesBack")
        tryCompare(back, "activeFocus", true)
        verify(findChild(view, "controlCenterNativeUtilities").visible)
        keyClick(Qt.Key_Escape)
        tryCompare(utilities, "activeFocus", true)
        view.width = 1280
        tryCompare(secondary, "visible", true)
        compare(view.controlCenterLayout, "split")
    }

    function test_sectionModesAndShowAll(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        compare(findChild(view, "topBarMediaSection").visible, false)
        view.controlCenterItemModes = {media: "shown", wifi: "disabled"}
        tryCompare(findChild(view, "topBarMediaSection"), "visible", true)
        compare(findChild(view, "topBarMediaControl").visible, true)
        compare(findChild(view, "topBarMediaPlayPause").enabled, false)
        compare(findChild(view, "topBarWifiSection").visible, false)
        view.controlCenterShowAll = true
        tryCompare(findChild(view, "topBarStorageSection"), "visible", true)
        compare(findChild(view, "topBarStorageControl").visible, true)
        compare(findChild(view, "topBarWifiSection").visible, false)
        view.controlCenterShowAll = false
        tryCompare(findChild(view, "topBarMediaSection"), "visible", true)
    }

    function test_hidingWifiDetailStopsScanningAndEmptyCentreKeepsAnExit(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const tile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(tile, "topBarControlTitle"))
        tryCompare(networkProvider, "scannerEnabled", true)
        view.controlCenterItemModes = {wifi: "disabled", bluetooth: "disabled",
            dnd: "disabled", brightness: "disabled", volume: "disabled",
            media: "disabled", storage: "disabled"}
        tryCompare(networkProvider, "scannerEnabled", false)
        const card = findChild(view, "topBarControlsCard")
        compare(card.detailOpen, false)
        compare(findChild(view, "topBarConnectivitySection").visible, false)
        const settings = findChild(view, "controlCenterPanelSettings")
        compare(settings.visible, true)
        tryCompare(settings, "activeFocus", true)
        view.controlCenterItemModes = ({})
        tryCompare(findChild(view, "topBarConnectivitySection"), "visible", true)
        keyClick(Qt.Key_Escape)
        tryCompare(findChild(view, "topBarQuickControlsPopup"), "visible", false)
    }

    function test_wifiDetailListsAvailableNetworksAndStopsScanning(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        networkProvider.networks = [
            {name: "Weak", connected: false, known: false, signalStrength: 0.2, secure: true},
            {name: "Home", connected: true, known: true, signalStrength: 0.5, secure: true},
            {name: "Strong", connected: false, known: false, signalStrength: 0.9, secure: false}
        ]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        const list = findChild(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 3)
        compare(list.model[0].name, "Home")
        compare(list.model[1].name, "Strong")
        compare(list.model[2].name, "Weak")
        compare(networkProvider.scannerEnabled, true)
        const connectedRow = list.itemAtIndex(0)
        const strongRow = list.itemAtIndex(1)
        verify(connectedRow !== null && strongRow !== null)
        const signal = findChild(connectedRow, "topBarNetworkSignal")
        verify(signal !== null)
        verify(String(signal.source).indexOf("good") >= 0)
        compare(findChild(connectedRow, "topBarNetworkSecurity").visible, true)
        compare(findChild(strongRow, "topBarNetworkSecurity").visible, false)
        keyClick(Qt.Key_Escape)
        tryCompare(networkProvider, "scannerEnabled", false)
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        tryCompare(networkProvider, "scannerEnabled", true)
        const scanButton = findChild(view, "topBarWifiScanButton")
        verify(scanButton !== null && scanButton.enabled)
        const callsBefore = networkProvider.scannerCalls
        mouseClick(scanButton)
        tryCompare(networkProvider, "scannerEnabled", true)
        verify(networkProvider.scannerCalls > callsBefore)
    }

    function test_wifiScannerStartsWhenTheDeviceAppearsLate(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.devicePresent = false
        networkProvider.networks = []
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        compare(networkProvider.scannerEnabled, false)
        networkProvider.devicePresent = true
        tryCompare(networkProvider, "scannerEnabled", true)
    }

    function test_closingDuringRefreshDoesNotRestartTheScanner(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.networks = []
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        mouseClick(findChild(view, "topBarWifiScanButton"))
        keyClick(Qt.Key_Escape)
        wait(300)
        compare(networkProvider.scannerEnabled, false)
    }

    function test_wifiDetailShowsScanningWhenTheListIsEmpty(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.networks = []
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        const empty = findChild(view, "topBarConnectivityEmpty")
        verify(empty !== null && empty.visible)
        compare(empty.text, "Scanning…")
        networkProvider.scannerEnabled = false
        tryCompare(empty, "text", "No Wi-Fi networks")
    }

    function test_wifiHeaderAndRowsShowMenuHover(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.networks = [
            {name: "Home", connected: true, known: true, signalStrength: 0.6, secure: true},
            {name: "Neighbour", connected: false, known: false, signalStrength: 0.8, secure: true}
        ]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        const details = findChild(wifiTile, "topBarControlDetails")
        const sectionHighlight = findChild(wifiTile, "topBarSectionHighlight")
        const headerHighlight = findChild(wifiTile, "topBarControlDetailsHighlight")
        verify(details !== null && sectionHighlight !== null && headerHighlight !== null)
        mouseMove(details, details.width / 2, details.height / 2)
        tryCompare(sectionHighlight, "hovered", true)
        compare(headerHighlight.hovered, false)
        details.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(sectionHighlight, "focused", true)
        compare(sectionHighlight.hovered, false)
        compare(headerHighlight.focused, false)
        mouseMove(wifiTile, 2, 2)
        tryCompare(sectionHighlight, "hovered", true)
        compare(sectionHighlight.focused, false)
        verify(details.activeFocus, "hover must preserve the keyboard focus")
        mouseClick(details)
        const list = findChild(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 2)
        const row = list.itemAtIndex(0)
        verify(row !== null)
        const rowHighlight = findChild(row, "topBarNetworkRowHighlight")
        verify(rowHighlight !== null)
        mouseMove(row, row.width / 2, row.height / 2)
        tryCompare(rowHighlight, "hovered", true)
    }

    function test_connectivityTilePaddingOpensItsDetail_data() {
        return [
            {tag: "wifi", tileName: "topBarWifiSection", section: "network"},
            {tag: "bluetooth", tileName: "topBarBluetoothSection", section: "bluetooth"}
        ]
    }

    function test_connectivityTilePaddingOpensItsDetail(data): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const card = findChild(view, "topBarControlsCard")
        const tile = findChild(view, data.tileName)
        verify(tile !== null)
        mouseClick(tile, 2, 2)
        tryCompare(card, "detailOpen", true)
        compare(card.detailSection, data.section)
    }

    function test_unavailableWifiOpensNetworkSettingsInsteadOfAnEmptyDetail_data() {
        return [{tag: "title", padding: false}, {tag: "padding", padding: true}]
    }

    function test_unavailableWifiOpensNetworkSettingsInsteadOfAnEmptyDetail(data): void {
        resetFakes()
        networkProvider.available = false
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        const card = findChild(view, "topBarControlsCard")
        const wifiTile = findChild(view, "topBarWifiSection")
        if (data.padding) mouseClick(wifiTile, 2, 2)
        else mouseClick(findChild(wifiTile, "topBarControlTitle"))
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "network")
        compare(card.detailOpen, false)
    }

    function test_wifiWithoutScannerStillShowsKnownNetworks(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.scannerSupported = false
        networkProvider.networks = [{name: "Saved", connected: true, known: true,
            signalStrength: 0.6, secure: true}]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findChild(view, "topBarWifiSection")
        mouseClick(findChild(wifiTile, "topBarControlTitle"))
        const list = findChild(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 1)
        compare(list.model[0].name, "Saved")
        compare(findChild(view, "topBarWifiScanButton").visible, false)
        compare(networkProvider.scannerEnabled, false)
    }

    function test_earlyEscapeReturnsToTheSummary(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findChild(view, "topBarControlsCard")
        const tile = findChild(view, "topBarWifiSection")
        const detailsButton = findChild(tile, "topBarControlDetails")
        verify(card !== null && detailsButton !== null)
        mouseClick(detailsButton)
        verify(card.detailOpen)
        keyClick(Qt.Key_Escape)
        tryCompare(card, "detailProgress", 0)
        tryCompare(detailsButton, "activeFocus", true)
        verify(view.popupOpen)
    }
    function test_quickControlsOpenWithSearchElasticity(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const popup = findChild(view, "topBarQuickControlsPopup")
        verify(popup !== null)
        let peakProgress = 0
        popup.revealProgressChanged.connect(function() {
            peakProgress = Math.max(peakProgress, popup.revealProgress)
        })
        view.openQuickControls()
        const trigger = findChild(view, "topBarQuickControls")
        const content = findChild(popup, "topBarPopupContentItem")
        verify(trigger !== null && content !== null)
        verify(popup.visible, "the card must appear before its reveal finishes")
        verify(content.transform[0].yScale < content.transform[0].xScale)
        verify(content.opacity < 1.0, "the card must start transparent")
        verify(content.transform[1].y < 0, "the card must start lifted out of the bar")
        const pivot = content.mapToItem(view, content.transform[0].origin.x, 0)
        const gearCentre = trigger.mapToItem(view, trigger.width / 2, 0)
        fuzzyCompare(pivot.x, gearCentre.x, 1)
        const wifiSwitch = findChild(findChild(view, "topBarWifiSection"), "topBarWifiSwitch")
        verify(wifiSwitch !== null)
        tryVerify(function() { return wifiSwitch.activeFocus && popup.revealAnimation.running }, 1000,
            "focus must arrive before the elastic reveal settles")
        tryCompare(popup.revealAnimation, "running", false, 2000)
        compare(popup.revealProgress, 1)
        verify(peakProgress > 1.19 && peakProgress < 1.40,
            "the elastic curve must overshoot visibly: " + peakProgress)
        compare(content.opacity, 1.0)
        compare(content.transform[1].y, 0)
        view.closePopups()
        verify(popup.visible, "the closing card stays mapped while it fades")
        tryCompare(popup, "visible", false, 2000)
        compare(popup.revealProgress, 0)
        compare(content.opacity, 0)
    }

    function test_quickControlsCloseDuringTheRevealSettlesHidden(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const popup = findChild(view, "topBarQuickControlsPopup")
        view.openQuickControls()
        tryVerify(function() { return popup.revealProgress > 0 && popup.revealAnimation.running }, 1000,
            "the reveal must be running before the interruption")
        view.closePopups()
        tryCompare(popup, "visible", false, 2000)
        view.openQuickControls()
        tryCompare(popup, "revealProgress", 1, 2000)
    }

    function test_quickControlsReopensDuringExitAndRestoresFocus(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {width: 680})
        const popup = findChild(view, "topBarQuickControlsPopup")
        const gear = findChild(view, "topBarQuickControls")
        tryVerify(function() { return gear.width > 0 && gear.x > 100 })
        mouseClick(gear)
        tryCompare(popup, "revealProgress", 1, 2000)
        mouseClick(gear)
        tryVerify(function() { return popup.visible && popup.revealProgress < 1
            && popup.revealProgress > 0 }, 1000)
        const closingProgress = popup.revealProgress
        mouseClick(gear)
        verify(popup.openRequested)
        fuzzyCompare(popup.revealProgress, closingProgress, 0.001)
        tryCompare(popup, "revealProgress", 1, 2000)
        view.closePopups()
        tryCompare(popup, "visible", false, 2000)
        tryCompare(gear, "activeFocus", true)
    }

    function test_switchRoutesInputToTheNewPopupDuringExit(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {width: 680})
        const popup = findChild(view, "topBarQuickControlsPopup")
        const menu = findChild(view, "topBarMenuPopup")
        const menuButton = findChild(view, "punchiMenuButton")
        view.openQuickControls()
        tryCompare(popup, "revealProgress", 1, 2000)
        mouseClick(menuButton)
        verify(popup.visible, "the outgoing card must still be fading")
        verify(menu.opened)
        compare(view.activePopup, menu)
        const centre = menu.x + menu.primaryWidth / 2
        verify(view.popupRegion.x <= centre && centre < view.popupRegion.x + view.popupRegion.width)
        tryCompare(popup, "visible", false, 2000)
        verify(menu.activeFocus)
    }

    function test_quickControlsSettlesWhenReducedMotionChanges(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const popup = findChild(view, "topBarQuickControlsPopup")
        const content = findChild(popup, "topBarPopupContentItem")
        view.openQuickControls()
        tryVerify(function() { return popup.revealProgress > 0 && popup.revealAnimation.running }, 1000)
        view.reducedMotion = true
        compare(popup.revealAnimation.running, false)
        compare(popup.revealProgress, 1)
        compare(content.opacity, 1)
        compare(content.transform[1].y, 0)
        view.closePopups()
        compare(popup.visible, false)
    }

    function test_quickControlsRevealRespectsReducedMotion(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const popup = findChild(view, "topBarQuickControlsPopup")
        view.openQuickControls()
        // The final transform is already in place: no enter transition ran.
        compare(popup.revealProgress, 1)
        compare(findChild(popup, "topBarPopupContentItem").opacity, 1.0)
        tryCompare(popup, "opened", true)
        view.closePopups()
        tryCompare(popup, "visible", false)
    }

    function test_menuPopupKeepsItsInstantPresentation(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const menu = findChild(view, "topBarMenuPopup")
        verify(menu !== null)
        view.openMenu()
        compare(menu.opened, true)
        compare(menu.scale, 1.0)
        compare(menu.opacity, 1.0)
        view.closePopups()
        compare(menu.visible, false)
    }

    function test_mediaAndStorageSectionsFollowTheirContent(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        wait(0)
        const mediaSection = findChild(view, "topBarMediaSection")
        const storageSection = findChild(view, "topBarStorageSection")
        verify(mediaSection !== null && storageSection !== null)
        compare(mediaSection.visible, false)
        compare(storageSection.visible, true)
        mediaProvider.players = [mediaPlayerA]
        tryCompare(mediaSection, "visible", true)
        storageFake.devices = []
        tryCompare(storageSection, "visible", false)
    }
    function test_compactCardFitsANarrowWindow(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        view.width = 760
        view.height = 640
        openControls(view)
        wait(0)
        const popup = findChild(view, "topBarQuickControlsPopup")
        const card = findChild(view, "topBarControlsCard")
        verify(popup !== null && card !== null)
        verify(popup.width <= view.width - popup.screenMargin * 2)
        verify(popup.x >= popup.screenMargin)
        verify(popup.x + popup.width <= view.width - popup.screenMargin + 1)
        verify(card.width <= popup.width)
        verify(findChild(view, "topBarConnectivitySection").width <= card.width)
    }
    function test_controlCenterSizeModesChangeColumnsAndFill(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        wait(0)
        const card = findChild(view, "topBarControlsCard")
        const wifi = findChild(view, "topBarWifiSection")
        const bluetooth = findChild(view, "topBarBluetoothSection")
        verify(card !== null && wifi !== null && bluetooth !== null)
        view.controlCenterMode = "small"
        wait(0)
        compare(card.singleColumn, true)
        compare(card.connectivityColumns, 1)
        tryVerify(function() { return wifi.y < bluetooth.y }, 1000,
            "Small stacks Wi-Fi and Bluetooth")
        view.controlCenterMode = "medium"
        wait(0)
        compare(card.singleColumn, false)
        tryVerify(function() { return card.connectivityColumns === 2 }, 1000,
            "Medium uses two columns")
        tryVerify(function() { return wifi.y === bluetooth.y }, 1000,
            "Medium keeps two columns")
        view.controlCenterMode = "large"
        wait(0)
        tryVerify(function() { return card.connectivityColumns === 2 }, 1000,
            "Large uses two columns")
        view.controlCenterMode = "full"
        wait(0)
        compare(card.fillHeight, true)
        fuzzyCompare(card.implicitHeight, card.maximumHeight, 0.01)
        view.controlCenterCustom = true
        view.controlCenterScale = 125
        wait(0)
        compare(card.fillHeight, false)
        fuzzyCompare(view.controlCenterWidth, Kirigami.Units.gridUnit * 21 * 1.25, 0.01)
        view.controlCenterScale = 75
        wait(0)
        fuzzyCompare(view.controlCenterWidth, Kirigami.Units.gridUnit * 21 * 0.75, 0.01)
        view.controlCenterScale = 150
        wait(0)
        fuzzyCompare(view.controlCenterWidth, Kirigami.Units.gridUnit * 21 * 1.5, 0.01)
    }
    function test_compactGroupsKeepSettingsNextToTheirControl(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        wait(0)
        const connectivity = findChild(view, "topBarConnectivitySection")
        const dnd = findChild(view, "topBarDndSection")
        const brightness = findChild(view, "topBarBrightnessSection")
        const volume = findChild(view, "topBarVolumeSection")
        verify(connectivity !== null && dnd !== null && brightness !== null && volume !== null)
        verify(connectivity.y < dnd.y)
        verify(dnd.y < brightness.y)
        verify(brightness.y < volume.y)
        verify(findChild(view, "topBarSettingsLinks") === null,
            "settings links must live beside their control, not in a footer")
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        findChild(view, "topBarWifiSettings").clicked()
        findChild(view, "topBarVolumeSettings").clicked()
        findChild(view, "topBarStorageSettings").clicked()
        compare(spy.count, 3)
        compare(spy.signalArguments[0][0], "network")
        compare(spy.signalArguments[1][0], "audio")
        compare(spy.signalArguments[2][0], "storage")
    }
    function test_doNotDisturbShowsTheEffectiveStateAndDelegatesSettings(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.dnd
        const row = findChild(view, "topBarDoNotDisturbControl")
        verify(row !== null)
        compare(control.available, true)
        compare(control.valid, true)
        compare(control.active, false)
        compare(control.statusText, "Off")
        notificationProvider.inhibited = true
        compare(control.active, true)
        compare(control.statusText, "On")
        // A service name alone is not a state: a pending or failed read never
        // appears as Off.
        notificationProvider.inhibited = false
        notificationProvider.reading = true
        notificationProvider.valid = false
        compare(control.active, false)
        compare(control.statusText, "Checking")
        notificationProvider.reading = false
        compare(control.statusText, "Unavailable")
        notificationProvider.valid = true
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        findChild(view, "topBarDoNotDisturbSettings").clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "notifications")
        notificationProvider.available = false
        compare(control.statusText, "Unavailable")
        compare(control.active, false)
    }
    function test_mediaShowsTheSelectedPlayerAndItsAnnouncedActions(): void {
        resetFakes()
        mediaProvider.players = [mediaPlayerA, mediaPlayerB]
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.media
        const media = findChild(view, "topBarMediaControl")
        verify(media !== null)
        compare(media.visible, true)
        compare(control.title, "Track A")
        compare(control.artist, "Artist A")
        const previous = findChild(view, "topBarMediaPrevious")
        const playPause = findChild(view, "topBarMediaPlayPause")
        const next = findChild(view, "topBarMediaNext")
        verify(previous !== null && playPause !== null && next !== null)
        compare(previous.enabled, false)
        compare(next.enabled, true)
        compare(playPause.Accessible.name, "Pause")
        next.clicked()
        compare(mediaPlayerA.nextCalls, 1)
        playPause.clicked()
        compare(mediaPlayerA.toggleCalls, 1)
        // An external pause changes the announced action, not just the icon.
        mediaPlayerA.isPlaying = false
        compare(control.playing, false)
        compare(playPause.Accessible.name, "Play")
        // A playing player wins over a paused first entry.
        mediaPlayerB.isPlaying = true
        mediaProvider.players = [mediaPlayerA, mediaPlayerB]
        compare(control.title, "Track B")
        compare(previous.enabled, true)
        previous.clicked()
        compare(mediaPlayerB.previousCalls, 1)
        // No player hides the whole section.
        notificationProvider.available = true
        notificationProvider.reading = false
        notificationProvider.valid = true
        notificationProvider.lastError = ""
        notificationProvider.inhibited = false
        mediaProvider.players = []
        compare(control.available, false)
        compare(media.visible, false)
    }
    function test_brightnessReflectsTheDisplayAndWritesThroughTheProvider(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.brightness
        const slider = findChild(view, "topBarBrightnessSlider")
        const value = findChild(view, "topBarBrightnessValue")
        verify(slider !== null && value !== null)
        compare(control.hasControl, true)
        compare(control.statusText, "Built-in display")
        compare(slider.value, 40)
        compare(value.text, "40%")
        // The Breeze tick strip is hidden; the input step stays intact.
        compare(slider.Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(slider.stepSize, 1)
        slider.forceActiveFocus()
        keyClick(Qt.Key_Right)
        wait(0)
        compare(brightnessProvider.lastPercent, 41)
        // An external change flows back into the slider.
        brightnessProvider.displays = [{
            id: "display0", label: "Built-in display", internal: true,
            brightness: 7000, maximum: 10000, percent: 70
        }]
        compare(slider.value, 70)
        compare(value.text, "70%")
        // A display that changes under the gesture refuses the late value.
        control.beginGesture()
        brightnessProvider.displays = [{
            id: "display1", label: "External display", internal: false,
            brightness: 5000, maximum: 10000, percent: 50
        }]
        compare(control.setPercent(90), false)
        control.endGesture()
        // Removing the controllable display disables the slider explicitly.
        brightnessProvider.displays = []
        compare(control.hasControl, false)
        compare(control.statusText, "No controllable display")
        compare(slider.enabled, false)
    }
    function test_volumeReflectsTheProviderAndWritesOnlyWhileItIsReady(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const slider = findChild(view, "topBarVolumeSlider")
        const value = findChild(view, "topBarVolumeValue")
        verify(slider !== null && value !== null)
        compare(slider.value, 40)
        compare(value.text, "40%")
        // The Breeze tick strip is hidden; the input step stays intact.
        compare(slider.Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(slider.stepSize, 1)
        slider.forceActiveFocus()
        keyClick(Qt.Key_Right)
        wait(0)
        fuzzyCompare(audioProvider.lastVolume, 0.41, 0.001)
        // An external change flows back into the slider.
        audioProvider.volume = 0.72
        compare(slider.value, 72)
        compare(value.text, "72%")
        // Mute is independent from volume.
        const mute = findChild(view, "topBarMute")
        mute.clicked()
        compare(audioProvider.lastMuted, true)
        compare(audioProvider.volume, 0.72)
        // A sink that changes during a drag refuses the late value.
        const audio = fakeControls.audio
        audio.beginGesture()
        audioProvider.nodeId = "sink-2"
        compare(audio.gestureStale, true)
        compare(audio.setPercent(90), false)
        verify(audioProvider.lastVolume !== 0.90)
        audio.endGesture()
    }
    function test_radioSwitchesStartFromTheProviderState(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        bluetoothProvider.powered = true
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        compare(findChild(view, "topBarWifiSwitch").checked, true)
        compare(findChild(view, "topBarBluetoothSwitch").checked, true)
    }
    function test_wifiSwitchShowsOnlyTheConfirmedState(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.network
        const toggle = findChild(view, "topBarWifiSwitch")
        verify(toggle !== null)
        compare(toggle.checked, false)
        toggle.checked = true
        compare(networkProvider.lastRequest, true)
        compare(control.pending, true)
        compare(control.statusText, "Applying")
        compare(toggle.checked, true)
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        networkProvider.wirelessEnabled = true
        networkProvider.changed()
        compare(control.pending, false)
        compare(control.errorCode, "")
        compare(control.statusText, "Home")
        // A hardware block keeps the action disabled and named.
        networkProvider.wirelessHardwareEnabled = false
        compare(control.actionEnabled, false)
        compare(control.statusText, "Radio blocked")
    }
    function test_wifiWithoutConfirmationKeepsTheProviderState(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.network
        control.confirmationTimer.interval = 80
        const toggle = findChild(view, "topBarWifiSwitch")
        toggle.checked = true
        compare(control.pending, true)
        tryCompare(control, "pending", false, 3000)
        compare(control.errorCode, "timeout")
        compare(control.statusText, "Not confirmed")
        compare(control.enabled, false)
        compare(toggle.checked, false)
    }
    function test_bluetoothShowsAdapterPresencePowerAndBlock(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.bluetooth
        const toggle = findChild(view, "topBarBluetoothSwitch")
        verify(toggle !== null)
        compare(control.adapterCount, 2)
        compare(control.statusText, "Off")
        const pair = findChild(view, "topBarBluetoothPair")
        verify(pair !== null)
        compare(pair.visible, false)
        toggle.checked = true
        compare(bluetoothProvider.lastRequest, true)
        bluetoothProvider.powered = true
        bluetoothProvider.changed()
        compare(control.pending, false)
        compare(control.statusText, "hci0")
        // Pairing is delegated to KDE's own wizard, never implemented here.
        compare(pair.visible, true)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "bluetoothPairingRequested"
        pair.clicked()
        compare(spy.count, 1)
        bluetoothProvider.blocked = true
        compare(control.statusText, "Blocked")
        compare(control.actionEnabled, false)
        bluetoothProvider.available = false
        compare(control.statusText, "No adapter")
    }
    function test_storageListsEligibleVolumesAndAsksForTheExactOperation(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findChild(view, "topBarStorageControl")
        verify(card !== null)
        compare(card.devices.length, 1)
        wait(10)
        compare(card.outcomeText, "")
        const remove = findChild(card, "topBarStorageRemove")
        const unmount = findChild(card, "topBarStorageUnmount")
        verify(remove !== null && unmount !== null)
        compare(remove.enabled, true)
        remove.clicked()
        compare(storageFake.calls[0], "remove:/org/freedesktop/UDisks2/drives/Test")
        compare(findChild(view, "topBarStorageOutcome").text, "Safe to remove")
        // Only the mounted volume offers unmounting.
        unmount.clicked()
        compare(storageFake.calls[1], "unmount:/org/freedesktop/UDisks2/block_devices/sdb1")
        compare(findChild(view, "topBarStorageOutcome").text, "Unmounted")
    }
    function test_storageDisconnectedSurvivesLastDeviceAndClearsOnReopen(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findChild(view, "topBarStorageControl")
        storageFake.devices = []
        storageFake.lastOperation = "remove"
        storageFake.lastTarget = "/org/freedesktop/UDisks2/drives/Test"
        storageFake.lastSuccess = false
        storageFake.lastError = "disconnected"
        wait(0)
        compare(card.visible, true)
        compare(findChild(view, "topBarStorageOutcome").text, "Disconnected")
        // Reopening the popup clears the stale result and hides the section.
        view.closePopups()
        view.openQuickControls()
        wait(0)
        compare(storageFake.lastOperation, "")
        compare(findChild(view, "topBarStorageControl").visible, false)
    }
    function test_connectivityUsesOneColumnWhenNarrow(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        view.width = 300
        openControls(view)
        wait(0)
        const card = findChild(view, "topBarControlsCard")
        const wifi = findChild(view, "topBarWifiSection")
        const bluetooth = findChild(view, "topBarBluetoothSection")
        verify(card !== null && wifi !== null && bluetooth !== null)
        compare(card.connectivityColumns, 1)
        verify(wifi.y < bluetooth.y)
        verify(wifi.width <= card.width)
        verify(bluetooth.width <= card.width)
        // The normal layout genuinely uses two columns.
        view.width = 1280
        wait(50)
        compare(card.connectivityColumns, 2)
        compare(wifi.y, bluetooth.y)
    }
    function test_storageProtectedMountDisablesWholeDriveRemoval(): void {
        resetFakes()
        storageFake.devices = [{
            id: "/org/freedesktop/UDisks2/drives/Test",
            name: "Test stick",
            volumes: [
                {path: "/org/freedesktop/UDisks2/block_devices/sdb1", label: "Photos", mounted: false, size: 1000}
            ],
            mountedCount: 1,
            protectedMounted: true,
            canRemove: false,
            ejectable: true
        }]
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findChild(view, "topBarStorageControl")
        const remove = findChild(card, "topBarStorageRemove")
        verify(remove !== null)
        compare(remove.enabled, false)
        // The visible volume is unmounted, so it has no per-volume action.
        const unmount = findChild(card, "topBarStorageUnmount")
        verify(unmount !== null)
        compare(unmount.visible, false)
    }
    function test_storageBusyResultKeepsTheDeviceAndNamesTheFailure(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findChild(view, "topBarStorageControl")
        verify(card !== null)
        storageFake.lastOperation = "remove"
        storageFake.lastTarget = "/org/freedesktop/UDisks2/drives/Test"
        storageFake.lastSuccess = false
        storageFake.lastError = "busy"
        compare(findChild(view, "topBarStorageOutcome").text, "Busy")
        storageFake.pending = true
        compare(findChild(card, "topBarStorageRemove").enabled, false)
        compare(findChild(card, "topBarStorageUnmount").enabled, false)
        // The device stays listed for a later attempt.
        compare(findChild(card, "topBarStorageDevice") !== null, true)
    }
}
