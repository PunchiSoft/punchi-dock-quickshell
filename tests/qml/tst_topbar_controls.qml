// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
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
        property bool stopped: false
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
        property bool stopped: false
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
        property string ownerState: "present"
        property bool absenceSettled: false
        property string lastError: ""
        property bool inhibited: false
        property bool manualActive: false
        property bool manualWritable: true
        property var manualRequests: []
        property bool manualReturnValue: true
        function setManualEnabled(enabled) {
            manualRequests.push(enabled)
            if (!manualWritable || !manualReturnValue) return false
            manualActive = enabled
            inhibited = enabled
            return true
        }
    }
    QtObject {
        id: mediaProvider
        property var players: []
        function playbackStatus(player) {
            return !player || player.stopped ? "stopped" : player.isPlaying ? "playing" : "paused"
        }
    }
    QtObject {
        id: brightnessProvider
        property bool available: true
        property var volumeActions: [{
            id: "gwenview_importer:open",
            label: "Download Photos with Gwenview",
            iconName: "gwenview",
            requiresMount: true
        }, {
            id: "open_in_partitionmanager:open",
            label: "Partition Manager",
            iconName: "partitionmanager",
            requiresMount: false
        }]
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
        property real signalStrength: 0.5
        property bool connecting: false
        property bool scannerEnabled: false
        property bool scannerSupported: true
        property bool devicePresent: true
        property int scannerCalls: 0
        property bool networkConnectSupported: true
        property bool passphraseSupported: true
        property var connectRequests: []
        property bool connectReturnValue: true
        property var disconnectRequests: []
        property bool disconnectReturnValue: true
        property var passphraseRequests: []
        property bool passphraseReturnValue: true
        property bool wwanHardwareEnabled: false
        property bool wwanEnabled: false
        property bool hotspotSupported: false
        property bool hotspotActive: false
        property bool hotspotBusy: false
        property bool hotspotHasSavedConnection: false
        property string hotspotSsid: ""
        property string hotspotError: ""
        property var wwanRequests: []
        property var hotspotRequests: []
        property int startSavedHotspotCalls: 0
        property int stopHotspotCalls: 0
        property int clearHotspotErrorCalls: 0
        property bool wwanReturnValue: true
        signal connectRequestFailed(var network, string errorCode)
        function setWirelessEnabled(enabled) { lastRequest = enabled; return true }
        function setWwanEnabled(enabled) {
            if (!wwanHardwareEnabled || !wwanReturnValue) return false
            wwanRequests.push(enabled)
            return true
        }
        function startSavedHotspot() {
            if (!hotspotSupported || !hotspotHasSavedConnection) return false
            startSavedHotspotCalls++
            return true
        }
        function startHotspot(ssid, passphrase) {
            if (!hotspotSupported) return false
            hotspotRequests.push({ssid: String(ssid || ""), passphrase: String(passphrase || "")})
            return true
        }
        function stopHotspot() {
            if (!hotspotSupported) return false
            stopHotspotCalls++
            return true
        }
        function clearHotspotError() {
            clearHotspotErrorCalls++
            hotspotError = ""
        }
        function setScannerEnabled(enabled) {
            if (!scannerSupported || (enabled && !devicePresent)) return false
            scannerCalls++
            scannerEnabled = enabled
            return true
        }
        function hasNetwork(network) {
            if (!network) return false
            if (networks.indexOf(network) !== -1) return true
            const targetName = String(network.name || "")
            return targetName.length > 0 && networks.some(item => item && String(item.name || "") === targetName)
        }
        function connectMode(network) {
            if (!available || !wirelessEnabled || !wirelessHardwareEnabled || !network
                    || !hasNetwork(network) || network.connected === true)
                return "none"
            if (network.known === true || network.secure === false)
                return networkConnectSupported ? "direct" : "none"
            if (network.eapNetwork === true) return "settings"
            return passphraseSupported ? "passphrase" : "none"
        }
        function canConnectNetwork(network) {
            return connectMode(network) === "direct"
        }
        function connectFailureCode(network) {
            return network && network.failureCode ? String(network.failureCode) : ""
        }
        function connectNetwork(network) {
            if (!canConnectNetwork(network)) return false
            connectRequests.push(network)
            return connectReturnValue
        }
        function disconnectNetwork(network) {
            disconnectRequests.push(network)
            return disconnectReturnValue
        }
        function connectNetworkWithPassphrase(network, passphrase, autoConnect) {
            if (connectMode(network) !== "passphrase") return false
            passphraseRequests.push({
                network: network,
                passphrase: String(passphrase || ""),
                autoConnect: autoConnect === undefined ? true : autoConnect === true
            })
            return passphraseReturnValue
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
        property bool discovering: false
        property var devices: []
        property bool lastRequest: false
        property var discoverRequests: []
        property var connectRequests: []
        property var disconnectRequests: []
        property var pairRequests: []
        property var cancelPairRequests: []
        property var forgetRequests: []
        function setPowered(powered) { lastRequest = powered; return true }
        function setDiscovering(enabled) { discoverRequests.push(enabled); discovering = enabled; return true }
        function connectDevice(device) { connectRequests.push(device); return true }
        function disconnectDevice(device) { disconnectRequests.push(device); return true }
        function pairDevice(device) { pairRequests.push(device); return true }
        function cancelPairDevice(device) { cancelPairRequests.push(device); return true }
        function forgetDevice(device) { forgetRequests.push(device); return true }
        function deviceIconName(device) {
            return device && device.icon ? String(device.icon) : "bluetooth"
        }
        signal changed()
    }
    QtObject {
        id: storageFake
        property bool available: true
        property var devices: [{
            id: "/org/freedesktop/UDisks2/drives/Test",
            name: "Test stick",
            volumes: [
                {path: "/org/freedesktop/UDisks2/block_devices/sdb1", label: "Photos", fsType: "ext4", mounted: true, size: 1000, bytesTotal: 1000, bytesAvailable: 400},
                {path: "/org/freedesktop/UDisks2/block_devices/sdb2", label: "Backup", fsType: "exfat", mounted: false, size: 1000, bytesTotal: 1000, bytesAvailable: -1}
            ],
            mountedCount: 1,
            protectedMounted: false,
            canRemove: true,
            ejectable: true
        }]
        property var volumeActions: [{
            id: "gwenview_importer:open",
            label: "Download Photos with Gwenview",
            iconName: "gwenview",
            requiresMount: true
        }, {
            id: "open_in_partitionmanager:open",
            label: "Partition Manager",
            iconName: "partitionmanager",
            requiresMount: false
        }]
        property bool pending: false
        property string pendingTarget: ""
        property string lastOperation: ""
        property string lastTarget: ""
        property bool lastSuccess: false
        property string lastError: ""
        property var calls: []
        function mountVolume(path) {
            calls.push("mount:" + path)
            lastOperation = "mount"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function mountAndOpenVolume(path) {
            calls.push("mount-open:" + path)
            lastOperation = "mount-open"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function openVolume(path) {
            calls.push("open:" + path)
            lastOperation = "open"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function unmountVolume(path) {
            calls.push("unmount:" + path)
            lastOperation = "unmount"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function checkVolume(path) {
            calls.push("check:" + path)
            lastOperation = "check"
            lastTarget = path
            lastSuccess = true
            return true
        }
        function triggerVolumeAction(path, actionId) {
            calls.push("action:" + path + ":" + actionId)
            lastOperation = "action"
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
        signal driveConnected(string driveId, string name)
    }
    QtObject {
        id: clipboardFake
        property bool available: true
    }
    QtObject {
        id: energyProviderFake
        property bool available: true
        property bool powerDevilAvailable: true
        property bool upowerAvailable: true
        property bool powerProfilesDaemonAvailable: true
        property bool powerProfilesAvailable: true
        property bool batteriesValid: true
        property string lastError: ""
        property bool tlpInstalled: false
        property string performanceInhibitedReason: ""
        property string performanceDegradedReason: ""
        property var profileHolds: []
        property bool profilePending: false
        property string profileError: ""
        property var profileChoices: ["power-saver", "balanced", "performance"]
        property string currentProfile: "balanced"
        property string configuredProfile: "balanced"
        property bool hasBatteries: false
        property bool hasInternalBatteries: false
        property bool hasCumulative: false
        property bool pluggedIn: false
        property bool percentKnown: false
        property int percent: -1
        property string chargeState: "unknown"
        property bool healthKnown: false
        property int healthPercent: -1
        property real remainingMsec: -1
        property int chargeStartThreshold: -1
        property int chargeStopThreshold: -1
        property bool conservationModeEnabled: false
        property bool lidPresent: false
        property bool triggersLidAction: false
        property bool inhibitsLidAction: false
        property bool hasAnyInhibition: false
        property var requestedInhibitions: []
        property bool manualInhibitionAvailable: true
        property bool manuallyInhibited: false
        property string manualInhibitionApplicationId: ""
        property bool inhibitionPending: false
        property string inhibitionError: ""
        property var batteries: []
        property var inhibitionCalls: []
        function refresh(): void {}
        function setProfile(profileId: string): bool {
            currentProfile = profileId
            return true
        }
        function setManualInhibition(inhibited: bool, reason: string): bool {
            inhibitionCalls.push(inhibited)
            manuallyInhibited = inhibited
            return true
        }
    }
    QtObject {
        id: fakeControls
        property var tray: null
        property var camera: null
        property var dnd: PunchiDoNotDisturbService { provider: notificationProvider }
        property var notificationHistory: null
        property var media: PunchiMediaControlService { provider: mediaProvider }
        property var brightness: PunchiBrightnessControlService { provider: brightnessProvider }
        property var audio: PunchiAudioControlService { provider: audioProvider }
        property var network: PunchiNetworkControlService { provider: networkProvider }
        property var bluetooth: PunchiBluetoothControlService { provider: bluetoothProvider }
        property var airplaneMode: PunchiAirplaneModeService {
            network: fakeControls.network
            bluetooth: fakeControls.bluetooth
        }
        property var storage: storageFake
        property var clipboard: clipboardFake
        property var energy: PunchiEnergyService { provider: energyProviderFake }
        property var applicationCatalog: null
        property var applicationSearch: null
    }
    Component {
        id: notificationHistoryFixture
        QtObject {
            property bool available: false
            property int openCalls: 0
            function open(): bool {
                ++openCalls
                return true
            }
        }
    }
    Component { id: spyComponent; SignalSpy {} }
    Component {
        id: wifiNetworkComponent
        QtObject {
            property string name: ""
            property bool connected: false
            property bool known: false
            property real signalStrength: 0.5
            property bool secure: true
            property bool stateChanging: false
            property string failureCode: ""
            property bool eapNetwork: false
        }
    }
    function makeWifiNetwork(parentObj, props) {
        return createTemporaryObject(wifiNetworkComponent, parentObj, props)
    }
    Component {
        id: bluetoothDeviceComponent
        QtObject {
            property string name: ""
            property string address: ""
            property bool connected: false
            property bool paired: false
            property bool pairing: false
            property string icon: "bluetooth"
            property bool batteryAvailable: false
            property real battery: -1
        }
    }
    function makeBluetoothDevice(parentObj, props) {
        return createTemporaryObject(bluetoothDeviceComponent, parentObj, props)
    }
    Component {
        id: fixture
        PunchiTopBarView {
            width: 1280
            height: 800
            now: new Date(2026, 10, 27, 18, 7)
            controls: fakeControls
            onControlCenterKeepOpenRequested: function(value) { controlCenterKeepOpen = value }
        }
    }
    function findItem(parent, name) {
        const owned = findChild(parent, name)
        if (owned) return owned
        function visual(item) {
            if (!item) return null
            if (item.objectName === name) return item
            for (const child of item.children || []) {
                const found = visual(child)
                if (found) return found
            }
            return null
        }
        const direct = visual(parent)
        if (direct) return direct
        for (const id of ["topBarQuickControlsPopup", "topBarEntryPopup"] ) {
            const popup = findChild(parent, id)
            const found = visual(popup ? popup.contentItem : null)
            if (found) return found
        }
        return null
    }
    function openControls(view): void {
        view.openQuickControls()
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "visible", true)
        verify(waitForRendering(view))
    }
    function openEntry(view, id): void {
        // Operation/focus tests explicitly exercise the centre-only destination.
        view.panelItemModes = Object.assign({},view.panelItemModes,{[id]:"hidden"})
        openControls(view)
        const tile = findItem(view, "controlCenterTile-" + id)
        verify(tile !== null && tile.visible)
        if (id === "dnd")
            mouseClick(tile, tile.width / 2, tile.height / 2, Qt.RightButton)
        else
            view.openEntry(id, tile)
        tryCompare(findItem(view, "topBarEntryPopup"), "opened", true)
        verify(waitForRendering(view))
    }
    function resetFakes(): void {
        fakeControls.notificationHistory = null
        notificationProvider.available = true
        notificationProvider.reading = false
        notificationProvider.valid = true
        notificationProvider.ownerState = "present"
        notificationProvider.absenceSettled = false
        notificationProvider.lastError = ""
        notificationProvider.inhibited = false
        notificationProvider.manualActive = false
        notificationProvider.manualWritable = true
        notificationProvider.manualRequests = []
        notificationProvider.manualReturnValue = true
        mediaProvider.players = []
        mediaPlayerA.isPlaying = true
        mediaPlayerA.stopped = false
        mediaPlayerA.nextCalls = 0
        mediaPlayerA.previousCalls = 0
        mediaPlayerA.toggleCalls = 0
        mediaPlayerB.isPlaying = false
        mediaPlayerB.stopped = false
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
        energyProviderFake.available = true
        energyProviderFake.manualInhibitionAvailable = true
        energyProviderFake.manuallyInhibited = false
        energyProviderFake.inhibitionPending = false
        energyProviderFake.inhibitionCalls = []
        energyProviderFake.currentProfile = "balanced"
        energyProviderFake.hasBatteries = false
        energyProviderFake.hasInternalBatteries = false
        energyProviderFake.hasCumulative = false
        energyProviderFake.chargeState = "unknown"
        energyProviderFake.percentKnown = false
        energyProviderFake.percent = -1
        networkProvider.connectionName = ""
        networkProvider.networks = []
        networkProvider.lastRequest = false
        networkProvider.signalStrength = 0.5
        networkProvider.connecting = false
        networkProvider.scannerEnabled = false
        networkProvider.scannerSupported = true
        networkProvider.devicePresent = true
        networkProvider.scannerCalls = 0
        networkProvider.networkConnectSupported = true
        networkProvider.passphraseSupported = true
        networkProvider.connectRequests = []
        networkProvider.connectReturnValue = true
        networkProvider.disconnectRequests = []
        networkProvider.disconnectReturnValue = true
        networkProvider.passphraseRequests = []
        networkProvider.passphraseReturnValue = true
        networkProvider.wwanHardwareEnabled = false
        networkProvider.wwanEnabled = false
        networkProvider.hotspotSupported = false
        networkProvider.hotspotActive = false
        networkProvider.hotspotBusy = false
        networkProvider.hotspotHasSavedConnection = false
        networkProvider.hotspotSsid = ""
        networkProvider.hotspotError = ""
        networkProvider.wwanRequests = []
        networkProvider.hotspotRequests = []
        networkProvider.startSavedHotspotCalls = 0
        networkProvider.stopHotspotCalls = 0
        networkProvider.clearHotspotErrorCalls = 0
        networkProvider.wwanReturnValue = true
        fakeControls.airplaneMode.hasSnapshot = false
        fakeControls.airplaneMode.activationInProgress = false
        fakeControls.airplaneMode.requestTarget = null
        fakeControls.airplaneMode.restoreRequested = false
        fakeControls.airplaneMode.restoreRetryPending = false
        fakeControls.airplaneMode.rememberedWifi = true
        fakeControls.airplaneMode.rememberedBluetooth = false
        fakeControls.airplaneMode.rememberedWwan = false
        bluetoothProvider.powered = false
        bluetoothProvider.blocked = false
        bluetoothProvider.discovering = false
        bluetoothProvider.available = true
        bluetoothProvider.devices = []
        bluetoothProvider.lastRequest = false
        bluetoothProvider.discoverRequests = []
        bluetoothProvider.connectRequests = []
        bluetoothProvider.disconnectRequests = []
        bluetoothProvider.pairRequests = []
        bluetoothProvider.cancelPairRequests = []
        bluetoothProvider.forgetRequests = []
        fakeControls.bluetooth.finish(true, "")
        fakeControls.bluetooth.finishDevice(true, "")
        fakeControls.network.finish(true, "")
        fakeControls.network.finishConnect(true, "")
        storageFake.devices = [{
            id: "/org/freedesktop/UDisks2/drives/Test",
            name: "Test stick",
            volumes: [
                {path: "/org/freedesktop/UDisks2/block_devices/sdb1", label: "Photos", fsType: "ext4", mounted: true, size: 1000, bytesTotal: 1000, bytesAvailable: 400},
                {path: "/org/freedesktop/UDisks2/block_devices/sdb2", label: "Backup", fsType: "exfat", mounted: false, size: 1000, bytesTotal: 1000, bytesAvailable: -1}
            ],
            mountedCount: 1,
            protectedMounted: false,
            canRemove: true,
            ejectable: true
        }]
        storageFake.volumeActions = [{
            id: "gwenview_importer:open",
            label: "Download Photos with Gwenview",
            iconName: "gwenview",
            requiresMount: true
        }, {
            id: "open_in_partitionmanager:open",
            label: "Partition Manager",
            iconName: "partitionmanager",
            requiresMount: false
        }]
        storageFake.pending = false
        storageFake.lastOperation = ""
        storageFake.lastSuccess = false
        storageFake.lastError = ""
        storageFake.calls = []
    }
    function test_connectivityDetailsKeepActionsAndFocusSeparate(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Test Wi-Fi"
        networkProvider.networks = [
            {name: "Test Wi-Fi", connected: true},
            {name: "Guest Wi-Fi", connected: false}
        ]
        bluetoothProvider.powered = true
        bluetoothProvider.devices = [{name: "Test Bluetooth", connected: false, paired: true}]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const card = findItem(view, "topBarControlsCard")
        verify(card !== null)
        compare(card.reducedMotion, true, "the view must forward its reduced-motion state")
        const wifiTile = findItem(view, "topBarWifiSection")
        const wifi = findItem(wifiTile, "topBarControlDetails")
        const bluetooth = findItem(findItem(view, "topBarBluetoothSection"), "topBarControlDetails")
        const list = findItem(view, "topBarConnectivityEntries")
        const back = findItem(view, "topBarConnectivityBack")
        const detail = findItem(view, "topBarConnectivityDetail")
        const surface = findItem(view, "topBarDetailSurface")
        verify(wifi !== null && bluetooth !== null && list !== null && back !== null)
        verify(detail !== null && surface !== null)
        verify(detail.z > surface.z, "the detail must paint above its expanding surface")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        tryCompare(back, "activeFocus", true)
        const connectedCard = findItem(detail, "topBarWifiConnectedCard")
        verify(connectedCard !== null && connectedCard.visible)
        compare(findItem(connectedCard, "topBarNetworkName").text, "Test Wi-Fi")
        compare(list.count, 1)
        compare(list.model[0].name, "Guest Wi-Fi")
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
    function test_keepOpenRetainsOutsideClicksAndExplicitCloseRoutes_data(): var {
        return [{tag: "compact", design: "compact"}, {tag: "split", design: "split"}]
    }
    function test_keepOpenRetainsOutsideClicksAndExplicitCloseRoutes(data): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, controlCenterLayout: data.design
        })
        openControls(view)
        const popup = findItem(view, "topBarQuickControlsPopup")
        const pin = findItem(view, "controlCenterKeepOpen")
        const settingsBtn = findItem(view, "controlCenterSettings")
        verify(pin !== null && settingsBtn !== null)
        compare(pin.display, AbstractButton.IconOnly)
        compare(pin.Accessible.name, "Keep open")
        compare(settingsBtn.display, AbstractButton.IconOnly)
        compare(settingsBtn.Accessible.name, "Control centre settings")
        verify(!pin.checked)
        compare(pin.icon.name, "window-unpin-symbolic")
        mouseClick(pin)
        verify(pin.checked)
        compare(pin.icon.name, "window-pin-symbolic")
        verify(view.controlCenterKeepOpen)
        compare(popup.closePolicy & Popup.CloseOnEscape, Popup.CloseOnEscape)
        compare(popup.closePolicy & Popup.CloseOnPressOutside, 0)
        mouseClick(view, 8, view.height - 8)
        verify(popup.visible)
        pin.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Escape)
        tryCompare(popup, "visible", false)
        openControls(view)
        verify(pin.checked)
        mouseClick(findItem(view, "topBarQuickControls"))
        tryCompare(popup, "visible", false)
        openControls(view)
        mouseClick(findItem(view, "topBarClock"))
        tryCompare(popup, "visible", false)
        verify(findItem(view, "topBarCalendarPopup").visible)
        view.closePopups()
        openControls(view)
        mouseClick(pin)
        verify(!view.controlCenterKeepOpen)
        mouseClick(view, 8, view.height - 8)
        tryCompare(popup, "visible", false)
    }

    function test_splitKeepsContextStableAndStacksInlineWhenNarrow(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, controlCenterLayout: "split"
        })
        view.panelItemModes = {storage:"hidden",media:"hidden"}
        openControls(view)
        verify(view.controlCenterSize.split)
        compare(view.controlCenterSize.popupWidth, view.controlCenterSize.primaryWidth)
        // Design B hides MPRIS/Media and the old side-by-side secondary pane,
        // and embeds the Notifications section vertically below the sliders.
        verify(!findItem(view, "controlCenterSecondary").visible)
        verify(!findItem(view, "topBarMediaSection").visible)
        const notificationsSection = findItem(view, "controlCenterNotificationsSection")
        verify(notificationsSection !== null && notificationsSection.visible)
        verify(!findItem(view, "topBarNotifications").visible)
        verify(findItem(view, "notificationHistoryDisabled").visible)

        const enableSpy = createTemporaryQmlObject('import QtTest; SignalSpy { signalName: "enableNotificationFallbackRequested" }', test)
        enableSpy.target = view
        const enableButton = findItem(view, "notificationHistoryEnableFallback")
        const plasmaHint = findItem(view, "notificationHistoryPlasmaHint")
        verify(enableButton !== null && enableButton.visible)
        compare(enableButton.text, "Show notifications here")
        verify(plasmaHint !== null && !plasmaHint.visible)
        enableButton.clicked()
        compare(enableSpy.count, 1)

        // When Punchi notifications are already enabled but Plasma still owns them,
        // hide the button and show the plain-language restart hint instead.
        view.notificationFallbackEnabled = true
        view.notificationFallbackHistoryEnabled = true
        tryCompare(enableButton, "visible", false)
        tryCompare(plasmaHint, "visible", true)
        view.notificationFallbackEnabled = false
        view.notificationFallbackHistoryEnabled = false

        const settingsSpy = createTemporaryQmlObject('import QtTest; SignalSpy { signalName: "settingsModuleRequested" }', test)
        settingsSpy.target = view
        const settingsBtn = findItem(view, "notificationHistorySettings")
        verify(settingsBtn !== null && settingsBtn.visible)
        settingsBtn.clicked()
        compare(settingsSpy.count, 1)
        compare(settingsSpy.signalArguments[0][0], "notifications")
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "visible", false)

        openControls(view)
        view.width = 500
        verify(waitForRendering(view))
        compare(view.controlCenterLayout, "split")
        verify(findItem(view, "controlCenterNotificationsSection").visible)
        view.width = 1280
        verify(waitForRendering(view))
        verify(findItem(view, "controlCenterNotificationsSection").visible)
    }

    Component {
        id: trayProviderFixture
        QtObject { property ListModel allItems: ListModel {} }
    }

    function test_elasticTrayOrdersAppsAndIndicatorsInOneSweep(): void {
        resetFakes()
        const provider = createTemporaryObject(trayProviderFixture, test)
        const items = provider.allItems
        for (const id of ["spectacle", "alpha", "beta"]) {
            items.append({itemKey: id, itemId: id, title: id, toolTipTitle: id,
                toolTipText: "", iconSource: "folder", overlayIconSource: "",
                status: "Active", needsAttention: false, hasMenu: false, itemIsMenu: false})
        }
        fakeControls.tray = provider
        try {
            const view = createTemporaryObject(fixture, test, {
                trayAutoHideEnabled: true, trayEnabled: true, reducedMotion: false
            })
            const group = findItem(view, "topBarTrayRevealGroup")
            const first = findItem(view, "topBarExpandableTrayItem-alpha")
            const second = findItem(view, "topBarExpandableTrayItem-beta")
            const wifi = findItem(view, "panelExpandableIndicator-wifi")
            const recording = findItem(view, "topBarTrayItem-spectacle")
            verify(waitForRendering(view))
            verify(recording.visible && recording.enabled)
            verify(group.itemCount >= 3)
            const arrivals = []
            for (const icon of [first, second, wifi]) {
                icon.opacityChanged.connect(function() {
                    if (icon.opacity > 0.1 && !arrivals.includes(icon.objectName))
                        arrivals.push(icon.objectName)
                })
            }
            group.controller.openByTouch()
            tryVerify(() => first.opacity > 0.25 && wifi.opacity === 0)
            verify(!wifi.enabled)
            verify(recording.enabled && recording.opacity === 1)
            tryCompare(group, "sweepProgress", 1)
            compare(arrivals, [first.objectName, second.objectName, wifi.objectName])
            for (const icon of [first, second, wifi])
                verify(icon.enabled && icon.opacity === 1)
            group.controller.dismissFromOutsideTouch()
            tryVerify(() => group.sweepProgress < 1)
            group.controller.openByTouch()
            view.reducedMotion = true
            compare(group.sweepProgress, 1)
            verify(wifi.enabled && wifi.opacity === 1)
        } finally {
            fakeControls.tray = null
        }
    }

    function test_elasticTrayKeepsChevronAndPinnedVolumeStationary(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            trayAutoHideEnabled: true, trayEnabled: false, reducedMotion: false,
            panelItemModes: { volume: "shown" }
        })
        const group = findItem(view, "topBarTrayRevealGroup")
        const arrow = group.chevronButton
        const volume = findItem(view, "panelIndicator-volume")
        const wifi = findItem(view, "panelExpandableIndicator-wifi")
        verify(waitForRendering(view))
        const origin = arrow.mapToItem(view, 0, 0).x
        const pinned = volume.mapToItem(view, 0, 0).x
        mouseMove(arrow, arrow.width / 2, arrow.height / 2)
        tryCompare(group, "expanded", true)
        tryVerify(() => group.revealProgress > 1.15)
        const overshoot = wifi.mapToItem(view, 0, 0).x
        fuzzyCompare(arrow.mapToItem(view, 0, 0).x, origin, 1)
        fuzzyCompare(volume.mapToItem(view, 0, 0).x, pinned, 1)
        tryCompare(group, "revealProgress", 1)
        verify(wifi.mapToItem(view, 0, 0).x > overshoot + group.contentWidth * 0.1)
        mouseMove(view, 400, 400)
    }

    function test_autoHideWithSystemIndicatorsOnly(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            trayAutoHideEnabled: true, trayEnabled: false, reducedMotion: true,
            panelItemModes: { volume: "shown", camera: "hidden" }
        })
        const group = findItem(view, "topBarTrayRevealGroup")
        verify(view.expandableIndicatorIds.includes("wifi"))
        tryCompare(group, "active", true)
        verify(findItem(view, "panelIndicator-volume").visible)
        verify(!findItem(view, "panelIndicator-wifi").visible)
        const arrow = group.chevronButton
        verify(waitForRendering(view))
        mouseMove(arrow, arrow.width / 2, arrow.height / 2)
        tryCompare(group, "expanded", true)
        const wifi = findItem(view, "panelExpandableIndicator-wifi")
        tryCompare(wifi, "visible", true)
        tryVerify(() => group.clipWidth >= wifi.width)
        mouseMove(wifi, wifi.width / 2, wifi.height / 2)
        tryCompare(group.controller, "contentHovered", true)
        mouseMove(view, 400, 400)
        tryCompare(group, "expanded", false)
        group.controller.openByTouch()
        verify(group.expanded)
        view.visible = false
        tryCompare(group, "expanded", false)
        view.visible = true
        try {
            fakeControls.camera = { available: true, inUse: true, statusText: "In use" }
            tryCompare(view, "criticalHold", true)
            const camera = findItem(view, "panelIndicator-camera")
            tryCompare(camera, "visible", true)
            view.width = 300
            tryCompare(group, "visible", false)
            verify(camera.visible)
            view.width = 1280
            tryCompare(group, "active", true)
            view.panelCanAutoHide = true
            view.trayAutoHideEnabled = false
            verify(camera.visible)
            view.panelCanAutoHide = false
            verify(!camera.visible)
            view.panelCanAutoHide = true
            verify(camera.visible)
        } finally {
            fakeControls.camera = null
        }
        tryCompare(view, "criticalHold", false)
        verify(!findItem(view, "panelIndicator-camera").visible)
    }
    function test_panelWifiSignalUsesNativeLevelsWithoutRadioRequests(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const wifi = findItem(view, "panelIndicator-wifi")
        for (const entry of [{value:0, icon:0}, {value:0.19, icon:20}, {value:0.2, icon:40},
                {value:0.4, icon:60}, {value:0.6, icon:80}, {value:0.8, icon:100}, {value:1, icon:100}]) {
            networkProvider.signalStrength = entry.value
            compare(wifi.iconName, "network-wireless-" + entry.icon + "-symbolic")
        }
        compare(networkProvider.lastRequest, false, "Reading strength must not request a radio change")
        networkProvider.signalStrength = -1
        compare(wifi.iconName, "network-wireless-symbolic")
        networkProvider.connected = false
        compare(wifi.iconName, "network-wireless-disconnected-symbolic")
        networkProvider.connecting = true
        compare(fakeControls.network.statusText, "Connecting")
        networkProvider.connecting = false
        networkProvider.wirelessEnabled = false
        compare(wifi.iconName, "network-wireless-off-symbolic")
    }
    function test_secondClickOnTheTriggerClosesItsPopup(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        verify(waitForRendering(view))
        for (const pair of [["panelIndicator-wifi", "topBarEntryPopup"],
                            ["topBarQuickControls", "topBarQuickControlsPopup"],
                            ["topBarClock", "topBarCalendarPopup"]]) {
            const button = findItem(view, pair[0])
            const popup = findItem(view, pair[1])
            verify(button !== null && popup !== null, pair[0])
            tryCompare(button, "visible", true)
            mouseMove(button, button.width / 2, button.height / 2)
            mouseClick(button)
            tryCompare(popup, "visible", true)
            // With the pointer still on the trigger, its press must not close
            // the card early: the click alone closes it, and nothing reopens it.
            compare(popup.closePolicy & Popup.CloseOnPressOutside, 0, pair[0])
            mouseClick(button)
            tryCompare(popup, "visible", false)
            wait(Kirigami.Units.longDuration * 2)
            compare(popup.visible, false, pair[0])
            compare(view.popupOpen, false, pair[0])
            // Away from the trigger, a press outside still closes the card.
            mouseClick(button)
            tryCompare(popup, "visible", true)
            mouseMove(view, 8, view.height - 8)
            compare(popup.closePolicy & Popup.CloseOnPressOutside, Popup.CloseOnPressOutside, pair[0])
            mouseClick(view, 8, view.height - 8)
            tryCompare(popup, "visible", false)
        }
    }
    function test_panelBluetoothIconDistinguishesOperationalAndConnected(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const button = findItem(view, "panelIndicator-bluetooth")
        compare(button.iconName, "network-bluetooth-inactive-symbolic")
        bluetoothProvider.powered = true
        tryCompare(button, "visible", true)
        compare(button.iconName, "network-bluetooth-symbolic")
        bluetoothProvider.devices = [{name:"Owned device", connected:true}]
        compare(button.iconName, "network-bluetooth-activated-symbolic")
        bluetoothProvider.blocked = true
        tryCompare(button, "visible", false)
        compare(button.iconName, "network-bluetooth-inactive-symbolic")
    }

    function test_panelUsesNativeStorageAndPlaybackStatusIcons(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {panelShowAll:true})
        const storage = findItem(view, "panelIndicator-storage")
        compare(storage.iconName, "device-notifier-symbolic")
        for (const id of ["wifi", "bluetooth", "brightness", "volume", "media", "storage"])
            verify(findItem(view, "panelIndicator-" + id).iconName.endsWith("-symbolic"))
        const media = findItem(view, "panelIndicator-media")
        compare(media.iconName, "media-playback-stopped-symbolic")
        mediaProvider.players = [mediaPlayerA]
        compare(media.iconName, "media-playback-playing-symbolic")
        mediaPlayerA.isPlaying = false
        compare(media.iconName, "media-playback-paused-symbolic")
        mediaPlayerA.stopped = true
        compare(media.iconName, "media-playback-stopped-symbolic")
        view.panelShowAll = false
        tryCompare(media, "visible", false)
    }

    function test_panelIconsFollowTheirLocalThemePalette(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {panelShowAll:true})
        for (const id of ["wifi", "bluetooth", "brightness", "volume", "media", "storage"]) {
            const button = findItem(view, "panelIndicator-" + id)
            const icon = findItem(button, "topBarButtonIcon")
            // Change only the attached theme of the test-owned control. This
            // exercises its live color source without changing desktop settings.
            button.Kirigami.Theme.inherit = false
            button.Kirigami.Theme.textColor = Qt.rgba(0.1,0.15,0.2,1)
            tryCompare(icon, "color", button.Kirigami.Theme.textColor)
            const before = String(icon.color)
            button.Kirigami.Theme.textColor = Qt.rgba(0.9,0.92,0.95,1)
            tryVerify(function() { return String(icon.color) !== before }, 2000,
                "Each panel icon must react to its theme palette")
            compare(icon.color, button.contentColor)
        }
    }

    function test_energyIndicatorStaysAvailableAcrossPowerStates(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        verify(waitForRendering(view))
        const indicator = findItem(view, "panelIndicator-energy")
        verify(indicator.visible)
        compare(indicator.text, "Power Management")
        compare(findItem(view, "topBarTrayStatus"), null)
        openControls(view)
        compare(findItem(view, "controlCenterTile-energy"), null)
        verify(findItem(view, "controlCenterTile-inhibit").visible)
        view.closePopups()
        tryCompare(view, "popupOpen", false)
        mouseClick(indicator)
        tryVerify(() => findItem(view, "topBarEnergyControl") !== null)
        verify(findItem(view, "energyProfileSection").visible)
        compare(findItem(view, "topBarEntryPopup").anchorItem, indicator)
        verify(waitForRendering(view))
        mouseClick(findItem(view, "energyDetailBack"))
        tryCompare(view, "popupOpen", false)

        energyProviderFake.currentProfile = "power-saver"
        tryCompare(indicator, "visible", true)
        verify(indicator.hasAccentColor)
        compare(view.activePowerProfileColorId, "blue")
        view.powerSaverColor = "amber"
        compare(view.activePowerProfileColorId, "amber")
        energyProviderFake.currentProfile = "performance"
        compare(view.activePowerProfileColorId, "red")
        view.powerProfileColorEnabled = false
        compare(indicator.hasAccentColor, false)
        energyProviderFake.currentProfile = "balanced"
        energyProviderFake.hasBatteries = true
        energyProviderFake.hasInternalBatteries = true
        energyProviderFake.hasCumulative = true
        energyProviderFake.percentKnown = true
        energyProviderFake.percent = 100
        energyProviderFake.chargeState = "fullyCharged"
        tryCompare(indicator, "text", "Power and battery")
        verify(indicator.visible)
        energyProviderFake.chargeState = "discharging"
        verify(indicator.visible)
        // Profiles saved before the fixed placement may still contain the old mode.
        view.panelItemModes = {energy: "hidden"}
        verify(indicator.visible)
        view.width = 380
        tryVerify(() => view.energyIndicatorReservation >= indicator.implicitWidth)
        verify(waitForRendering(view))
        verify(indicator.visible)
        const bounds = indicator.mapToItem(view, 0, 0)
        verify(bounds.x >= 0 && bounds.x + indicator.width <= view.width)
        energyProviderFake.available = false
        tryCompare(indicator, "visible", false)
    }

    function test_energyTrayPointerActionsUseTheSharedBalloon(): void {
        resetFakes()
        energyProviderFake.hasBatteries = true
        energyProviderFake.hasInternalBatteries = true
        energyProviderFake.hasCumulative = true
        energyProviderFake.percentKnown = true
        energyProviderFake.percent = 99
        energyProviderFake.chargeState = "discharging"
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        view.showBatteryPercentageRequested.connect(value => { view.showBatteryPercentage = value })
        verify(waitForRendering(view))
        const button = findItem(view, "panelIndicator-energy")
        verify(button.visible)
        compare(findItem(button, "topBarBatteryPercentageChip"), null)
        const plainWidth = button.implicitWidth
        verify(button.toolTipText.includes("Battery at 99%"))
        verify(button.toolTipText.includes("Power Profile: Balanced"))
        verify(button.toolTipText.includes("Middle-click to block"))
        const before = energyProviderFake.inhibitionCalls.length
        mouseClick(button, button.width / 2, button.height / 2, Qt.MiddleButton)
        compare(energyProviderFake.inhibitionCalls.length, before + 1)
        compare(energyProviderFake.manuallyInhibited, true)
        compare(view.popupOpen, false)
        verify(button.toolTipText.includes("Middle-click to resume"))
        mouseClick(button, button.width / 2, button.height / 2, Qt.MiddleButton)
        compare(energyProviderFake.manuallyInhibited, false)
        mouseWheel(button, button.width / 2, button.height / 2, 0, -120)
        compare(energyProviderFake.currentProfile, "performance")
        mouseWheel(button, button.width / 2, button.height / 2, 0, 120)
        compare(energyProviderFake.currentProfile, "balanced")

        mouseClick(button, button.width / 2, button.height / 2, Qt.RightButton)
        compare(view.entryId, "energyMenu")
        const popup = findItem(view, "topBarEntryPopup")
        compare(popup.anchorItem, button)
        verify(waitForRendering(view))
        const percentage = findItem(view, "topBarBatteryPercentageAction")
        verify(percentage !== null && percentage.visible && !percentage.checked)
        mouseClick(percentage)
        tryCompare(view, "popupOpen", false)
        compare(view.showBatteryPercentage, true)
        tryVerify(() => findItem(button, "topBarBatteryPercentageChip")?.visible === true)
        verify(waitForRendering(view))
        const chip = findItem(button, "topBarBatteryPercentageChip")
        const icon = findItem(button, "topBarButtonIcon")
        compare(chip.displayText, "99%")
        verify(chip.mapToItem(button, 0, 0).x >= icon.mapToItem(button, icon.width, 0).x)
        const chipWidth = button.implicitWidth
        verify(chipWidth > plainWidth)
        verify(view.energyIndicatorReservation >= chipWidth)
        energyProviderFake.percent = 4
        compare(chip.displayText, "4%")
        compare(button.implicitWidth, chipWidth)
        const widePanel = view.width
        view.width = 380
        verify(waitForRendering(view))
        verify(button.visible)
        const bounds = button.mapToItem(view, 0, 0)
        verify(bounds.x >= 0 && bounds.x + button.width <= view.width)
        view.width = widePanel
        verify(waitForRendering(view))
        const settings = createTemporaryObject(spyComponent, test)
        settings.target = view
        settings.signalName = "settingsModuleRequested"
        mouseClick(button, button.width / 2, button.height / 2, Qt.RightButton)
        verify(waitForRendering(view))
        mouseClick(findItem(view, "topBarEnergyInformationAction"))
        compare(settings.signalArguments[0][0], "energyInfo")
        tryCompare(view, "popupOpen", false)
        energyProviderFake.chargeState = "fullyCharged"
        tryVerify(() => findItem(button, "topBarBatteryPercentageChip") === null)
        compare(button.implicitWidth, plainWidth)

        verify(button.visible)
        mouseClick(button)
        tryVerify(() => findItem(view, "topBarEnergyControl") !== null)
        compare(popup.anchorItem, button)
    }

    function test_clipboardRoutesToKlipperWithoutMountingAnEmptyBalloon(): void {
        resetFakes()
        clipboardFake.available = true
        const view = createTemporaryObject(fixture,test,{reducedMotion:true,panelShowAll:true})
        verify(waitForRendering(view))
        const spy = createTemporaryObject(spyComponent,test)
        spy.target = view
        spy.signalName = "clipboardRequested"
        const button = findItem(view,"panelIndicator-clipboard")
        compare(button.iconName,"klipper-symbolic")
        mouseClick(button)
        compare(spy.count,1)
        compare(findItem(view,"topBarEntryPopup").openRequested,false)
        view.panelShowAll = false
        view.panelItemModes = {clipboard:"hidden"}
        openControls(view)
        compare(button.visible,false)
        compare(findItem(view,"controlCenterTile-clipboard"), null)
        view.controlCenterShowAll = true
        compare(findItem(view,"controlCenterTile-clipboard"), null)
        compare(spy.count,1)
        view.closePopups()
        tryCompare(view,"popupOpen",false)
        clipboardFake.available = false
        view.panelItemModes = {clipboard:"shown"}
        verify(waitForRendering(view))
        verify(button.visible && !button.enabled)
        openControls(view)
        compare(findItem(view,"controlCenterTile-clipboard"), null)
        clipboardFake.available = true
    }
    function test_entryBalloonsGiveTheirLoadedControlsVisibleGeometry_data(): var {
        return [
            {tag:"wifi",id:"wifi",control:"topBarConnectivityDetail"},
            {tag:"bluetooth",id:"bluetooth",control:"topBarConnectivityDetail"},
            {tag:"brightness",id:"brightness",control:"topBarBrightnessDetail"},
            {tag:"volume",id:"volume",control:"topBarAudioDetail"},
            {tag:"media",id:"media",control:"topBarMediaControl"},
            {tag:"dnd",id:"dnd",control:"topBarDoNotDisturbControl"},
            {tag:"storage",id:"storage",control:"topBarStorageControl"}
        ]
    }
    function test_entryBalloonsGiveTheirLoadedControlsVisibleGeometry(data): void {
        resetFakes()
        const view = createTemporaryObject(fixture,test,{reducedMotion:true,panelShowAll:true})
        verify(waitForRendering(view))
        if (data.id === "dnd") {
            openEntry(view, "dnd")
        } else {
            mouseClick(findItem(view,"panelIndicator-" + data.id))
        }
        const popup = findItem(view,"topBarEntryPopup")
        tryCompare(popup,"opened",true)
        verify(waitForRendering(view))
        const viewport = findItem(view,"topBarEntryContent")
        const control = viewport.loadedControl
        verify(control !== null)
        compare(control.objectName,data.control)
        verify(viewport.width > 100 && viewport.height > 0,"The clipping viewport must have usable geometry")
        fuzzyCompare(viewport.width,popup.width-popup.inset*2,1)
        verify(control.visible && control.width > 100 && control.height > 0)
        verify(control.width <= viewport.width + 1)
        if (data.id === "dnd") {
            const settings = findItem(control,"topBarDoNotDisturbSettings")
            const spy = createTemporaryObject(spyComponent,test)
            spy.target = view
            spy.signalName = "settingsModuleRequested"
            mouseClick(settings)
            compare(spy.count,1,"A real pointer click must reach the visible control")
        }
    }
    function test_centreTilesHaveOneVisualLabelAndAnAccessibleName(): void {
        resetFakes()
        const view = createTemporaryObject(fixture,test,{reducedMotion:true})
        openControls(view)
        for (const id of ["dnd","storage"]) {
            const tile = findItem(view,"controlCenterTile-" + id)
            compare(tile.text, "", "The native style must not paint a button label")
            verify(tile.label.length > 0)
            compare(tile.Accessible.name, tile.label)
            const tip = findItem(tile, "controlCenterTileTooltip")
            verify(tip !== null)
            compare(tip.text, tile.tooltipLabel)
            compare(tip.delay, Kirigami.Units.toolTipDelay)
            compare(tip.focus, false)
            verify(tip.background && tip.background.tailHeight > 0)
            compare(findItem(tile, "controlCenterTileLabel"), null)
        }
    }
    function test_quickTilesFitOneRectangularRowAndPageWithKeyboard(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            screenCaptureAvailable: true,
            controlCenterShowAll: true,
            controlCenterLayout: "compact"
        })
        openControls(view)
        const strip = findItem(view, "controlCenterTiles")
        const names = ["dnd", "storage", "inhibit", "screenshot"]
        const firstRow = names.map(id => findItem(view, "controlCenterTile-" + id))
        const screenshotTile = firstRow[3]
        tryCompare(strip, "pageSize", 4)
        compare(strip.pageCount, 2)
        for (let index = 0; index < firstRow.length; ++index) {
            const tile = firstRow[index]
            verify(tile.visible)
            compare(tile.y, firstRow[0].y)
            verify(tile.width > tile.height)
            verify(tile.x + tile.width <= strip.width)
            const icon = findItem(tile, "controlCenterTileIcon")
            verify(icon !== null && icon.isMask === true)
            verify(icon.width >= Kirigami.Units.iconSizes.medium)
            compare(icon.width, icon.height)
            compare(findItem(tile, "controlCenterTileLabel"), null)
            compare(tile.Accessible.name, tile.label)
            compare(findItem(tile, "controlCenterTileTooltip").text, tile.tooltipLabel)
            const center = icon.mapToItem(tile, icon.width / 2, icon.height / 2)
            fuzzyCompare(center.x, tile.width / 2, 1.0)
            fuzzyCompare(center.y, tile.height / 2, 1.0)
        }
        compare(firstRow[1].deviceCount, 1)
        verify(findItem(firstRow[1], "controlCenterTileBadge").visible)
        notificationProvider.inhibited = true
        tryCompare(firstRow[0], "dndActive", true)

        // Direct click on the inhibition tile toggles sleep/lock suppression without closing the centre.
        const inhibitTile = firstRow[2]
        compare(inhibitTile.inhibitActive, false)
        mouseClick(inhibitTile)
        compare(energyProviderFake.inhibitionCalls, [true])
        compare(inhibitTile.inhibitActive, true)
        compare(inhibitTile.tileActive, true)
        compare(inhibitTile.Accessible.checked, true)
        verify(findItem(view, "topBarQuickControlsPopup").visible)
        mouseClick(inhibitTile)
        compare(energyProviderFake.inhibitionCalls, [true, false])
        compare(inhibitTile.inhibitActive, false)

        verify(findItem(view, "controlCenterTilePages").visible)
        screenshotTile.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        tryCompare(strip, "currentPage", 1)
        const recorder = findItem(view, "controlCenterTile-record")
        tryCompare(recorder, "activeFocus", true)
        verify(!screenshotTile.visible)
        keyClick(Qt.Key_Left)
        tryCompare(strip, "currentPage", 0)
        tryCompare(screenshotTile, "activeFocus", true)
        keyClick(Qt.Key_End)
        tryCompare(strip, "currentPage", 1)
        tryCompare(findItem(view, "controlCenterTile-airplane"), "activeFocus", true)
        keyClick(Qt.Key_Home)
        tryCompare(strip, "currentPage", 0)
        tryCompare(firstRow[0], "activeFocus", true)

        view.width = Kirigami.Units.gridUnit * 13
        tryVerify(() => strip.pageSize < 4)
        verify(strip.pageCount > 2)
        for (const tile of firstRow) {
            if (tile.visible) verify(tile.x + tile.width <= strip.width)
        }
    }

    function test_tilesUseThemeIconsAddPlaceholdersAndElasticWheelPaging(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            screenCaptureAvailable: true,
            controlCenterShowAll: true,
            controlCenterLayout: "compact"
        })
        openControls(view)
        const strip = findItem(view, "controlCenterTiles")
        const viewport = findItem(view, "controlCenterTileViewport")
        tryCompare(strip, "pageSize", 4)
        compare(strip.pageCount, 2)
        compare(strip.emptySlotCount, 2)

        const expectedIcons = {
            dnd: "notifications-symbolic",
            storage: "device-notifier-symbolic",
            inhibit: "system-suspend-uninhibited-symbolic",
            screenshot: "camera-photo-symbolic",
            record: "media-record-symbolic",
            airplane: "network-flightmode-on-symbolic"
        }
        for (const id of Object.keys(expectedIcons)) {
            const tile = findItem(view, "controlCenterTile-" + id)
            const icon = findItem(tile, "controlCenterTileIcon")
            verify(icon !== null)
            compare(icon.isMask, true)
            compare(icon.source, expectedIcons[id])
        }
        notificationProvider.inhibited = true
        tryCompare(findItem(findItem(view, "controlCenterTile-dnd"), "controlCenterTileIcon"),
            "source", "notifications-disabled-symbolic")
        energyProviderFake.manuallyInhibited = true
        tryCompare(findItem(findItem(view, "controlCenterTile-inhibit"), "controlCenterTileIcon"),
            "source", "system-suspend-inhibited-symbolic")

        // Wheel down switches from page 0 to page 1 and clamps at last page; wheel up returns to page 0.
        compare(strip.currentPage, 0)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120)
        compare(strip.currentPage, 1)
        compare(viewport.visualPage, 1)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120)
        compare(strip.currentPage, 1)

        // Remaining page slots show "+" placeholders with matching tile geometry.
        const addTile0 = findItem(view, "controlCenterTileAdd-0")
        const addTile1 = findItem(view, "controlCenterTileAdd-1")
        verify(addTile0 !== null && addTile0.visible)
        verify(addTile1 !== null && addTile1.visible)
        compare(findItem(view, "controlCenterTileAdd-2"), null)
        compare(findItem(view, "controlCenterTileAdd-3"), null)
        compare(addTile0.width, strip.tileWidth)
        compare(addTile0.height, strip.tileHeight)
        compare(addTile0.Accessible.name, "Add")
        const addTip0 = findItem(addTile0, "controlCenterTileAddTooltip")
        verify(addTip0 !== null)
        compare(addTip0.text, "Add")
        compare(addTip0.delay, Kirigami.Units.toolTipDelay)
        verify(addTip0.background && addTip0.background.tailHeight > 0)
        compare(findItem(addTile0, "controlCenterTileAddLabel"), null)
        const addIcon0 = findItem(addTile0, "controlCenterTileAddIcon")
        compare(addIcon0.source, "list-add")
        compare(addIcon0.width, Kirigami.Units.iconSizes.medium)
        const addCenter = addIcon0.mapToItem(addTile0, addIcon0.width / 2, addIcon0.height / 2)
        fuzzyCompare(addCenter.x, addTile0.width / 2, 1.0)
        fuzzyCompare(addCenter.y, addTile0.height / 2, 1.0)

        // Hovering a tile shows its label in a delayed speech-balloon tooltip and hiding/leaving dismisses it.
        const dndTile = findItem(view, "controlCenterTile-dnd")
        const dndTip = findItem(dndTile, "controlCenterTileTooltip")
        verify(dndTip !== null)
        mouseMove(viewport, 4, viewport.height / 2)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, 120)
        tryCompare(strip, "currentPage", 0)
        mouseMove(dndTile, dndTile.width / 2, dndTile.height / 2)
        tryCompare(dndTip, "opened", true)
        verify(dndTip.background && dndTip.background.tailHeight > 0)
        verify(dndTip.effectiveTailEdge === "bottom" || dndTip.effectiveTailEdge === "top")
        const tipWindowPos = dndTip.parent.mapToItem(view.Window.contentItem, dndTip.x, dndTip.y)
        verify(tipWindowPos.x >= dndTip.edgeMargin)
        verify(tipWindowPos.x + dndTip.width <= view.Window.contentItem.width - dndTip.edgeMargin)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120)
        tryCompare(strip, "currentPage", 1)
        tryCompare(dndTip, "opened", false)
        mouseMove(addTile0, addTile0.width / 2, addTile0.height / 2)
        tryCompare(addTip0, "opened", true)
        mouseMove(view, 4, view.height - 4)
        tryCompare(addTip0, "opened", false)

        // Elastic wheel paging settles smoothly when reducedMotion is disabled.
        view.reducedMotion = false
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, 120)
        tryCompare(strip, "currentPage", 0)
        tryCompare(viewport, "visualPage", 0)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120)
        tryCompare(strip, "currentPage", 1)
        tryCompare(viewport, "visualPage", 1)

        // Clicking an "Add" placeholder opens the inline quick app picker.
        const card = findItem(view, "topBarControlsCard")
        mouseClick(addTile0)
        tryCompare(card, "detailSection", "addApp")
    }

    function test_captureTilesDispatchAfterClosingTheCentre(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            screenCaptureAvailable: true,
            controlCenterKeepOpen: true,
            controlCenterShowAll: true
        })
        const popup = findItem(view, "topBarQuickControlsPopup")
        const requests = []
        view.screenCaptureRequested.connect(recording => {
            requests.push({recording: recording, popupVisible: popup.visible})
        })
        for (const mode of ["screenshot", "record"]) {
            openControls(view)
            tryCompare(popup, "opened", true)
            const strip = findItem(view, "controlCenterTiles")
            const tile = findItem(view, "controlCenterTile-" + mode)
            if (mode === "record") {
                verify(strip.focusTileById(mode))
                verify(tile.visible && tile.enabled)
                keyClick(Qt.Key_Space)
            } else {
                verify(tile.visible && tile.enabled)
                mouseClick(tile)
            }
            tryVerify(() => requests.length === (mode === "record" ? 2 : 1))
            verify(!requests[requests.length - 1].popupVisible)
            compare(requests[requests.length - 1].recording, mode === "record")
        }
        view.screenCaptureAvailable = false
        openControls(view)
        verify(!findItem(view, "controlCenterTile-screenshot").visible)
        verify(!findItem(view, "controlCenterTile-record").visible)
        compare(requests.length, 2)
    }

    function test_repeatedPanelClicksReleaseTransientEmphasis(): void {
        resetFakes()
        const view = createTemporaryObject(fixture,test,{reducedMotion:true,panelShowAll:true})
        verify(waitForRendering(view))
        const names = ["panelIndicator-wifi","panelIndicator-brightness","panelIndicator-volume",
            "panelIndicator-media","topBarSearch"]
        for (const name of names) {
            mouseClick(findItem(view,name))
            verify(waitForRendering(view))
            compare(names.filter(id=>findItem(view,id).selected).length <= 1,true)
        }
        tryCompare(view,"popupOpen",false)
        mouseMove(findItem(view, "topBarSearch"))
        tryCompare(findItem(view, "topBarSearch"), "hoverEmphasis", true)
        mouseMove(view,view.width/2,view.height*0.75)
        verify(waitForRendering(view))
        for (const name of names) {
            const button = findItem(view,name)
            verify(!button.pressed && !button.selected && !button.hoverEmphasis)
            compare(button.background.color.a,0)
        }
    }

    function test_panelHoverHasOneOwnerAndDoesNotCompeteWithSelection(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion:true, panelShowAll:true})
        verify(waitForRendering(view))
        const volume = findItem(view,"panelIndicator-volume")
        const brightness = findItem(view,"panelIndicator-brightness")
        mouseClick(volume)
        tryCompare(findItem(view,"topBarEntryPopup"),"opened",true)
        mouseMove(brightness,brightness.width/2,brightness.height/2)
        verify(waitForRendering(view))
        verify(volume.selected)
        compare(brightness.hoverEmphasis,false)
        compare(brightness.background.color.a,0)
        view.closePopups()
        tryCompare(findItem(view,"topBarEntryPopup"),"visible",false)
        // Hover moves between controls independently of the popup selection.
        mouseMove(brightness,brightness.width/2,brightness.height/2)
        verify(waitForRendering(view))
        verify(brightness.hoverEmphasis)
        verify(!volume.hoverEmphasis)
        mouseMove(view,view.width/2,view.height*0.75)
        verify(waitForRendering(view))
        compare(brightness.hoverEmphasis,false)
        compare(volume.hoverEmphasis,false)
        compare(brightness.background.color.a,0)
        compare(volume.background.color.a,0)
    }

    function test_notificationBellOnlyOpensHistory(): void {
        resetFakes()
        const history = createTemporaryObject(notificationHistoryFixture, test)
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        fakeControls.notificationHistory = history
        const bell = findItem(view, "topBarNotifications")
        verify(!bell.visible)
        history.available = true
        tryCompare(bell, "visible", true)
        verify(waitForRendering(view))
        compare(bell.toolTipText, "Notifications")
        mouseClick(bell)
        compare(history.openCalls, 1)
        compare(notificationProvider.manualRequests, [])
        notificationProvider.inhibited = true
        verify(bell.visible)
        bell.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        compare(history.openCalls, 2)
        compare(notificationProvider.manualRequests, [])
        view.panelItemModes = {notifications: "hidden"}
        tryCompare(bell, "visible", false)
        view.panelShowAll = true
        tryCompare(bell, "visible", true)
        history.available = false
        tryCompare(bell, "visible", false)
    }

    function test_doNotDisturbPlacementIsExclusiveToControlCentre(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        notificationProvider.inhibited = true
        for (const legacyMode of ["auto", "shown", "hidden"]) {
            view.panelItemModes = {dnd: legacyMode, storage: "hidden"}
            for (const showAll of [false, true]) {
                view.panelShowAll = showAll
                compare(findItem(view, "panelIndicator-dnd"), null)
            }
        }
        view.panelShowAll = false
        view.openEntry("dnd", findItem(view, "topBarQuickControls"))
        compare(view.popupOpen, false)
        openControls(view)
        const tile = findItem(view, "controlCenterTile-dnd")
        verify(tile.visible)
        verify(findItem(view, "controlCenterTile-storage").visible)
        tile.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Menu)
        const popup = findItem(view, "topBarEntryPopup")
        tryCompare(popup, "opened", true)
        const quickButton = findItem(view, "topBarQuickControls")
        compare(popup.anchorItem, quickButton)
        const anchorX = quickButton.mapToItem(view, quickButton.width / 2, 0).x
        fuzzyCompare(popup.x + popup.pointerX, anchorX, 1)
        compare(view.entryId, "dnd")
        verify(findItem(view, "topBarDoNotDisturbControl") !== null)
        compare(notificationProvider.manualRequests.length, 0)
        keyClick(Qt.Key_Escape)
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "opened", true)
        tryCompare(findItem(view, "controlCenterTile-dnd"), "activeFocus", true)
    }
    function test_centreTileEscapeRestoresTheCentreAndTileFocus(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openEntry(view, "storage")
        const entryPopup = findItem(view, "topBarEntryPopup")
        const quickButton = findItem(view, "topBarQuickControls")
        compare(entryPopup.anchorItem, quickButton)
        keyClick(Qt.Key_Escape)
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "opened", true)
        tryCompare(findItem(view, "controlCenterTile-storage"), "activeFocus", true)
        view.openCalendar()
        tryCompare(findItem(view, "topBarCalendarPopup"), "opened", true)
        compare(findItem(view, "topBarQuickControlsPopup").openRequested, false)
    }
    function test_dndTileTogglesDirectlyWithoutSeparateDialog(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true
        })
        openControls(view)
        const quickPopup = findItem(view, "topBarQuickControlsPopup")
        const entryPopup = findItem(view, "topBarEntryPopup")
        const dndIndicator = findItem(view, "panelIndicator-dnd")
        const tile = findItem(view, "controlCenterTile-dnd")
        const icon = findItem(tile, "controlCenterTileIcon")
        verify(tile !== null && tile.visible && tile.enabled)
        compare(dndIndicator, null)
        compare(icon.isMask, true)
        compare(icon.source, "notifications-symbolic")
        compare(tile.Accessible.checkable, true)
        compare(tile.Accessible.checked, false)

        // Clicking DND toggles directly while Control Centre stays open.
        mouseClick(tile)
        compare(notificationProvider.manualRequests, [true])
        compare(quickPopup.visible, true)
        compare(entryPopup.visible, false)
        compare(findItem(view, "panelIndicator-dnd"), null)
        compare(tile.visible, true)
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.Accessible.checked, true)

        mouseClick(tile)
        compare(notificationProvider.manualRequests, [true, false])
        compare(quickPopup.visible, true)
        compare(entryPopup.visible, false)
        compare(findItem(view, "panelIndicator-dnd"), null)
        compare(tile.visible, true)
        compare(icon.source, "notifications-symbolic")
        compare(tile.Accessible.checked, false)

        // Rejection keeps confirmed icon/checked state instead of faking local toggle state.
        notificationProvider.manualReturnValue = false
        mouseClick(tile)
        compare(notificationProvider.manualRequests, [true, false, true])
        compare(icon.source, "notifications-symbolic")
        compare(tile.Accessible.checked, false)

        // Read-only config disables direct toggling from the tile.
        notificationProvider.manualReturnValue = true
        notificationProvider.manualWritable = false
        compare(tile.enabled, false)
    }

    function test_dndTileSeparatesManualAndEffectiveStates(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const tile = findItem(view, "controlCenterTile-dnd")
        const icon = findItem(tile, "controlCenterTileIcon")
        const mark = findItem(tile, "controlCenterTileStatusMark")
        const tip = findItem(tile, "controlCenterTileTooltip")
        verify(tile !== null && icon !== null && mark !== null && tip !== null)

        // Manual off + effective off -> regular bell, normal palette, no mark.
        compare(icon.source, "notifications-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, false)
        compare(mark.visible, false)
        compare(tip.text, "Do Not Disturb is off.")
        compare(tile.Accessible.description, "Do Not Disturb is off.")

        // Manual on + effective on -> crossed bell, theme accent, no mark.
        notificationProvider.manualActive = true
        notificationProvider.inhibited = true
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.accentActive, true)
        compare(tile.Accessible.checked, true)
        compare(mark.visible, false)
        compare(tip.text, "Do Not Disturb is on.")
        compare(tile.Accessible.description, "Do Not Disturb is on.")

        // Manual off + effective on -> neutral crossed bell with info mark; checked stays false.
        notificationProvider.manualActive = false
        notificationProvider.inhibited = true
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, false)
        compare(mark.visible, true)
        compare(mark.source, "dialog-information-symbolic")
        compare(tile.Accessible.description, "Notifications are still muted.")
        compare(tip.text, "Notifications are still muted.")

        // Manual on + effective off -> neutral crossed bell, no mark; checked stays true.
        notificationProvider.manualActive = true
        notificationProvider.inhibited = false
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, true)
        compare(mark.visible, false)
        compare(tile.Accessible.description, "Preference saved. The server reports that Do Not Disturb is off.")
        compare(tip.text, "Preference saved. The server reports that Do Not Disturb is off.")

        // Pending read -> bell follows saved preference with static clock mark.
        notificationProvider.valid = false
        notificationProvider.reading = true
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, true)
        compare(mark.visible, true)
        compare(mark.source, "clock-symbolic")
        compare(tile.Accessible.description, "Checking Do Not Disturb status…")
        compare(tip.text, "Checking Do Not Disturb status…")

        // Owner present, effective unknown -> bell follows preference with question mark.
        notificationProvider.reading = false
        notificationProvider.lastError = "unknown-property"
        compare(icon.source, "notifications-disabled-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, true)
        compare(mark.visible, true)
        compare(mark.source, "help-contextual-symbolic")
        compare(tile.Accessible.description, "Preference saved. Check notification settings to verify Do Not Disturb.")
        compare(tip.text, "Preference saved. Check notification settings to verify Do Not Disturb.")

        notificationProvider.manualActive = false
        compare(icon.source, "notifications-symbolic")
        compare(tile.Accessible.checked, false)
        compare(tip.text, "This server cannot confirm Do Not Disturb. Check your notification settings.")

        // Transient un-settled absence omits the absence warning and shows unknown.
        notificationProvider.available = false
        notificationProvider.ownerState = "absent"
        notificationProvider.absenceSettled = false
        compare(icon.source, "notifications-symbolic")
        compare(tile.accentActive, false)
        compare(tile.Accessible.checked, false)
        compare(mark.visible, true)
        compare(mark.source, "help-contextual-symbolic")
        compare(tip.text, "Notification status is unknown. Check again later.")

        // Bus error also stays unknown without showing the absence warning.
        notificationProvider.ownerState = "bus-error"
        compare(mark.source, "help-contextual-symbolic")
        compare(tip.text, "Notification status is unknown. Check again later.")

        // Confirmed settled absence shows the warning mark and approved guidance.
        notificationProvider.ownerState = "absent"
        notificationProvider.absenceSettled = true
        compare(mark.visible, true)
        compare(mark.source, "dialog-warning-symbolic")
        compare(tip.text, "Notification service unavailable\nNo active server was detected. Check the Plasma Notifications widget or start your preferred notification service.")
        compare(tile.Accessible.description, tip.text)

        // Clicking when manual is off and provider keeps inhibition on sends one manual write.
        notificationProvider.available = true
        notificationProvider.ownerState = "present"
        notificationProvider.absenceSettled = false
        notificationProvider.valid = true
        notificationProvider.inhibited = true
        notificationProvider.manualActive = false
        notificationProvider.manualReturnValue = false
        mouseClick(tile)
        compare(notificationProvider.manualRequests, [true])
        compare(tile.Accessible.checked, false)
        compare(tile.accentActive, false)
        compare(mark.visible, true)
        compare(mark.source, "dialog-information-symbolic")
    }

    function test_automaticContextualControlsHaveOneVisibleLocation(): void {
        resetFakes()
        mediaProvider.players=[mediaPlayerA]
        notificationProvider.inhibited=true
        const view=createTemporaryObject(fixture,test,{reducedMotion:true,controlCenterLayout:"compact"})
        openControls(view)
        verify(!view.controlCenterSize.split)
        // Design A keeps automatic Media in Control centre (hidden from top bar).
        verify(!findItem(view,"panelIndicator-media").visible)
        verify(findItem(view,"topBarMediaSection").visible)
        verify(findItem(view,"panelIndicator-clipboard").visible)
        compare(findItem(view,"controlCenterTile-clipboard"), null)
        compare(findItem(view,"panelIndicator-dnd"), null)
        verify(findItem(view,"panelIndicator-storage").visible)
        verify(findItem(view,"controlCenterTile-dnd").visible)
        verify(findItem(view,"controlCenterTile-storage").visible)
        for(const id of ["topBarWifiSection","topBarBrightnessSection","topBarVolumeSection"])
            verify(findItem(view,id).visible)
        // Design B flips symmetry: automatic Media moves to the top bar,
        // Notifications stays in Control centre, and the bell hides.
        view.controlCenterLayout="split"
        verify(waitForRendering(view))
        verify(findItem(view,"panelIndicator-media").visible)
        verify(!findItem(view,"topBarMediaSection").visible)
        verify(findItem(view,"controlCenterNotificationsSection").visible)
        verify(!findItem(view,"topBarNotifications").visible)
        view.controlCenterLayout="compact"
        verify(waitForRendering(view))
        view.width=380
        verify(waitForRendering(view))
        compare(findItem(view,"topBarMediaSection").visible,!findItem(view,"panelIndicator-media").visible)
        const tilesStrip=findItem(view,"controlCenterTiles")
        for(const id of ["dnd","storage"])
            verify(tilesStrip.visibleIds.indexOf(id)>=0)
        view.width=1280
        view.panelItemModes={media:"shown",storage:"hidden",dnd:"shown",clipboard:"hidden"}
        verify(waitForRendering(view))
        verify(findItem(view,"panelIndicator-media").visible)
        for(const id of ["dnd","storage"])
            verify(findItem(view,"controlCenterTile-"+id).visible)
    }
    function test_dynamicPlacementPreservesVisibleFocus(): void {
        resetFakes()
        const view=createTemporaryObject(fixture,test,{reducedMotion:true})
        openControls(view)
        const slider=findItem(view,"topBarVolumeSlider")
        slider.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(slider,"activeFocus",true)
        mediaProvider.players=[mediaPlayerA]
        verify(waitForRendering(view))
        verify(slider.activeFocus,"A contextual change must not steal unaffected focus")
        const tile=findItem(view,"controlCenterTile-dnd")
        tile.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(tile,"activeFocus",true)
        notificationProvider.inhibited=true
        tryCompare(tile,"visible",true)
        verify(tile.activeFocus,"Toggling DND must keep the tile anchored and focused")
        view.controlCenterItemModes={dnd:"disabled"}
        tryCompare(tile,"visible",false)
        tryVerify(function(){const item=view.Window.window.activeFocusItem;return item && item.visible},2000)
    }
    function test_splitToCompactAutomaticPlacementPreservesFocus(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, controlCenterLayout: "split"
        })
        openControls(view)
        verify(view.controlCenterSize.split)
        const slider = findItem(view, "topBarVolumeSlider")
        slider.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(slider, "activeFocus", true)
        view.controlCenterLayout = "compact"
        tryCompare(view.controlCenterSize, "split", false)
        verify(waitForRendering(view))
        verify(slider.activeFocus, "Switching between Design B and A must not steal focus from a visible control")
        view.controlCenterLayout = "split"
        tryCompare(view.controlCenterSize, "split", true)
        verify(waitForRendering(view))
        verify(slider.activeFocus, "Switching between Design A and B must not steal focus from a visible control")
    }
    function test_controlCenterShownAndShowAllOverrideCentreOmissions(): void {
        resetFakes()
        mediaProvider.players = [mediaPlayerA]
        notificationProvider.inhibited = true
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, controlCenterLayout: "compact"
        })
        openControls(view)
        const mediaSection = findItem(view, "topBarMediaSection")
        const dndTile = findItem(view, "controlCenterTile-dnd")
        const storageTile = findItem(view, "controlCenterTile-storage")
        // Design A keeps automatic Media in Control centre by default.
        verify(mediaSection.visible)
        verify(dndTile.visible && storageTile.visible)
        view.controlCenterItemModes = {media: "shown", dnd: "shown"}
        tryCompare(mediaSection, "visible", true)
        tryCompare(dndTile, "visible", true)
        compare(storageTile.visible, true)
        view.controlCenterItemModes = ({})
        tryCompare(mediaSection, "visible", true)
        tryCompare(dndTile, "visible", true)
        compare(view.controlCenterSize.split, false)
        view.controlCenterShowAll = true
        tryCompare(mediaSection, "visible", true)
        tryCompare(dndTile, "visible", true)
        tryCompare(storageTile, "visible", true)
        compare(view.controlCenterSize.split, false)
        view.controlCenterItemModes = {media: "disabled", dnd: "disabled"}
        tryCompare(mediaSection, "visible", false)
        tryCompare(dndTile, "visible", false)
        compare(view.controlCenterSize.split, false)
        compare(storageTile.visible, true)
    }
    function test_panelOverflowKeepsClockAndTilesReachable(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true, width: 380,
            panelShowAll: true})
        verify(waitForRendering(view))
        let shown = 0
        for (const id of ["wifi", "bluetooth", "brightness", "volume", "media", "storage"])
            if (findItem(view, "panelIndicator-" + id).visible) shown++
        verify(shown <= view.indicatorCapacity)
        const clock = findItem(view, "topBarClock")
        const position = clock.mapToItem(view, 0, 0)
        verify(position.x >= 0 && position.x + clock.width <= view.width)
        openControls(view)
        const tile = findItem(view, "controlCenterTile-storage")
        verify(tile.visible && tile.width > 0)
        compare(findItem(view, "controlCenterOpenUtilities"), null)
    }

    function test_panelEntryWifiScanStopsAcrossPopupSwitches(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const wifi = findItem(view, "panelIndicator-wifi")
        view.openEntry("wifi", wifi)
        tryCompare(networkProvider, "scannerEnabled", true)
        view.openCalendar()
        tryCompare(networkProvider, "scannerEnabled", false)
        view.openEntry("wifi", wifi)
        tryCompare(networkProvider, "scannerEnabled", true)
        view.closePopups()
        tryCompare(networkProvider, "scannerEnabled", false)
    }

    function test_sectionModesAndShowAll(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        view.panelItemModes = {storage:"hidden",media:"hidden"}
        openControls(view)
        compare(findItem(view, "topBarMediaSection").visible, false)
        view.controlCenterItemModes = {media: "shown", wifi: "disabled"}
        tryCompare(findItem(view, "topBarMediaSection"), "visible", true)
        compare(findItem(view, "topBarMediaControl").visible, true)
        compare(findItem(view, "topBarMediaPlayPause").enabled, false)
        compare(findItem(view, "topBarWifiSection").visible, false)
        view.controlCenterShowAll = true
        verify(findItem(view, "controlCenterTile-storage").visible)
        compare(findItem(view, "topBarStorageControl"), null)
        compare(findItem(view, "topBarWifiSection").visible, false)
        view.controlCenterShowAll = false
        tryCompare(findItem(view, "topBarMediaSection"), "visible", true)
    }

    function test_hidingWifiDetailStopsScanningAndEmptyCentreKeepsAnExit(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const tile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(tile, "topBarControlTitle"))
        tryCompare(networkProvider, "scannerEnabled", true)
        view.controlCenterItemModes = {wifi: "disabled", bluetooth: "disabled",
            dnd: "disabled", brightness: "disabled", volume: "disabled",
            media: "disabled", storage: "disabled", clipboard: "disabled",
            energy: "disabled"}
        tryCompare(networkProvider, "scannerEnabled", false)
        const card = findItem(view, "topBarControlsCard")
        compare(card.detailOpen, false)
        compare(findItem(view, "topBarConnectivitySection").visible, false)
        const settings = findItem(view, "controlCenterPanelSettings")
        compare(settings.visible, true)
        tryCompare(settings, "activeFocus", true)
        view.controlCenterItemModes = ({})
        tryCompare(findItem(view, "topBarConnectivitySection"), "visible", true)
        keyClick(Qt.Key_Escape)
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "visible", false)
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
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        const connectedCard = findItem(view, "topBarWifiConnectedCard")
        verify(connectedCard !== null && connectedCard.visible)
        compare(findItem(connectedCard, "topBarNetworkName").text, "Home")
        compare(String(findItem(connectedCard, "topBarNetworkSignal").source), "network-wireless-60")
        compare(findItem(connectedCard, "topBarNetworkSecurity").visible, true)

        const list = findItem(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 2)
        compare(list.model[0].name, "Strong")
        compare(list.model[1].name, "Weak")
        compare(findItem(view, "topBarWifiAvailableCount").text, "2")
        compare(networkProvider.scannerEnabled, true)
        tryVerify(() => list.itemAtIndex(0) !== null && list.itemAtIndex(1) !== null)
        const strongRow = list.itemAtIndex(0)
        const weakRow = list.itemAtIndex(1)
        verify(strongRow !== null && weakRow !== null)
        compare(findItem(strongRow, "topBarNetworkSecurity").visible, false)
        compare(findItem(weakRow, "topBarNetworkSecurity").visible, true)
        keyClick(Qt.Key_Escape)
        tryCompare(networkProvider, "scannerEnabled", false)
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        tryCompare(networkProvider, "scannerEnabled", true)
        const scanButton = findItem(view, "topBarWifiScanButton")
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
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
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
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        mouseClick(findItem(view, "topBarWifiScanButton"))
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
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        const empty = findItem(view, "topBarConnectivityEmpty")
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
        const wifiTile = findItem(view, "topBarWifiSection")
        const details = findItem(wifiTile, "topBarControlDetails")
        const sectionHighlight = findItem(wifiTile, "topBarSectionHighlight")
        const headerHighlight = findItem(wifiTile, "topBarControlDetailsHighlight")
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
        const list = findItem(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 1)
        tryVerify(() => list.itemAtIndex(0) !== null)
        const row = list.itemAtIndex(0)
        verify(row !== null)
        const rowHighlight = findItem(row, "topBarNetworkRowHighlight")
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
        const card = findItem(view, "topBarControlsCard")
        const tile = findItem(view, data.tileName)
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
        const card = findItem(view, "topBarControlsCard")
        const wifiTile = findItem(view, "topBarWifiSection")
        if (data.padding) mouseClick(wifiTile, 2, 2)
        else mouseClick(findItem(wifiTile, "topBarControlTitle"))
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
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        const connectedCard = findItem(view, "topBarWifiConnectedCard")
        verify(connectedCard !== null && connectedCard.visible)
        compare(findItem(connectedCard, "topBarNetworkName").text, "Saved")
        const list = findItem(view, "topBarConnectivityEntries")
        compare(list.count, 0)
        compare(findItem(view, "topBarWifiScanButton").visible, false)
        compare(networkProvider.scannerEnabled, false)
    }

    function test_earlyEscapeReturnsToTheSummary(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const card = findItem(view, "topBarControlsCard")
        const tile = findItem(view, "topBarWifiSection")
        const detailsButton = findItem(tile, "topBarControlDetails")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
        verify(popup !== null)
        let peakProgress = 0
        popup.revealProgressChanged.connect(function() {
            peakProgress = Math.max(peakProgress, popup.revealProgress)
        })
        view.openQuickControls()
        const trigger = findItem(view, "topBarQuickControls")
        const content = findItem(popup, "topBarPopupContentItem")
        verify(trigger !== null && content !== null)
        verify(popup.visible, "the card must appear before its reveal finishes")
        verify(content.transform[0].yScale < content.transform[0].xScale)
        verify(content.opacity < 1.0, "the card must start transparent")
        verify(content.transform[1].y < 0, "the card must start lifted out of the bar")
        const pivot = content.mapToItem(view, content.transform[0].origin.x, 0)
        const gearCentre = trigger.mapToItem(view, trigger.width / 2, 0)
        fuzzyCompare(pivot.x, gearCentre.x, 1)
        const wifiSwitch = findItem(findItem(view, "topBarWifiSection"), "topBarWifiSwitch")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
        const gear = findItem(view, "topBarQuickControls")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
        const menu = findItem(view, "topBarMenuPopup")
        const menuButton = findItem(view, "punchiMenuButton")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
        const content = findItem(popup, "topBarPopupContentItem")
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
        const popup = findItem(view, "topBarQuickControlsPopup")
        view.openQuickControls()
        // The final transform is already in place: no enter transition ran.
        compare(popup.revealProgress, 1)
        compare(findItem(popup, "topBarPopupContentItem").opacity, 1.0)
        tryCompare(popup, "opened", true)
        view.closePopups()
        tryCompare(popup, "visible", false)
    }

    function test_menuPopupKeepsItsInstantPresentation(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        const menu = findItem(view, "topBarMenuPopup")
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
        view.panelItemModes = {storage:"hidden",media:"hidden"}
        openControls(view)
        wait(0)
        const mediaSection = findItem(view, "topBarMediaSection")
        const storageSection = findItem(view, "controlCenterTile-storage")
        verify(mediaSection !== null && storageSection !== null)
        compare(mediaSection.visible, false)
        compare(storageSection.visible, true)
        mediaProvider.players = [mediaPlayerA]
        tryCompare(mediaSection, "visible", true)
        storageFake.devices = []
        compare(storageSection.visible, true, "An empty drive list must not remove the storage entry")
    }
    function test_compactCardFitsANarrowWindow(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        view.width = 760
        view.height = 640
        openControls(view)
        wait(0)
        const popup = findItem(view, "topBarQuickControlsPopup")
        const card = findItem(view, "topBarControlsCard")
        verify(popup !== null && card !== null)
        verify(popup.width <= view.width - popup.screenMargin * 2)
        verify(popup.x >= popup.screenMargin)
        verify(popup.x + popup.width <= view.width - popup.screenMargin + 1)
        verify(card.width <= popup.width)
        verify(findItem(view, "topBarConnectivitySection").width <= card.width)
    }
    function test_controlCenterSizeModesChangeColumnsAndFill(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        wait(0)
        const card = findItem(view, "topBarControlsCard")
        const wifi = findItem(view, "topBarWifiSection")
        const bluetooth = findItem(view, "topBarBluetoothSection")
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
        view.panelItemModes = {storage:"hidden"}
        openControls(view)
        wait(0)
        const connectivity = findItem(view, "topBarConnectivitySection")
        const dnd = findItem(view, "controlCenterTiles")
        const brightness = findItem(view, "topBarBrightnessSection")
        const volume = findItem(view, "topBarVolumeSection")
        const body = findItem(view, "topBarControlsBody")
        verify(connectivity !== null && dnd !== null && brightness !== null && volume !== null && body !== null)
        verify(connectivity.mapToItem(body, 0, 0).y < dnd.mapToItem(body, 0, 0).y)
        verify(dnd.mapToItem(body, 0, 0).y < brightness.mapToItem(body, 0, 0).y)
        verify(brightness.mapToItem(body, 0, 0).y < volume.mapToItem(body, 0, 0).y)
        verify(findItem(view, "topBarSettingsLinks") === null,
            "settings links must live beside their control, not in a footer")
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        findItem(view, "topBarWifiSettings").clicked()
        findItem(view, "topBarVolumeSettings").clicked()
        openEntry(view, "storage")
        findItem(view, "topBarStorageSettings").clicked()
        compare(spy.count, 3)
        compare(spy.signalArguments[0][0], "network")
        compare(spy.signalArguments[1][0], "audio")
        compare(spy.signalArguments[2][0], "storage")
    }
    function test_doNotDisturbShowsTheEffectiveStateAndDelegatesSettings(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openEntry(view, "dnd")
        const control = fakeControls.dnd
        const row = findItem(view, "topBarDoNotDisturbControl")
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
        findItem(view, "topBarDoNotDisturbSettings").clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "notifications")
        notificationProvider.available = false
        compare(control.statusText, "Unavailable")
        compare(control.active, false)

        // Manual DND switch writes through provider, preserves external inhibitors, and disables when immutable.
        notificationProvider.available = true
        notificationProvider.valid = true
        openEntry(view, "dnd")
        const dndSwitch = findItem(view, "topBarDoNotDisturbSwitch")
        verify(dndSwitch !== null && dndSwitch.visible && dndSwitch.enabled)
        compare(dndSwitch.checked, false)
        mouseClick(dndSwitch)
        compare(notificationProvider.manualRequests, [true])
        compare(dndSwitch.checked, true)
        compare(control.active, true)
        mouseClick(dndSwitch)
        compare(notificationProvider.manualRequests, [true, false])
        compare(dndSwitch.checked, false)
        compare(control.active, false)

        // Rejection keeps switch bound to confirmed manualActive rather than local toggle state.
        notificationProvider.manualReturnValue = false
        mouseClick(dndSwitch)
        compare(notificationProvider.manualRequests, [true, false, true])
        compare(dndSwitch.checked, false)
        notificationProvider.manualReturnValue = true

        // External inhibition shows status On while keeping manual switch independent.
        notificationProvider.inhibited = true
        compare(control.active, true)
        compare(control.statusText, "On")
        compare(dndSwitch.checked, false)

        // Immutable plasmanotifyrc disables the switch while keeping Settings accessible.
        notificationProvider.manualWritable = false
        compare(dndSwitch.enabled, false)
        verify(findItem(view, "topBarDoNotDisturbSettings").enabled)
    }
    function test_mediaShowsTheSelectedPlayerAndItsAnnouncedActions(): void {
        resetFakes()
        mediaProvider.players = [mediaPlayerA, mediaPlayerB]
        const view = createTemporaryObject(fixture, test)
        view.panelItemModes = {media:"hidden"}
        openControls(view)
        const control = fakeControls.media
        const media = findItem(view, "topBarMediaControl")
        verify(media !== null)
        compare(media.visible, true)
        compare(control.title, "Track A")
        compare(control.artist, "Artist A")
        const previous = findItem(view, "topBarMediaPrevious")
        const playPause = findItem(view, "topBarMediaPlayPause")
        const next = findItem(view, "topBarMediaNext")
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
        notificationProvider.ownerState = "present"
        notificationProvider.absenceSettled = false
        notificationProvider.lastError = ""
        notificationProvider.inhibited = false
        notificationProvider.manualActive = false
        notificationProvider.manualWritable = true
        notificationProvider.manualRequests = []
        notificationProvider.manualReturnValue = true
        mediaProvider.players = []
        compare(control.available, false)
        compare(media.visible, false)
    }
    function test_brightnessReflectsTheDisplayAndWritesThroughTheProvider(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.brightness
        const slider = findItem(view, "topBarBrightnessSlider")
        const value = findItem(view, "topBarBrightnessValue")
        const osdEye = findItem(view, "topBarBrightnessOsd")
        verify(slider !== null && value !== null && osdEye !== null)
        compare(control.hasControl, true)
        const osdSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "osdVisibleRequested" }', test)
        osdSpy.target = control
        compare(control.osdVisible, true)
        osdEye.clicked()
        compare(osdSpy.count, 1)
        compare(osdSpy.signalArguments[0][0], false)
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
        const slider = findItem(view, "topBarVolumeSlider")
        const value = findItem(view, "topBarVolumeValue")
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
        const mute = findItem(view, "topBarMute")
        mute.clicked()
        compare(audioProvider.lastMuted, true)
        compare(audioProvider.volume, 0.72)
        // Top-panel Volume button supports middle-click mute toggle.
        const volumeIndicator = findItem(view, "topBarIndicator-volume")
        if (volumeIndicator) {
            audioProvider.muted = true
            volumeIndicator.middleClicked()
            compare(audioProvider.lastMuted, false)
        }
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
        compare(findItem(view, "topBarWifiSwitch").checked, true)
        compare(findItem(view, "topBarBluetoothSwitch").checked, true)
    }
    function test_wifiSwitchShowsOnlyTheConfirmedState(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openControls(view)
        const control = fakeControls.network
        const toggle = findItem(view, "topBarWifiSwitch")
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
        const toggle = findItem(view, "topBarWifiSwitch")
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
        const toggle = findItem(view, "topBarBluetoothSwitch")
        verify(toggle !== null)
        compare(control.adapterCount, 2)
        compare(control.statusText, "Off")
        const pair = findItem(view, "topBarBluetoothPair")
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
        openEntry(view, "storage")
        const card = findItem(view, "topBarStorageControl")
        verify(card !== null)
        compare(card.devices.length, 1)
        wait(10)
        compare(card.outcomeText, "")
        const remove = findItem(card, "topBarStorageRemove")
        const openBtn = findItem(card, "topBarStorageOpen")
        const unmount = findItem(card, "topBarStorageUnmount")
        verify(remove !== null && openBtn !== null && unmount !== null)
        compare(remove.enabled, true)
        compare(openBtn.visible, true)
        compare(unmount.visible, true)
        remove.clicked()
        compare(storageFake.calls[0], "remove:/org/freedesktop/UDisks2/drives/Test")
        compare(findItem(view, "topBarStorageOutcome").text, "Safe to remove")
        openBtn.clicked()
        compare(storageFake.calls[1], "open:/org/freedesktop/UDisks2/block_devices/sdb1")
        // Mounted volume offers Open + Unmount; unmounted volume offers Mount and open + Mount.
        unmount.clicked()
        compare(storageFake.calls[2], "unmount:/org/freedesktop/UDisks2/block_devices/sdb1")
        compare(findItem(view, "topBarStorageOutcome").text, "Unmounted")
        let mountOpenBtn = null
        let mountBtn = null
        const volumes = []
        function collectVolumes(item) {
            if (!item) return
            if (item.objectName === "topBarStorageVolume") volumes.push(item)
            const kids = item.children || []
            for (let i = 0; i < kids.length; ++i) collectVolumes(kids[i])
        }
        collectVolumes(card)
        compare(volumes.length, 2)
        mountOpenBtn = findItem(volumes[1], "topBarStorageMountAndOpen")
        mountBtn = findItem(volumes[1], "topBarStorageMount")
        verify(mountOpenBtn !== null && mountOpenBtn.visible)
        verify(mountBtn !== null && mountBtn.visible)
        mountOpenBtn.clicked()
        compare(storageFake.calls[3], "mount-open:/org/freedesktop/UDisks2/block_devices/sdb2")
        compare(findItem(view, "topBarStorageOutcome").text, "Mounted")
        mountBtn.clicked()
        compare(storageFake.calls[4], "mount:/org/freedesktop/UDisks2/block_devices/sdb2")
        compare(findItem(view, "topBarStorageOutcome").text, "Mounted")

        const storageBtn = findItem(view, "panelIndicator-storage")
        verify(storageBtn !== null && storageBtn.toolTipText.indexOf("Test stick") >= 0)
    }
    function test_storageDisconnectedSurvivesLastDeviceAndClearsOnReopen(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openEntry(view, "storage")
        const card = findItem(view, "topBarStorageControl")
        storageFake.devices = []
        storageFake.lastOperation = "remove"
        storageFake.lastTarget = "/org/freedesktop/UDisks2/drives/Test"
        storageFake.lastSuccess = false
        storageFake.lastError = "disconnected"
        wait(0)
        compare(card.visible, true)
        compare(findItem(view, "topBarStorageOutcome").text, "Disconnected")
        // Reopening the popup clears the stale result and hides the section.
        view.closePopups()
        view.openQuickControls()
        wait(0)
        compare(storageFake.lastOperation, "")
        tryVerify(function() { return findItem(view, "topBarStorageControl") === null })
        verify(findItem(view, "controlCenterTile-storage").visible)
    }
    function test_connectivityUsesOneColumnWhenNarrow(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        view.width = 300
        openControls(view)
        wait(0)
        const card = findItem(view, "topBarControlsCard")
        const wifi = findItem(view, "topBarWifiSection")
        const bluetooth = findItem(view, "topBarBluetoothSection")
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
        openEntry(view, "storage")
        const card = findItem(view, "topBarStorageControl")
        const remove = findItem(card, "topBarStorageRemove")
        verify(remove !== null)
        compare(remove.enabled, false)
        // The visible volume is unmounted, so it offers Mount / Mount and open instead of Unmount.
        const unmount = findItem(card, "topBarStorageUnmount")
        const mountAndOpen = findItem(card, "topBarStorageMountAndOpen")
        verify(unmount !== null && mountAndOpen !== null)
        compare(unmount.visible, false)
        compare(mountAndOpen.visible, true)
    }
    function test_storageTileOpensInlineElasticDrawerDisplacingLowerControlsAndReservingScroll(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            controlCenterShowAll: true
        })
        openControls(view)
        const flick = findItem(view, "topBarControlsFlickable")
        const lower = findItem(view, "controlCenterLowerControls")
        const storageTile = findItem(view, "controlCenterTile-storage")
        const brightnessSection = findItem(view, "topBarBrightnessSection")
        const volumeSection = findItem(view, "topBarVolumeSection")
        verify(flick !== null && lower !== null && storageTile !== null)
        verify(lower.visible && lower.enabled)
        verify(brightnessSection.visible && volumeSection.visible)
        const closedFlickHeight = flick.height

        // Clicking Storage opens the inline drawer without growing Control Centre.
        mouseClick(storageTile)
        const drawer = findItem(view, "topBarStorageDrawer")
        const drawerFlick = findItem(view, "topBarStorageDrawerFlickable")
        const drawerScroll = findItem(view, "topBarStorageDrawerScrollBar")
        const drawerContent = findItem(view, "topBarStorageDrawerContent")
        verify(drawer !== null && drawerFlick !== null && drawerScroll !== null && drawerContent !== null)
        tryCompare(drawer, "visible", true)
        tryVerify(function() { return drawer.height >= Kirigami.Units.gridUnit * 8 })
        compare(flick.height, closedFlickHeight)
        compare(findItem(view, "topBarQuickControlsPopup").visible, true)
        compare(findItem(view, "topBarEntryPopup").visible, false)
        compare(lower.visible, false)
        compare(lower.enabled, false)

        // Mounted volume shows real capacity fill.
        const fill = findItem(drawerContent, "topBarStorageCapacityFill")
        verify(fill !== null && fill.visible && fill.width > 0)

        // With many drives, the drawer reserves vertical scrollbar clearance so buttons never collide.
        const many = []
        for (let i = 0; i < 6; ++i) {
            many.push({
                id: "/org/freedesktop/UDisks2/drives/Usb" + i,
                name: "USB Drive " + i,
                volumes: [{
                    path: "/org/freedesktop/UDisks2/block_devices/sdz" + i,
                    label: "VOL_" + i,
                    fsType: "exfat",
                    mounted: i % 2 === 0,
                    size: 64000000000,
                    bytesTotal: 64000000000,
                    bytesAvailable: i % 2 === 0 ? 32000000000 : -1
                }],
                mountedCount: i % 2 === 0 ? 1 : 0,
                protectedMounted: false,
                canRemove: true,
                ejectable: true
            })
        }
        storageFake.devices = many
        tryCompare(storageTile, "deviceCount", 6)
        tryCompare(drawerScroll, "needed", true)
        verify(drawerScroll.clearance > 0)
        verify(drawerContent.width <= drawerFlick.width - drawerScroll.clearance + 0.5)

        // Escape closes the drawer, restores lower controls, and returns focus to the Storage tile.
        keyClick(Qt.Key_Escape)
        tryCompare(lower, "visible", true)
        compare(lower.enabled, true)
        compare(flick.height, closedFlickHeight)
        tryCompare(storageTile, "activeFocus", true)
    }
    function test_storageHotplugAutoOpensTopBarBalloonOnlyWhenIdleOnPrimaryBar(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        verify(waitForRendering(view))
        const entryPopup = findItem(view, "topBarEntryPopup")
        const indicator = findItem(view, "panelIndicator-storage")
        verify(indicator !== null && indicator.visible)

        // When idle on the primary bar, hotplugging a drive opens the top-bar Storage balloon.
        storageFake.driveConnected("/org/freedesktop/UDisks2/drives/NewUsb", "Work USB")
        tryCompare(entryPopup, "opened", true)
        compare(view.entryId, "storage")
        compare(entryPopup.anchorItem, indicator)

        // While another popup (e.g. Control Centre) is already open, hotplug stays non-intrusive.
        view.closePopups()
        tryCompare(entryPopup, "visible", false)
        openControls(view)
        storageFake.driveConnected("/org/freedesktop/UDisks2/drives/AnotherUsb", "Other USB")
        wait(20)
        compare(findItem(view, "topBarQuickControlsPopup").openRequested, true)
        compare(entryPopup.openRequested, false)

        // Secondary bars and hidden panel mode do not auto-open on hotplug.
        view.closePopups()
        view.primaryBar = false
        storageFake.driveConnected("/org/freedesktop/UDisks2/drives/ThirdUsb", "Third USB")
        wait(20)
        compare(entryPopup.openRequested, false)

        view.primaryBar = true
        view.panelItemModes = {storage: "hidden"}
        storageFake.driveConnected("/org/freedesktop/UDisks2/drives/FourthUsb", "Fourth USB")
        wait(20)
        compare(entryPopup.openRequested, false)
    }
    function test_storageBusyResultKeepsTheDeviceAndNamesTheFailure(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        openEntry(view, "storage")
        const card = findItem(view, "topBarStorageControl")
        verify(card !== null)
        storageFake.lastOperation = "remove"
        storageFake.lastTarget = "/org/freedesktop/UDisks2/drives/Test"
        storageFake.lastSuccess = false
        storageFake.lastError = "busy"
        compare(findItem(view, "topBarStorageOutcome").text, "Busy")
        storageFake.pending = true
        compare(findItem(card, "topBarStorageRemove").enabled, false)
        compare(findItem(card, "topBarStorageUnmount").enabled, false)
        // The device stays listed for a later attempt.
        compare(findItem(card, "topBarStorageDevice") !== null, true)
    }
    function test_storageMoreActionsDrawerAndEntryViewportBounds(): void {
        resetFakes()
        const many = []
        for (let i = 0; i < 9; ++i) {
            many.push({
                path: "/org/freedesktop/UDisks2/block_devices/sda" + (i + 2),
                deviceNode: "/dev/sda" + (i + 2),
                label: "Vol_" + i,
                fsType: "ext4",
                mounted: false,
                size: 26843545600,
                bytesTotal: 26843545600,
                bytesAvailable: -1
            })
        }
        storageFake.devices = [{
            id: "/org/freedesktop/UDisks2/drives/Usb",
            name: "Hitachi USB",
            volumes: many,
            mountedCount: 0,
            protectedMounted: false,
            canRemove: true,
            ejectable: false
        }]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openEntry(view, "storage")

        const entryContent = findItem(view, "topBarEntryContent")
        const entryScroll = findItem(view, "topBarEntryScrollBar")
        const card = findItem(view, "topBarStorageControl")
        verify(entryContent !== null && entryScroll !== null && card !== null)
        // Standalone Storage popup caps height around 20 gridUnits and scrolls via PunchiVerticalScrollBar.
        tryCompare(entryScroll, "needed", true)
        verify(entryContent.height <= Kirigami.Units.gridUnit * 20 + 1)
        verify(card.width <= entryContent.width - entryScroll.clearance + 0.5)

        // Unmounted volumes hide the empty capacity rail and expose the "..." More actions toggle.
        const volumes = []
        function collectVolumes(item) {
            if (!item) return
            if (item.objectName === "topBarStorageVolume") volumes.push(item)
            const kids = item.children || []
            for (let i = 0; i < kids.length; ++i) collectVolumes(kids[i])
        }
        collectVolumes(card)
        compare(volumes.length, 9)
        const rail = findItem(volumes[0], "topBarStorageCapacityRail")
        verify(rail !== null && !rail.visible)

        const moreBtn = findItem(volumes[0], "topBarStorageMoreActions")
        const drawer = findItem(volumes[0], "topBarStorageActionsDrawer")
        verify(moreBtn !== null && drawer !== null && !drawer.visible)
        moreBtn.clicked()
        verify(drawer.visible)

        const checkBtn = findItem(drawer, "topBarStorageCheckErrors")
        const partBtn = findItem(drawer, "topBarStorageAction-open_in_partitionmanager:open")
        verify(checkBtn !== null && checkBtn.visible)
        verify(partBtn !== null && partBtn.visible)
        checkBtn.clicked()
        compare(storageFake.calls[0], "check:/org/freedesktop/UDisks2/block_devices/sda2")
        compare(findItem(view, "topBarStorageOutcome").text, "No errors found")
        partBtn.clicked()
        compare(storageFake.calls[1], "action:/org/freedesktop/UDisks2/block_devices/sda2:open_in_partitionmanager:open")
    }
    function test_storageDrawerReversesElasticMotionAndRespectsReducedMotion(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: false,
            controlCenterShowAll: true
        })
        openControls(view)
        const card = findItem(view, "topBarControlsCard")
        const tile = findItem(view, "controlCenterTile-storage")
        const slot = findItem(view, "controlCenterStorageDrawerSlot")
        verify(card !== null && tile !== null && slot !== null)

        mouseClick(tile)
        tryVerify(() => card.storageDrawerOpen && card.storageDrawerProgress > 0.05)
        // Reversing mid-flight settles cleanly at 0 with non-negative height.
        mouseClick(tile)
        compare(card.storageDrawerOpen, false)
        tryCompare(card, "storageDrawerProgress", 0)
        verify(slot.height >= 0)

        view.reducedMotion = true
        mouseClick(tile)
        compare(card.storageDrawerProgress, 1)
    }
    function test_wifiDetailSearchFiltersAvailableAndKeepsConnectedCardAndRestoresFocus(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Corp Office 5G"
        networkProvider.networks = [
            {name: "Corp Office 5G", connected: true, known: true, signalStrength: 0.85, secure: true},
            {name: "Studio Guest", connected: false, known: true, signalStrength: 0.7, secure: true},
            {name: "CoffeeHouse", connected: false, known: false, signalStrength: 0.4, secure: false}
        ]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        openControls(view)
        const wifiTile = findItem(view, "topBarWifiSection")
        mouseClick(findItem(wifiTile, "topBarControlTitle"))
        const list = findItem(view, "topBarConnectivityEntries")
        tryCompare(list, "count", 2)

        const searchBtn = findItem(view, "topBarWifiSearchButton")
        const connectedCard = findItem(view, "topBarWifiConnectedCard")
        verify(searchBtn !== null && searchBtn.visible && searchBtn.enabled)
        mouseClick(searchBtn)
        const searchField = findItem(view, "topBarWifiSearchField")
        tryCompare(searchField, "visible", true)
        tryCompare(searchField, "activeFocus", true)

        searchField.text = "stud"
        tryCompare(list, "count", 1)
        compare(list.model[0].name, "Studio Guest")
        compare(findItem(view, "topBarWifiAvailableCount").text, "1")
        verify(connectedCard.visible)
        compare(findItem(connectedCard, "topBarNetworkName").text, "Corp Office 5G")

        searchField.text = "nonexistent"
        tryCompare(list, "count", 0)
        verify(connectedCard.visible)
        const empty = findItem(view, "topBarConnectivityEmpty")
        verify(empty.visible)
        compare(empty.text, "No networks match \"nonexistent\"")

        keyClick(Qt.Key_Escape)
        tryCompare(searchField, "visible", false)
        compare(searchField.text, "")
        tryCompare(searchBtn, "activeFocus", true)
        tryCompare(list, "count", 2)
        compare(findItem(view, "topBarControlsCard").detailOpen, true)

        keyClick(Qt.Key_Escape)
        compare(findItem(view, "topBarControlsCard").detailOpen, false)
    }
    function test_wifiDetailRadioSwitchAndUnavailableStates(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.networks = [
            {name: "Cafe", connected: false, known: false, signalStrength: 0.6, secure: true}
        ]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true, panelShowAll: true})
        verify(waitForRendering(view))
        mouseClick(findItem(view, "panelIndicator-wifi"))
        tryCompare(findItem(view, "topBarEntryPopup"), "opened", true)
        const viewport = findItem(view, "topBarEntryContent")
        tryVerify(() => viewport !== null && viewport.loadedControl !== null)
        verify(waitForRendering(view))
        const detail = viewport.loadedControl
        verify(detail !== null)
        const toggle = findItem(detail, "topBarConnectivityWifiSwitch")
        verify(toggle !== null && toggle.checked && toggle.enabled)

        // Click requests off, stays pending until confirmed, then reflects confirmed state.
        mouseClick(toggle)
        compare(networkProvider.lastRequest, false)
        compare(fakeControls.network.pending, true)
        networkProvider.wirelessEnabled = false
        networkProvider.changed()
        tryCompare(fakeControls.network, "pending", false)
        tryCompare(toggle, "checked", false)
        const empty = findItem(detail, "topBarConnectivityEmpty")
        verify(empty.visible)
        compare(empty.text, "Turn on Wi-Fi to view available networks")
        compare(findItem(detail, "topBarWifiSearchButton").enabled, false)

        networkProvider.devicePresent = false
        tryCompare(empty, "text", "No Wi-Fi adapter available")
        networkProvider.wirelessHardwareEnabled = false
        tryCompare(empty, "text", "Wi-Fi is disabled by hardware switch")
    }
    function test_wifiDetailNarrowLongNameElidesAndBluetoothRemainsIntact(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "VeryLongCorporateWirelessNetworkIdentifierForElisionCheck"
        networkProvider.networks = [
            {name: networkProvider.connectionName, connected: true, known: true, signalStrength: 0.75, secure: true},
            {name: "AnotherExcessivelyLongNetworkIdentifierForNarrowPopup", connected: false, known: true, signalStrength: 0.5, secure: true}
        ]
        const view = createTemporaryObject(fixture, test, {reducedMotion: true, panelShowAll: true})
        verify(waitForRendering(view))
        mouseClick(findItem(view, "panelIndicator-wifi"))
        tryCompare(findItem(view, "topBarEntryPopup"), "opened", true)
        const viewport = findItem(view, "topBarEntryContent")
        tryVerify(() => viewport !== null && viewport.loadedControl !== null)
        const detail = viewport.loadedControl
        verify(waitForRendering(view))
        verify(detail.width <= viewport.width + 1)
        const card = findItem(detail, "topBarWifiConnectedCard")
        verify(card !== null && card.width <= detail.width + 1)
        verify(findItem(card, "topBarNetworkName").truncated)

        // Verify Bluetooth keeps its controls separate in the shared detail host.
        bluetoothProvider.powered = true
        bluetoothProvider.devices = [{name: "Headphones", address: "AA:BB:CC:DD:EE:FF", connected: true, paired: true}]
        const btView = createTemporaryObject(fixture, test, {reducedMotion: true, panelShowAll: true})
        verify(waitForRendering(btView))
        mouseClick(findItem(btView, "panelIndicator-bluetooth"))
        tryCompare(findItem(btView, "topBarEntryPopup"), "opened", true)
        const btViewport = findItem(btView, "topBarEntryContent")
        tryVerify(() => btViewport !== null && btViewport.loadedControl !== null)
        const btDetail = btViewport.loadedControl
        compare(findItem(btDetail, "topBarWifiSearchButton").visible, true)
        compare(findItem(btDetail, "topBarBluetoothRadioRow").visible, true)
        compare(findItem(btDetail, "topBarWifiRadioRow").visible, false)
        compare(findItem(btDetail, "topBarWifiConnectedCard").visible, false)
        compare(findItem(btDetail, "topBarConnectivityEntries").count, 1)
    }
    function test_savedWifiClickAndKeyboardSwitchAfterReadback(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const home = makeWifiNetwork(view, {name: "Home", connected: true, known: true, signalStrength: 0.8, secure: true})
        const office = makeWifiNetwork(view, {name: "Office", connected: false, known: true, signalStrength: 0.7, secure: true})
        const openGuest = makeWifiNetwork(view, {name: "Guest", connected: false, known: false, signalStrength: 0.6, secure: true})
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        networkProvider.networks = [home, office, openGuest]
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))
        const list = findItem(detail, "topBarConnectivityEntries")
        tryCompare(list, "count", 2)
        tryVerify(() => list.itemAtIndex(0) !== null && list.itemAtIndex(1) !== null)
        verify(waitForRendering(view))

        // Clicking an unsaved protected network does not request a direct switch.
        const guestRow = list.itemAtIndex(1)
        mouseClick(guestRow)
        compare(networkProvider.connectRequests.length, 0)

        // Clicking saved Office requests switch once and suppresses duplicate clicks while pending.
        const officeRow = list.itemAtIndex(0)
        verify(officeRow.canSwitch)
        mouseClick(officeRow)
        compare(networkProvider.connectRequests.length, 1)
        verify(networkProvider.connectRequests[0] === office)
        verify(fakeControls.network.connectPending)
        verify(findItem(officeRow, "topBarNetworkBusy").visible)
        compare(findItem(officeRow, "topBarNetworkState").text, "Connecting")
        // Connected card must stay on Home until provider confirms Office.
        compare(findItem(findItem(detail, "topBarWifiConnectedCard"), "topBarNetworkName").text, "Home")
        mouseClick(officeRow)
        compare(networkProvider.connectRequests.length, 1)

        // Confirm readback from provider moves Connected card to Office and clears pending.
        home.connected = false
        office.connected = true
        networkProvider.connectionName = "Office"
        networkProvider.networks = [home, office, openGuest]
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        tryCompare(findItem(findItem(detail, "topBarWifiConnectedCard"), "topBarNetworkName"), "text", "Office")

        // Keyboard Space on the now-available Home row also initiates a switch.
        tryCompare(list, "count", 2)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(waitForRendering(view))
        const homeRow = list.itemAtIndex(0)
        homeRow.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        compare(networkProvider.connectRequests.length, 2)
        verify(networkProvider.connectRequests[1] === home)
        home.connected = true
        office.connected = false
        networkProvider.connectionName = "Home"
        networkProvider.networks = [home, office, openGuest]
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        networkProvider.networks = []
    }
    function test_savedWifiSwitchHandlesRejectionTimeoutDisappearanceAndFallback(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const home = makeWifiNetwork(view, {name: "Home", connected: true, known: true, signalStrength: 0.8, secure: true})
        const office = makeWifiNetwork(view, {name: "Office", connected: false, known: true, signalStrength: 0.7, secure: true})
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        networkProvider.networks = [home, office]
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))
        const list = findItem(detail, "topBarConnectivityEntries")
        tryCompare(list, "count", 1)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(waitForRendering(view))

        // 1. Rejection ends pending, preserves Home, shows feedback + settings recovery.
        mouseClick(list.itemAtIndex(0))
        verify(fakeControls.network.connectPending)
        office.failureCode = "auth"
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        compare(findItem(detail, "topBarWifiConnectFeedback").visible, true)
        compare(findItem(detail, "topBarWifiConnectFeedbackText").text, "Authentication required for Office")
        compare(findItem(findItem(detail, "topBarWifiConnectedCard"), "topBarNetworkName").text, "Home")
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        mouseClick(findItem(detail, "topBarWifiFeedbackSettings"))
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "network")

        // Re-open controls detail to verify timeout and target disappearance.
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        tryCompare(detail, "enabled", true)
        tryCompare(list, "count", 1)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(waitForRendering(view))

        // 2. Timeout ends pending cleanly.
        office.failureCode = ""
        fakeControls.network.connectTimer.interval = 60
        mouseClick(list.itemAtIndex(0))
        verify(fakeControls.network.connectPending)
        tryCompare(fakeControls.network, "connectPending", false, 3000)
        compare(findItem(detail, "topBarWifiConnectFeedbackText").text, "Connection timed out for Office")

        // 3. Target disappearing mid-switch ends pending and triggers scan refresh.
        fakeControls.network.connectTimer.interval = 25000
        mouseClick(list.itemAtIndex(0))
        verify(fakeControls.network.connectPending)
        const scansBefore = networkProvider.scannerCalls
        networkProvider.networks = [home]
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        compare(findItem(detail, "topBarWifiConnectFeedbackText").text, "Office is no longer available")
        tryVerify(() => networkProvider.scannerCalls > scansBefore)

        // 4. Unsupported switch provider routes saved-row click to KDE Network Settings.
        networkProvider.networks = [home, office]
        networkProvider.networkConnectSupported = false
        tryCompare(list, "count", 1)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(waitForRendering(view))
        mouseClick(list.itemAtIndex(0))
        compare(spy.count, 2)
        compare(spy.signalArguments[1][0], "network")
        networkProvider.networks = []
    }
    function test_panelTooltipsUseDelayAndSuppressWhilePopupsOpen(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {panelShowAll: true})
        verify(waitForRendering(view))
        const brightnessBtn = findItem(view, "panelIndicator-brightness")
        const volumeBtn = findItem(view, "panelIndicator-volume")
        const clockBtn = findItem(view, "topBarClock")
        verify(brightnessBtn !== null && volumeBtn !== null && clockBtn !== null)
        const brightnessTip = findItem(brightnessBtn, "topBarButtonTooltip")
        const clockTip = findItem(clockBtn, "topBarClockTooltip")
        verify(brightnessTip !== null && clockTip !== null)
        compare(brightnessTip.delay, Kirigami.Units.toolTipDelay)
        compare(clockTip.delay, Kirigami.Units.toolTipDelay)
        compare(brightnessTip.preferredEdge, "bottom")
        compare(clockTip.preferredEdge, "bottom")

        mouseMove(brightnessBtn, brightnessBtn.width / 2, brightnessBtn.height / 2)
        tryCompare(brightnessTip, "opened", true)
        compare(brightnessTip.effectiveTailEdge, "top")
        verify(brightnessTip.background && brightnessTip.background.tailHeight > 0)

        mouseClick(volumeBtn)
        const entryPopup = findItem(view, "topBarEntryPopup")
        tryCompare(entryPopup, "visible", true)
        mouseMove(brightnessBtn, brightnessBtn.width / 2, brightnessBtn.height / 2)
        compare(brightnessTip.visible, false)
        compare(clockTip.visible, false)

        // Closing transition keeps visible true briefly; tooltip stays suppressed until closed.
        keyClick(Qt.Key_Escape)
        if (entryPopup.visible) {
            mouseMove(brightnessBtn, brightnessBtn.width / 2, brightnessBtn.height / 2)
            compare(brightnessTip.visible, false)
        }
        tryCompare(entryPopup, "visible", false)
        mouseMove(brightnessBtn, brightnessBtn.width / 2, brightnessBtn.height / 2)
        tryCompare(brightnessTip, "opened", true)
        mouseMove(view, 4, view.height - 4)
        tryCompare(brightnessTip, "opened", false)
    }
    function cursorHandlerFor(item) {
        if (!item) return null
        for (const list of [item.resources, item.data]) {
            if (!list) continue
            for (let i = 0; i < list.length; ++i) {
                const entry = list[i]
                if (entry && entry.cursorShape !== undefined) return entry
            }
        }
        return null
    }
    function test_interactiveControlsUsePointingHandCursorWhenEnabled(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {panelShowAll: true})
        verify(waitForRendering(view))

        // Top panel buttons carry a pointing-hand HoverHandler that follows enabled.
        for (const name of ["punchiMenuButton", "panelIndicator-volume", "topBarSearch", "topBarQuickControls", "topBarClock"]) {
            const btn = findItem(view, name)
            verify(btn !== null)
            const cursor = cursorHandlerFor(btn)
            verify(cursor !== null)
            compare(cursor.cursorShape, Qt.PointingHandCursor)
        }

        // Control Centre buttons, tiles, switches, and sliders carry PointingHandCursor when enabled.
        const quickBtn = findItem(view, "topBarQuickControls")
        mouseClick(quickBtn)
        const quickPopup = findItem(view, "topBarQuickControlsPopup")
        tryCompare(quickPopup, "visible", true)

        const enabledNames = [
            "controlCenterKeepOpen",
            "controlCenterTile-dnd",
            "topBarWifiSettings",
            "topBarWifiSwitch",
            "topBarBluetoothSettings",
            "topBarBluetoothSwitch",
            "topBarBrightnessSlider",
            "topBarVolumeSettings",
            "topBarMute",
            "topBarVolumeSlider"
        ]
        for (const name of enabledNames) {
            const ctrl = findItem(view, name)
            verify(ctrl !== null)
            verify(ctrl.enabled)
            const cursor = cursorHandlerFor(ctrl)
            verify(cursor !== null)
            compare(cursor.cursorShape, Qt.PointingHandCursor)
        }

        // Disabled controls keep Qt.ArrowCursor instead of lying with a pointing hand.
        const savedDisplays = brightnessProvider.displays
        try {
            const brightnessSlider = findItem(view, "topBarBrightnessSlider")
            const brightnessCursor = cursorHandlerFor(brightnessSlider)
            brightnessProvider.displays = []
            tryCompare(brightnessSlider, "enabled", false)
            compare(brightnessCursor.cursorShape, Qt.ArrowCursor)

            const volumeMute = findItem(view, "topBarMute")
            const volumeCursor = cursorHandlerFor(volumeMute)
            audioProvider.ready = false
            tryCompare(volumeMute, "enabled", false)
            compare(volumeCursor.cursorShape, Qt.ArrowCursor)
        } finally {
            brightnessProvider.displays = savedDisplays
            audioProvider.ready = true
        }

        // Hovering does not steal active keyboard focus.
        const keepOpen = findItem(view, "controlCenterKeepOpen")
        const volumeSettings = findItem(view, "topBarVolumeSettings")
        keepOpen.forceActiveFocus(Qt.TabFocusReason)
        verify(keepOpen.activeFocus)
        mouseMove(volumeSettings, volumeSettings.width / 2, volumeSettings.height / 2)
        verify(keepOpen.activeFocus)
        verify(!volumeSettings.activeFocus)
    }
    function test_unsavedOpenWifiConnectsDirectlyAndConfirmsReplacedInstance(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const cafeOpen = makeWifiNetwork(view, {name: "Cafe Open", connected: false, known: false, signalStrength: 0.75, secure: false})
        networkProvider.wirelessEnabled = true
        networkProvider.connected = false
        networkProvider.networks = [cafeOpen]
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))
        const list = findItem(detail, "topBarConnectivityEntries")
        tryCompare(list, "count", 1)
        tryVerify(() => list.itemAtIndex(0) !== null)
        verify(waitForRendering(view))

        const cafeContainer = list.itemAtIndex(0)
        const cafeRow = findItem(cafeContainer, "topBarConnectivityRow")
        verify(cafeRow !== null)
        verify(cafeRow.canDirectConnect)
        verify(!cafeRow.canPassphrasePrompt)

        mouseClick(cafeRow)
        compare(networkProvider.connectRequests.length, 1)
        verify(networkProvider.connectRequests[0] === cafeOpen)
        verify(fakeControls.network.connectPending)
        verify(findItem(cafeContainer, "topBarNetworkBusy").visible)
        compare(findItem(cafeContainer, "topBarNetworkState").text, "Connecting")

        // NetworkManager replaces the WifiNetwork instance once the open profile connects.
        const cafeSaved = makeWifiNetwork(view, {name: "Cafe Open", connected: true, known: true, signalStrength: 0.75, secure: false})
        networkProvider.connected = true
        networkProvider.connectionName = "Cafe Open"
        networkProvider.networks = [cafeSaved]
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        compare(findItem(detail, "topBarWifiConnectFeedback").visible, false)
        tryCompare(findItem(findItem(detail, "topBarWifiConnectedCard"), "topBarNetworkName"), "text", "Cafe Open")
        networkProvider.networks = []
    }
    function test_unsavedPassphraseWifiPromptValidationFailureConnectAndEapSettings(): void {
        resetFakes()
        networkProvider.passphraseSupported = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const home = makeWifiNetwork(view, {name: "Home", connected: true, known: true, signalStrength: 0.8, secure: true})
        const neighbor = makeWifiNetwork(view, {name: "Neighbor-5G", connected: false, known: false, signalStrength: 0.7, secure: true})
        const corp = makeWifiNetwork(view, {name: "Corp-EAP", connected: false, known: false, signalStrength: 0.6, secure: true, eapNetwork: true})
        networkProvider.wirelessEnabled = true
        networkProvider.connected = true
        networkProvider.connectionName = "Home"
        networkProvider.networks = [home, neighbor, corp]
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))
        const list = findItem(detail, "topBarConnectivityEntries")
        tryCompare(list, "count", 2)
        tryVerify(() => list.itemAtIndex(0) !== null && list.itemAtIndex(1) !== null)
        verify(waitForRendering(view))

        const neighborContainer = list.itemAtIndex(0)
        const neighborRow = findItem(neighborContainer, "topBarConnectivityRow")
        verify(neighborRow.canPassphrasePrompt)
        verify(!neighborRow.canDirectConnect)
        compare(neighborContainer.passphraseExpanded, false)

        // Clicking an unsaved PSK/SAE row expands the passphrase form without sending secrets.
        mouseClick(neighborRow)
        tryCompare(neighborContainer, "passphraseExpanded", true)
        verify(waitForRendering(view))
        compare(networkProvider.passphraseRequests.length, 0)
        const box = findItem(neighborContainer, "topBarWifiPassphraseBox")
        const field = findItem(neighborContainer, "topBarWifiPassphraseField")
        const reveal = findItem(neighborContainer, "topBarWifiPassphraseReveal")
        const cancelBtn = findItem(neighborContainer, "topBarWifiPassphraseCancel")
        const connectBtn = findItem(neighborContainer, "topBarWifiPassphraseConnect")
        verify(box.visible)
        tryCompare(field, "activeFocus", true)
        compare(connectBtn.enabled, false)
        compare(field.echoMode, TextInput.Password)

        mouseClick(reveal)
        compare(field.echoMode, TextInput.Normal)
        field.text = "short7"
        compare(connectBtn.enabled, false)

        mouseClick(cancelBtn)
        tryCompare(neighborContainer, "passphraseExpanded", false)
        compare(field.text, "")
        compare(reveal.checked, false)

        // Escape cancels cleanly and clears any typed secret.
        mouseClick(neighborRow)
        tryCompare(neighborContainer, "passphraseExpanded", true)
        verify(waitForRendering(view))
        tryCompare(field, "activeFocus", true)
        field.text = "partial-secret"
        keyClick(Qt.Key_Escape)
        tryCompare(neighborContainer, "passphraseExpanded", false)
        compare(field.text, "")

        // Submitting >= 8 chars passes secret + autoConnect once, keeps card/text on failure, and shows inline error.
        const autoConnect = findItem(neighborContainer, "topBarWifiAutoConnect")
        verify(autoConnect !== null && autoConnect.checked)
        mouseClick(neighborRow)
        tryCompare(neighborContainer, "passphraseExpanded", true)
        verify(waitForRendering(view))
        tryCompare(field, "activeFocus", true)
        field.text = "supersecret"
        mouseClick(autoConnect)
        compare(autoConnect.checked, false)
        tryCompare(connectBtn, "enabled", true)
        mouseClick(connectBtn)
        compare(networkProvider.passphraseRequests.length, 1)
        verify(networkProvider.passphraseRequests[0].network === neighbor)
        compare(networkProvider.passphraseRequests[0].passphrase, "supersecret")
        compare(networkProvider.passphraseRequests[0].autoConnect, false)
        compare(field.text, "supersecret")
        compare(neighborContainer.passphraseExpanded, true)
        compare(findItem(neighborContainer, "topBarWifiPassphraseInlineError").text, "Authenticating…")
        verify(fakeControls.network.connectPending)

        networkProvider.connectRequestFailed(neighbor, "auth")
        tryCompare(fakeControls.network, "connectPending", false)
        compare(neighborContainer.passphraseExpanded, true)
        compare(field.text, "supersecret")
        compare(findItem(neighborContainer, "topBarWifiPassphraseInlineError").text,
            "Incorrect password or authentication rejected")
        compare(findItem(detail, "topBarWifiConnectFeedback").visible, true)
        compare(findItem(detail, "topBarWifiConnectFeedbackText").text, "Authentication required for Neighbor-5G")
        compare(findItem(detail, "topBarWifiFeedbackSettings").visible, true)

        // Successful retry transitions the connected card and exposes Disconnect on the active card.
        field.text = "correctpass"
        mouseClick(autoConnect)
        mouseClick(connectBtn)
        compare(networkProvider.passphraseRequests.length, 2)
        compare(networkProvider.passphraseRequests[1].autoConnect, true)
        const neighborConnected = makeWifiNetwork(view, {name: "Neighbor-5G", connected: true, known: true, signalStrength: 0.7, secure: true})
        home.connected = false
        networkProvider.connectionName = "Neighbor-5G"
        networkProvider.networks = [home, neighborConnected, corp]
        networkProvider.changed()
        tryCompare(fakeControls.network, "connectPending", false)
        compare(findItem(detail, "topBarWifiConnectFeedback").visible, false)
        const connectedCard = findItem(detail, "topBarWifiConnectedCard")
        tryCompare(findItem(connectedCard, "topBarNetworkName"), "text", "Neighbor-5G")
        const disconnectBtn = findItem(connectedCard, "topBarWifiDisconnect")
        verify(disconnectBtn !== null && disconnectBtn.visible)
        mouseClick(disconnectBtn)
        compare(networkProvider.disconnectRequests.length, 1)
        verify(networkProvider.disconnectRequests[0] === neighborConnected)

        // Enterprise/unsupported network rows route directly to KDE Network Settings.
        let corpRow = null
        tryVerify(() => {
            for (let i = 0; i < list.count; ++i) {
                const candidate = findItem(list.itemAtIndex(i), "topBarConnectivityRow")
                if (candidate && candidate.displayName === "Corp-EAP") {
                    corpRow = candidate
                    return true
                }
            }
            return false
        })
        verify(waitForRendering(view))
        compare(corpRow.connectMode, "settings")
        verify(corpRow.canFallbackSettings)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "settingsModuleRequested"
        mouseClick(corpRow)
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "network")
        networkProvider.networks = []
    }
    function test_scrollableConnectivityAndControlsReserveVerticalScrollBarClearance(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        const view = createTemporaryObject(fixture, test, {reducedMotion: true, height: 320})
        const list = []
        for (let i = 0; i < 12; ++i)
            list.push(makeWifiNetwork(view, {name: "CorpNet-" + i, connected: false, known: true, signalStrength: 0.7 - i * 0.02, secure: true}))
        networkProvider.networks = list

        // Short screen forces Control Centre primary Flickable to scroll without clipping switches.
        openControls(view)
        const flick = findItem(view, "topBarControlsBody").parent
        const controlsBar = findItem(view, "topBarControlsScrollBar")
        verify(flick !== null && controlsBar !== null)
        tryCompare(controlsBar, "needed", true)
        verify(controlsBar.clearance > 0)
        const wifiSwitch = findItem(view, "topBarWifiSwitch")
        verify(wifiSwitch !== null)
        const switchRight = wifiSwitch.mapToItem(flick, wifiSwitch.width, 0).x
        verify(switchRight <= flick.width - controlsBar.clearance + 1,
            "Wi-Fi switch must stay left of the Control Centre vertical scrollbar")

        // Tall Wi-Fi Available list reserves clearance so right-aligned status labels stay unobstructed.
        mouseClick(findItem(findItem(view, "topBarWifiSection"), "topBarControlTitle"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))
        const entries = findItem(detail, "topBarConnectivityEntries")
        const entriesBar = findItem(detail, "topBarConnectivityScrollBar")
        verify(entries !== null && entriesBar !== null)
        tryCompare(entriesBar, "needed", true)
        verify(entriesBar.clearance > 0)
        tryVerify(() => entries.itemAtIndex(0) !== null)
        verify(waitForRendering(view))
        const stateLabel = findItem(entries.itemAtIndex(0), "topBarNetworkState")
        verify(stateLabel !== null && stateLabel.visible)
        const stateRight = stateLabel.mapToItem(entries, stateLabel.width, 0).x
        verify(stateRight <= entries.width - entriesBar.clearance + 1,
            "Network state label must stay left of the connectivity vertical scrollbar")
        networkProvider.networks = []
    }
    function test_bluetoothDetailControlsAndDeviceActions(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {reducedMotion: true})
        const buds = makeBluetoothDevice(view, {
            name: "Earbuds X8i", address: "11:22:33:44:55:66",
            connected: true, paired: true, icon: "audio-headphones",
            batteryAvailable: true, battery: 0.85
        })
        const speaker = makeBluetoothDevice(view, {
            name: "BLIK-FEEL 250", address: "22:33:44:55:66:77",
            connected: false, paired: true, icon: "audio-speakers",
            batteryAvailable: false, battery: -1
        })
        const mouse = makeBluetoothDevice(view, {
            name: "MX Anywhere", address: "33:44:55:66:77:88",
            connected: false, paired: false, icon: "input-mouse",
            batteryAvailable: false, battery: -1
        })
        bluetoothProvider.devices = [mouse, speaker, buds]
        bluetoothProvider.powered = true
        openControls(view)
        mouseClick(findItem(findItem(view, "topBarBluetoothSection"), "topBarControlDetails"))
        const detail = findItem(view, "topBarConnectivityDetail")
        tryCompare(detail, "enabled", true)
        verify(waitForRendering(view))

        const btSwitch = findItem(detail, "topBarConnectivityBluetoothSwitch")
        const btStatus = findItem(detail, "topBarBluetoothStatus")
        const scanBtn = findItem(detail, "topBarWifiScanButton")
        const searchBtn = findItem(detail, "topBarWifiSearchButton")
        const pairWizardBtn = findItem(detail, "topBarBluetoothPairWizard")
        verify(btSwitch !== null && btSwitch.checked)
        compare(btStatus.text, "hci0")
        verify(scanBtn !== null && scanBtn.visible && searchBtn !== null && searchBtn.visible)
        verify(pairWizardBtn !== null && pairWizardBtn.visible)

        // Pair wizard button signals host desktop integration.
        const pairSpy = createTemporaryObject(spyComponent, test)
        pairSpy.target = view
        pairSpy.signalName = "bluetoothPairingRequested"
        mouseClick(pairWizardBtn)
        compare(pairSpy.count, 1)

        // Scan button toggles adapter discovery.
        mouseClick(scanBtn)
        compare(bluetoothProvider.discoverRequests.length, 1)
        compare(bluetoothProvider.discoverRequests[0], true)
        tryCompare(btStatus, "text", "Discovering…")
        mouseClick(scanBtn)
        compare(bluetoothProvider.discoverRequests.length, 2)
        compare(bluetoothProvider.discoverRequests[1], false)

        // Devices are sorted Connected -> Paired -> Available with inline battery & actions.
        const list = findItem(detail, "topBarConnectivityEntries")
        tryCompare(list, "count", 3)
        tryVerify(() => list.itemAtIndex(0) !== null && list.itemAtIndex(1) !== null && list.itemAtIndex(2) !== null)
        verify(waitForRendering(view))

        function findDeviceContainer(name) {
            let found = null
            tryVerify(() => {
                for (let i = 0; i < list.count; ++i) {
                    const candidate = list.itemAtIndex(i)
                    if (candidate && findItem(candidate, "topBarNetworkName").text === name) {
                        found = candidate
                        return true
                    }
                }
                return false
            })
            verify(waitForRendering(view))
            return found
        }

        const connectedItem = list.itemAtIndex(0)
        compare(findItem(connectedItem, "topBarNetworkName").text, "Earbuds X8i")
        compare(findItem(connectedItem, "topBarNetworkState").text, "Connected · 85%")
        const disconnectBtn = findItem(connectedItem, "topBarBluetoothDisconnect")
        verify(disconnectBtn !== null && disconnectBtn.visible)
        mouseClick(disconnectBtn)
        compare(bluetoothProvider.disconnectRequests.length, 1)
        verify(bluetoothProvider.disconnectRequests[0] === buds)
        buds.connected = false
        bluetoothProvider.changed()
        tryCompare(fakeControls.bluetooth, "pendingDevice", null)

        // Paired row expands Connect & Forget drawer.
        const pairedItem = findDeviceContainer("BLIK-FEEL 250")
        mouseClick(findItem(pairedItem, "topBarConnectivityRow"))
        tryCompare(pairedItem, "btExpanded", true)
        verify(waitForRendering(view))
        const forgetBtn = findItem(pairedItem, "topBarBluetoothForget")
        const btConnectBtn = findItem(pairedItem, "topBarBluetoothConnect")
        verify(forgetBtn !== null && forgetBtn.visible)
        verify(btConnectBtn !== null && btConnectBtn.visible)
        mouseClick(btConnectBtn)
        compare(bluetoothProvider.connectRequests.length, 1)
        verify(bluetoothProvider.connectRequests[0] === speaker)
        speaker.connected = true
        bluetoothProvider.changed()
        tryCompare(fakeControls.bluetooth, "pendingDevice", null)

        // Available row expands Pair & Connect drawer and sends pairDevice().
        const mxContainer = findDeviceContainer("MX Anywhere")
        mouseClick(findItem(mxContainer, "topBarConnectivityRow"))
        tryCompare(mxContainer, "btExpanded", true)
        verify(waitForRendering(view))
        const btPairBtn = findItem(mxContainer, "topBarBluetoothPair")
        verify(btPairBtn !== null && btPairBtn.visible)
        compare(findItem(mxContainer, "topBarBluetoothForget").visible, false)
        mouseClick(btPairBtn)
        compare(bluetoothProvider.pairRequests.length, 1)
        verify(bluetoothProvider.pairRequests[0] === mouse)
        mouse.paired = true
        bluetoothProvider.changed()
        tryCompare(fakeControls.bluetooth, "pendingDevice", null)

        // Search filters devices by name, and Bluetooth switch turns off radio.
        mouseClick(searchBtn)
        const searchField = findItem(detail, "topBarWifiSearchField")
        tryCompare(searchField, "activeFocus", true)
        searchField.text = "earbuds"
        tryCompare(list, "count", 1)
        compare(findItem(list.itemAtIndex(0), "topBarNetworkName").text, "Earbuds X8i")
        mouseClick(btSwitch)
        compare(bluetoothProvider.lastRequest, false)
        bluetoothProvider.powered = false
        bluetoothProvider.changed()
        tryCompare(fakeControls.bluetooth, "pending", false)
        bluetoothProvider.devices = []
    }

    function test_displayTilePlacementAndClick(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test)
        view.displayOsdAvailable = true
        view.screenCaptureAvailable = true
        view.multipleScreens = false
        view.openQuickControls()
        const strip = findItem(view, "controlCenterTiles")
        verify(strip !== null)
        // Auto mode hides display when only 1 screen is connected.
        verify(strip.visibleIds.indexOf("display") < 0)

        view.multipleScreens = true
        const inhibitIdx = strip.visibleIds.indexOf("inhibit")
        const displayIdx = strip.visibleIds.indexOf("display")
        const screenshotIdx = strip.visibleIds.indexOf("screenshot")
        verify(inhibitIdx >= 0 && displayIdx > inhibitIdx && screenshotIdx > displayIdx)

        const displayTile = findItem(view, "controlCenterTile-display")
        verify(displayTile !== null && displayTile.visible)
        const osdSpy = createTemporaryObject(spyComponent, test)
        osdSpy.target = view
        osdSpy.signalName = "displayOsdRequested"
        const settingsSpy = createTemporaryObject(spyComponent, test)
        settingsSpy.target = view
        settingsSpy.signalName = "settingsModuleRequested"

        mouseClick(displayTile, displayTile.width / 2, displayTile.height / 2, Qt.RightButton)
        compare(settingsSpy.count, 1)
        compare(settingsSpy.signalArguments[0][0], "display")

        view.openQuickControls()
        const displayTileAgain = findItem(view, "controlCenterTile-display")
        mouseClick(displayTileAgain)
        tryCompare(osdSpy, "count", 1)
    }

    Component {
        id: fakeCatalogComponent
        QtObject {
            property int revision: 0
            // Mirrors the real DockItemCatalog contract: internal appId keys
            // ("terminal", "files", "desktop:...") differ from desktopId keys.
            property var rows: [
                {
                    appId: "item:trash",
                    desktopId: "",
                    name: "Trash",
                    iconName: "user-trash",
                    appIconName: "user-trash",
                    description: "",
                    installed: false
                },
                {
                    appId: "terminal",
                    desktopId: "org.kde.konsole.desktop",
                    name: "Konsole",
                    iconName: "terminal-preset",
                    appIconName: "utilities-terminal",
                    description: "Terminal",
                    installed: true
                },
                {
                    appId: "files",
                    desktopId: "org.kde.dolphin.desktop",
                    name: "Dolphin",
                    iconName: "system-file-manager",
                    appIconName: "org.kde.dolphin",
                    description: "File Manager",
                    installed: true
                },
                {
                    appId: "desktop:org.kde.kcalc.desktop",
                    desktopId: "org.kde.kcalc.desktop",
                    name: "KCalc",
                    iconName: "calc-generic",
                    appIconName: "accessories-calculator",
                    description: "Scientific Calculator",
                    installed: true
                },
                {
                    appId: "desktop:org.example.fallback.desktop",
                    desktopId: "org.example.fallback.desktop",
                    name: "Fallback Icon App",
                    iconName: "preferences-system",
                    appIconName: "",
                    description: "Uses iconName when appIconName is empty",
                    installed: true
                },
                {
                    appId: "desktop:org.example.removed.desktop",
                    desktopId: "org.example.removed.desktop",
                    name: "Removed App",
                    iconName: "removed-icon",
                    appIconName: "removed-icon",
                    description: "Uninstalled",
                    installed: false
                }
            ]
            function application(appId) {
                if (typeof appId !== "string" || appId.startsWith("item:"))
                    return ({})
                for (let i = 0; i < rows.length; ++i) {
                    if (rows[i].appId === appId)
                        return rows[i]
                }
                return ({})
            }
            function applicationByDesktopId(desktopId) {
                if (typeof desktopId !== "string" || desktopId.length === 0)
                    return ({})
                for (let i = 0; i < rows.length; ++i) {
                    const row = rows[i]
                    if (row.desktopId === desktopId && row.installed === true
                            && !String(row.appId || "").startsWith("item:")) {
                        return row
                    }
                }
                return ({})
            }
        }
    }

    Component {
        id: fakeSearchModelComponent
        ListModel {
            property string query: ""
            Component.onCompleted: {
                append({
                    desktopId: "org.kde.konsole.desktop",
                    name: "Konsole",
                    iconName: "terminal-preset",
                    appIconName: "utilities-terminal",
                    description: "Terminal"
                })
                append({
                    desktopId: "org.kde.dolphin.desktop",
                    name: "Dolphin",
                    iconName: "system-file-manager",
                    appIconName: "org.kde.dolphin",
                    description: "File Manager"
                })
                append({
                    desktopId: "org.kde.kcalc.desktop",
                    name: "KCalc",
                    iconName: "calc-generic",
                    appIconName: "accessories-calculator",
                    description: "Scientific Calculator"
                })
            }
        }
    }

    function test_quickAppsInlinePickerPinLaunchRemoveAndLimit(): void {
        resetFakes()
        const catalog = createTemporaryObject(fakeCatalogComponent, test)
        const searchModel = createTemporaryObject(fakeSearchModelComponent, test)
        fakeControls.applicationCatalog = catalog
        fakeControls.applicationSearch = searchModel

        const view = createTemporaryObject(fixture, test)
        view.openQuickControls()
        const strip = findItem(view, "controlCenterTiles")
        const card = findItem(view, "topBarControlsCard")
        verify(strip !== null && card !== null)
        verify(strip.emptySlotCount > 0)

        const pinSpy = createTemporaryObject(spyComponent, test)
        pinSpy.target = view
        pinSpy.signalName = "controlCenterQuickAppPinRequested"
        const launchSpy = createTemporaryObject(spyComponent, test)
        launchSpy.target = view
        launchSpy.signalName = "controlCenterQuickAppLaunchRequested"
        const removeSpy = createTemporaryObject(spyComponent, test)
        removeSpy.target = view
        removeSpy.signalName = "controlCenterQuickAppRemoveRequested"

        const viewport = findItem(view, "controlCenterTileViewport")
        strip.currentPage = Math.floor(strip.visibleCount / strip.pageSize)
        tryCompare(viewport, "visualPage", strip.currentPage)
        const addTile = findItem(view, "controlCenterTileAdd-0")
        verify(addTile !== null && addTile.visible)
        tryCompare(addTile, "x", 0)
        mouseClick(addTile)
        tryCompare(card, "detailSection", "addApp")
        tryCompare(card, "detailProgress", 1)

        const picker = findItem(view, "topBarQuickAppPicker")
        verify(picker !== null && picker.visible)
        const konsoleRow = findItem(picker, "quickAppPickerRow-org.kde.konsole.desktop")
        verify(konsoleRow !== null)
        mouseClick(konsoleRow)
        compare(pinSpy.count, 1)
        compare(pinSpy.signalArguments[0][0], "org.kde.konsole.desktop")
        tryCompare(card, "detailProgress", 0)

        // Pin preset (Konsole), discovered app (KCalc), iconName-fallback app, and uninstalled app.
        view.controlCenterPinnedApps = [
            "org.kde.konsole.desktop",
            "org.kde.kcalc.desktop",
            "org.example.fallback.desktop",
            "org.example.removed.desktop"
        ]
        const pinnedTile = findItem(view, "controlCenterTile-app-org.kde.konsole.desktop")
        const kcalcTile = findItem(view, "controlCenterTile-app-org.kde.kcalc.desktop")
        const fallbackTile = findItem(view, "controlCenterTile-app-org.example.fallback.desktop")
        const removedTile = findItem(view, "controlCenterTile-app-org.example.removed.desktop")
        verify(pinnedTile !== null && kcalcTile !== null && fallbackTile !== null && removedTile !== null)

        // Verify actual icon source (appIconName preferred over iconName), tooltip, and accessible name.
        compare(findItem(pinnedTile, "controlCenterTileIcon").source, "utilities-terminal")
        compare(findItem(pinnedTile, "controlCenterTileIcon").isMask, false)
        compare(pinnedTile.label, "Konsole")
        compare(pinnedTile.tooltipLabel, "Konsole")
        compare(pinnedTile.Accessible.name, "Konsole")

        compare(findItem(kcalcTile, "controlCenterTileIcon").source, "accessories-calculator")
        compare(findItem(kcalcTile, "controlCenterTileIcon").isMask, false)
        compare(kcalcTile.label, "KCalc")
        compare(kcalcTile.tooltipLabel, "KCalc")
        compare(kcalcTile.Accessible.name, "KCalc")

        compare(findItem(fallbackTile, "controlCenterTileIcon").source, "preferences-system")
        compare(fallbackTile.label, "Fallback Icon App")

        compare(findItem(removedTile, "controlCenterTileIcon").source, "application-x-executable")
        compare(removedTile.label, "org.example.removed.desktop")

        // Revision change on uninstall falls back cleanly; reinstall restores metadata.
        catalog.rows = catalog.rows.map(row => row.desktopId === "org.kde.kcalc.desktop"
            ? Object.assign({}, row, { installed: false }) : row)
        catalog.revision += 1
        compare(findItem(kcalcTile, "controlCenterTileIcon").source, "application-x-executable")
        compare(kcalcTile.label, "org.kde.kcalc.desktop")

        catalog.rows = catalog.rows.map(row => row.desktopId === "org.kde.kcalc.desktop"
            ? Object.assign({}, row, { installed: true }) : row)
        catalog.revision += 1
        compare(findItem(kcalcTile, "controlCenterTileIcon").source, "accessories-calculator")
        compare(kcalcTile.label, "KCalc")

        // Null catalog degrades gracefully without losing pins.
        fakeControls.applicationCatalog = null
        compare(findItem(kcalcTile, "controlCenterTileIcon").source, "application-x-executable")
        compare(kcalcTile.label, "org.kde.kcalc.desktop")
        fakeControls.applicationCatalog = catalog
        compare(findItem(kcalcTile, "controlCenterTileIcon").source, "accessories-calculator")

        strip.currentPage = Math.floor(strip.visibleIds.indexOf("app:org.kde.konsole.desktop") / strip.pageSize)
        tryCompare(pinnedTile, "x", pinnedTile.columnIndex * (strip.tileWidth + strip.gap))
        verify(pinnedTile.visible)

        const contextPopup = findItem(view, "controlCenterQuickAppContextPopup")
        verify(contextPopup !== null)
        const contextMenu = findItem(view, "controlCenterQuickAppContext")
        verify(contextMenu !== null)
        const quickPopup = findItem(view, "topBarQuickControlsPopup")
        verify(quickPopup !== null)

        // Right-click opens the shared context menu instead of removing at once.
        mouseClick(pinnedTile, pinnedTile.width / 2, pinnedTile.height / 2, Qt.RightButton)
        tryCompare(contextPopup, "visible", true)
        tryCompare(contextMenu, "visible", true)
        compare(removeSpy.count, 0)
        compare(contextMenu.initialFocusReason, Qt.MouseFocusReason)
        compare(findItem(contextMenu, "contextRowRemoveFromControlCenter").visible, true)

        // Escape dismisses only the context menu and leaves Control centre open.
        wait(0)
        keyClick(Qt.Key_Escape)
        tryCompare(contextPopup, "visible", false)
        compare(quickPopup.visible, true)
        compare(removeSpy.count, 0)

        // Menu key opens the context menu with keyboard focus reason.
        pinnedTile.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Menu)
        tryCompare(contextPopup, "visible", true)
        compare(contextMenu.initialFocusReason, Qt.TabFocusReason)

        // Clicking the context menu backdrop closes only the context menu.
        const backdrop = findItem(contextMenu, "menuAppContextBackdrop")
        verify(backdrop !== null)
        mouseClick(backdrop, 8, 8)
        tryCompare(contextPopup, "visible", false)
        compare(quickPopup.visible, true)

        // Explicit removal action removes the pinned app and keeps Control centre open.
        mouseClick(pinnedTile, pinnedTile.width / 2, pinnedTile.height / 2, Qt.RightButton)
        tryCompare(contextPopup, "visible", true)
        const removeRow = findItem(contextMenu, "contextRowRemoveFromControlCenter")
        verify(removeRow !== null && removeRow.visible)
        removeRow.clicked()
        tryCompare(contextPopup, "visible", false)
        compare(quickPopup.visible, true)
        compare(removeSpy.count, 1)
        compare(removeSpy.signalArguments[0][0], "org.kde.konsole.desktop")

        mouseClick(pinnedTile)
        compare(launchSpy.count, 1)
        compare(launchSpy.signalArguments[0][0], "org.kde.konsole.desktop")

        const tenApps = []
        for (let i = 0; i < 10; ++i) tenApps.push("app-" + i + ".desktop")
        view.controlCenterPinnedApps = tenApps
        compare(strip.canAddQuickApp, false)
        compare(strip.emptySlotCount, 0)

        fakeControls.applicationCatalog = null
        fakeControls.applicationSearch = null
    }

    function test_airplaneModeCoordinatesRadiosAndRestoresPreviousState(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        bluetoothProvider.powered = true
        networkProvider.wwanHardwareEnabled = true
        networkProvider.wwanEnabled = true
        networkProvider.hotspotSupported = true
        networkProvider.hotspotActive = true

        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            controlCenterShowAll: true
        })
        openControls(view)

        const airplaneTile = findItem(view, "controlCenterTile-airplane")
        verify(airplaneTile !== null && airplaneTile.visible)
        compare(fakeControls.airplaneMode.active, false)
        compare(findItem(airplaneTile, "controlCenterTileIcon").source, "network-flightmode-off-symbolic")

        mouseClick(airplaneTile)
        compare(networkProvider.stopHotspotCalls, 1)
        compare(networkProvider.lastRequest, false)
        compare(bluetoothProvider.lastRequest, false)
        compare(networkProvider.wwanRequests, [false])

        networkProvider.hotspotActive = false
        networkProvider.wirelessEnabled = false
        bluetoothProvider.powered = false
        networkProvider.wwanEnabled = false
        tryCompare(fakeControls.airplaneMode, "active", true)
        compare(findItem(airplaneTile, "controlCenterTileIcon").source, "network-flightmode-on-symbolic")

        // Let pending confirmations settle before restoring radios.
        fakeControls.network.finish(true, "")
        fakeControls.bluetooth.finish(true, "")

        // Clear and restore only previously enabled radios (Wi-Fi disabled if hardware off).
        networkProvider.lastRequest = false
        bluetoothProvider.lastRequest = false
        networkProvider.wwanRequests = []
        mouseClick(airplaneTile)
        compare(networkProvider.lastRequest, true)
        compare(bluetoothProvider.lastRequest, true)
        compare(networkProvider.wwanRequests, [true])
    }

    function test_hotspotTileAndConnectivityDrawerConfigureStartAndStop(): void {
        resetFakes()
        networkProvider.wirelessEnabled = true
        networkProvider.hotspotSupported = true
        networkProvider.hotspotHasSavedConnection = false

        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            controlCenterShowAll: true
        })
        openControls(view)

        const strip = findItem(view, "controlCenterTiles")
        verify(strip !== null && strip.focusTileById("hotspot"))
        const hotspotTile = findItem(view, "controlCenterTile-hotspot")
        tryCompare(hotspotTile, "visible", true)
        compare(findItem(hotspotTile, "controlCenterTileIcon").source, "network-wireless-hotspot-symbolic")

        // Without a saved AP connection, clicking the Hotspot tile opens the inline editor.
        mouseClick(hotspotTile)
        const section = findItem(view, "topBarHotspotSection")
        const editor = findItem(view, "topBarHotspotEditor")
        verify(section !== null && section.visible)
        tryCompare(editor, "visible", true)

        const ssidField = findItem(view, "topBarHotspotSsidField")
        const passField = findItem(view, "topBarHotspotPassphraseField")
        const startButton = findItem(view, "topBarHotspotStartButton")
        verify(ssidField !== null && passField !== null && startButton !== null)

        ssidField.text = "PunchiLab"
        passField.text = "short"
        compare(startButton.enabled, false)

        passField.text = "secret-ap-1"
        compare(startButton.enabled, true)
        mouseClick(startButton)
        compare(networkProvider.hotspotRequests.length, 1)
        compare(networkProvider.hotspotRequests[0].ssid, "PunchiLab")
        compare(networkProvider.hotspotRequests[0].passphrase, "secret-ap-1")

        networkProvider.hotspotHasSavedConnection = true
        networkProvider.hotspotSsid = "PunchiLab"
        networkProvider.hotspotActive = true
        compare(passField.text, "")
        const hotspotSwitch = findItem(view, "topBarHotspotSwitch")
        verify(hotspotSwitch !== null && hotspotSwitch.checked)

        mouseClick(hotspotSwitch)
        compare(networkProvider.stopHotspotCalls, 1)

        networkProvider.hotspotActive = false
        mouseClick(hotspotSwitch)
        compare(networkProvider.startSavedHotspotCalls, 1)

        mouseClick(findItem(view, "topBarConnectivityBack"))
        tryCompare(findItem(view, "topBarControlsCard"), "detailProgress", 0)
        verify(strip.focusTileById("hotspot"))
        tryCompare(hotspotTile, "visible", true)
        mouseClick(hotspotTile)
        compare(networkProvider.startSavedHotspotCalls, 2)
    }

    function test_popupReleaseUnloadsLoaderAndRequestsMemoryTrim(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true
        })
        const trimSpy = createTemporaryObject(spyComponent, test)
        trimSpy.target = view
        trimSpy.signalName = "memoryReleaseRequested"

        openControls(view)
        verify(findItem(view, "topBarControlsCard") !== null)
        compare(trimSpy.count, 0)

        view.closePopups()
        tryCompare(findItem(view, "topBarQuickControlsPopup"), "visible", false)
        // controlsReleaseTimer unloads the card and requests a debounced trim after 1000 ms.
        tryCompare(trimSpy, "count", 1, 2500)
        compare(findItem(view, "topBarControlsCard"), null)
    }

    function test_airplaneTileRetriesMissingRadiosAndRecoversFromPersistentRejection(): void {
        resetFakes()
        networkProvider.wirelessEnabled = false
        networkProvider.wwanHardwareEnabled = true
        networkProvider.wwanEnabled = true
        bluetoothProvider.powered = true

        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            controlCenterShowAll: true
        })
        openControls(view)

        const tile = findItem(view, "controlCenterTile-airplane")
        verify(tile !== null && tile.visible)

        // Activate Airplane Mode (disables Bluetooth and WWAN).
        mouseClick(tile)
        compare(bluetoothProvider.lastRequest, false)
        compare(networkProvider.wwanRequests, [false])
        bluetoothProvider.powered = false
        networkProvider.wwanEnabled = false
        fakeControls.bluetooth.finish(true, "")
        tryCompare(fakeControls.airplaneMode, "active", true)
        tryCompare(fakeControls.airplaneMode, "pending", false)

        // First restore attempt: Bluetooth succeeds, WWAN rejects.
        networkProvider.wwanRequests = []
        networkProvider.wwanReturnValue = false
        mouseClick(tile)
        compare(bluetoothProvider.lastRequest, true)
        compare(networkProvider.wwanRequests, [])
        bluetoothProvider.powered = true
        fakeControls.bluetooth.finish(true, "")
        verify(fakeControls.airplaneMode.hasSnapshot)
        verify(fakeControls.airplaneMode.restoreRetryPending)

        // Successful first retry restores only the missing WWAN radio.
        bluetoothProvider.lastRequest = false
        networkProvider.wwanReturnValue = true
        mouseClick(tile)
        compare(bluetoothProvider.lastRequest, false)
        compare(networkProvider.wwanRequests, [true])
        networkProvider.wwanEnabled = true
        tryCompare(fakeControls.airplaneMode, "hasSnapshot", false)
        tryCompare(fakeControls.airplaneMode, "pending", false)

        // Second cycle with persistent WWAN rejection: after 1 retry fails,
        // the next tile click starts a fresh activation from observed radios.
        networkProvider.wwanRequests = []
        mouseClick(tile)
        bluetoothProvider.powered = false
        networkProvider.wwanEnabled = false
        fakeControls.bluetooth.finish(true, "")
        tryCompare(fakeControls.airplaneMode, "active", true)

        networkProvider.wwanRequests = []
        networkProvider.wwanReturnValue = false
        mouseClick(tile)
        bluetoothProvider.powered = true
        fakeControls.bluetooth.finish(true, "")
        verify(fakeControls.airplaneMode.restoreRetryPending)

        // Persistent retry fails -> releases restore cycle.
        mouseClick(tile)
        compare(fakeControls.airplaneMode.restoreRequested, false)
        compare(fakeControls.airplaneMode.hasSnapshot, false)

        // Next click initiates fresh Airplane Mode activation on Bluetooth.
        bluetoothProvider.lastRequest = true
        mouseClick(tile)
        compare(bluetoothProvider.lastRequest, false)
    }

    function test_controlCenterTilesHorizontalAndVerticalPaging(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            screenCaptureAvailable: true,
            controlCenterShowAll: true,
            controlCenterLayout: "compact",
            controlCenterPinnedApps: ["org.test.a", "org.test.b", "org.test.c"],
            controlCenterKeepOpen: true
        })
        verify(view !== null)
        openControls(view)
        const strip = findItem(view, "controlCenterTiles")
        const viewport = findItem(view, "controlCenterTileViewport")
        verify(strip !== null && viewport !== null)
        tryVerify(() => strip.pageCount >= 3, 2000,
            "Need at least 3 pages to detect double steps, got " + strip.pageCount)

        // Start on middle page (1).
        strip.currentPage = 1
        compare(strip.currentPage, 1)

        // Pure horizontal right-to-left (-120) advances exactly one page (1 -> 2), never 1 -> 3.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -120, 0)
        compare(strip.currentPage, 2)
        // Pure horizontal left-to-right (+120) steps back exactly one page (2 -> 1).
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 120, 0)
        compare(strip.currentPage, 1)

        // Vertical wheel still works identically (1 -> 0 -> 1).
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, 120)
        compare(strip.currentPage, 0)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120)
        compare(strip.currentPage, 1)

        // Diagonal events count once along the dominant axis.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -120, 12)
        compare(strip.currentPage, 2)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 60, 60)
        compare(strip.currentPage, 2)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 60, 60)
        compare(strip.currentPage, 1)

        // Switching axis clears partial residue.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -60, 0)
        compare(strip.currentPage, 1)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -60)
        compare(strip.currentPage, 1)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -60, 0)
        compare(strip.currentPage, 1)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -60, 0)
        compare(strip.currentPage, 2)

        // Two rapid notches back from page 2 reach page 0 cleanly.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 120, 0)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 120, 0)
        compare(strip.currentPage, 0)
        // Edge clamp + immediate reverse on first valid notch.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 120, 0)
        compare(strip.currentPage, 0)
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -120, 0)
        compare(strip.currentPage, 1)

        // Hiding resets partial accumulator residue.
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, -60, 0)
        strip.visible = false
        strip.visible = true
        compare(strip.wheelAccumulator, 0)
    }
    function test_panelSettingsShortcutsRouteUnifiedSignalAndClosePopups(): void {
        resetFakes()
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true, clockPopupMode: "balloon"
        })
        const emitted = []
        view.panelSettingsRequested.connect(function(section) { emitted.push(section) })

        // Control centre settings button closes quick controls and emits control-center.
        openControls(view)
        const quickPopup = findItem(view, "topBarQuickControlsPopup")
        mouseClick(findItem(view, "controlCenterSettings"))
        tryCompare(quickPopup, "visible", false)
        compare(emitted, ["control-center"])

        // Dashboard tab gear emits dashboard and closes clock balloon.
        mouseClick(findItem(view, "topBarClock"))
        const clockPopup = findItem(view, "topBarCalendarPopup")
        tryCompare(clockPopup, "opened", true)
        verify(waitForRendering(clockPopup.contentItem))
        let dashGear = null
        tryVerify(function() {
            dashGear = findChild(clockPopup.contentItem, "clockBalloonSettingsButton")
            return dashGear !== null && dashGear.width > 0 && dashGear.height > 0
        })
        const dashPoint = dashGear.mapToItem(view, dashGear.width / 2, dashGear.height / 2)
        mouseClick(view, dashPoint.x, dashPoint.y)
        tryCompare(clockPopup, "visible", false)
        compare(emitted, ["control-center", "dashboard"])

        // Switching to the Media tab keeps the framed header gear routing to dashboard and closes the popup.
        mouseClick(findItem(view, "topBarClock"))
        tryCompare(clockPopup, "opened", true)
        verify(waitForRendering(clockPopup.contentItem))
        let mediaTab = null
        tryVerify(function() {
            mediaTab = findChild(clockPopup.contentItem, "clockBalloonTab-media")
            return mediaTab !== null && mediaTab.width > 0
        })
        const mediaPoint = mediaTab.mapToItem(view, mediaTab.width / 2, mediaTab.height / 2)
        mouseClick(view, mediaPoint.x, mediaPoint.y)
        const mediaGear = findChild(clockPopup.contentItem, "clockBalloonSettingsButton")
        const mediaGearPoint = mediaGear.mapToItem(view, mediaGear.width / 2, mediaGear.height / 2)
        mouseClick(view, mediaGearPoint.x, mediaGearPoint.y)
        tryCompare(clockPopup, "visible", false)
        compare(emitted, ["control-center", "dashboard", "dashboard"])
    }
}
