// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import "../config"
import "../config/PunchiClockPresets.js" as PunchiClockPresets
import "../adapters/kde"

// Services of the optional top panel. One instance serves every bar window so
// the clock, the provider clients and the pending-operation state stay shared.
// Every provider adapter is loaded only while the panel is enabled, so a shell
// that keeps the panel off never subscribes to PipeWire, NetworkManager, BlueZ
// or UDisks2, and disabling the switch releases them.
QtObject {
    id: root
    required property PunchiShellSettings settings
    readonly property var recentFiles: recentLoader.item
    readonly property LazyLoader recentLoader: LazyLoader {
        active: root.active
        component: Component { PunchiRecentItemsService {} }
    }
    property var runningApplications: null
    readonly property var windowVisibility: root.runningApplications ? root.runningApplications.visibilityState : null
    readonly property var desktopPeek: desktopPeekLoader.item
    readonly property LazyLoader desktopPeekLoader: LazyLoader {
        active: root.active
        component: Component { PunchiDesktopPeekAdapter {} }
    }
    readonly property var desktopPreviewWindows: root.desktopsNeeded && root.runningApplications
        ? root.runningApplications.desktopPreviewWindows : []
    readonly property Binding desktopPreviewSubscription: Binding {
        target: root.runningApplications
        property: "desktopPreviewsRequested"
        value: root.desktopsNeeded
        when: root.runningApplications !== null
    }
    property var updateNotice: null
    property var sharedApplicationCatalog: null
    readonly property var applicationCatalog: root.sharedApplicationCatalog
    readonly property PunchiApplicationSearchAdapter applicationSearch: PunchiApplicationSearchAdapter {
        sourceModel: root.sharedApplicationCatalog
    }
    property bool clockBalloonOpen: false
    property int clockBalloonTab: 0
    readonly property bool active: root.settings.topBarEnabled
    readonly property bool telemetryNeeded: root.active && (root.clockBalloonOpen
        || (root.settings.topBarClockPopupMode === "balloon" && root.settings.topBarClockShowCpuPill))
    readonly property bool audioSpectrumNeeded: root.active
        && root.settings.topBarClockMediaSpectrumEnabled
        && root.clockBalloonOpen && root.clockBalloonTab === 2 && root.media.playing
    readonly property bool audioEqualizerNeeded: root.active
        && root.settings.topBarClockMediaEqualizerEnabled
    readonly property bool desktopsNeeded: root.active
        && root.clockBalloonOpen && root.clockBalloonTab === 3
    readonly property bool systemTrayNeeded: root.active
        && root.settings.topBarThirdPartyTrayEnabled
    // Minute precision unless the chosen clock format shows seconds. The view
    // owns the text; the shared clock only decides how often it changes.
    readonly property SystemClock clock: SystemClock {
        enabled: root.active
        precision: PunchiClockPresets.showsSeconds(root.settings.topBarClockTimeFormat)
            ? SystemClock.Seconds : SystemClock.Minutes
    }
    readonly property var notificationHistory: notificationHistoryLoader.item
    readonly property var notificationProvider: notificationLoader.item
    readonly property var lockProvider: notificationFallbackLoader.item
    readonly property var notificationFallbackProvider: root.settings.notificationFallbackEnabled
        ? root.lockProvider : null
    readonly property var mediaProvider: mediaLoader.item
    readonly property var brightnessProvider: brightnessLoader.item
    readonly property var audioProvider: audioLoader.item
    readonly property var audioDeviceObserver: audioDeviceObserverLoader.item
    readonly property var networkProvider: networkLoader.item
    readonly property var bluetoothProvider: bluetoothLoader.item
    readonly property var storageProvider: storageLoader.item
    readonly property var energyProvider: energyLoader.item
    readonly property var nightLight: nightLightLoader.item
    readonly property var keyboardBrightness: keyboardBrightnessLoader.item
    readonly property var themeMode: themeModeLoader.item
    readonly property PunchiKdeToolAdapter tools: PunchiKdeToolAdapter {
        active: root.active
    }
    property var sharedDistribution: null
    readonly property PunchiUserProfile userProfile: PunchiUserProfile {}
    readonly property var distributionInfo: root.sharedDistribution !== null
        ? root.sharedDistribution : ownedDistributionLoader.item
    readonly property LazyLoader ownedDistributionLoader: LazyLoader {
        active: root.sharedDistribution === null
        component: Component { PunchiDistributionInfo {} }
    }
    readonly property var shortcutHints: shortcutHintsLoader.item
    // The session provider imports org.kde.kworkspace, which is a separate QML
    // module in some installations. Loading it from a source keeps a missing
    // module a warning instead of a configuration failure: the panel loses its
    // session actions and the dock still starts. A Component declared inline
    // resolves the type eagerly and does not contain the import error.
    // Reuse the shell-owned session actions when mounted in the full shell so
    // disabling the top panel never unloads the application menu's session row.
    property var sharedSessionActions: null
    readonly property var sessionProvider: ownedSessionLoader.item
    readonly property LazyLoader ownedSessionLoader: LazyLoader {
        active: root.sharedSessionActions === null
        source: "../adapters/kde/PunchiSessionManagementAdapter.qml"
    }
    readonly property PunchiSessionActionService ownedSessionActions: PunchiSessionActionService {
        provider: root.sessionProvider
    }
    readonly property var sessionActions: root.sharedSessionActions !== null
        ? root.sharedSessionActions : root.ownedSessionActions
    readonly property PunchiDoNotDisturbService dnd: PunchiDoNotDisturbService {
        provider: root.notificationProvider
    }
    readonly property PunchiNotificationFallbackService notificationFallback: PunchiNotificationFallbackService {
        provider: root.notificationFallbackProvider
    }
    readonly property PunchiMediaControlService media: PunchiMediaControlService {
        provider: root.mediaProvider
    }
    readonly property PunchiBrightnessControlService brightness: PunchiBrightnessControlService {
        provider: root.brightnessProvider
        osdVisible: root.settings.topBarBrightnessOsdVisible
        onOsdVisibleRequested: function(value) {
            root.settings.topBarBrightnessOsdVisible = value
        }
    }
    readonly property PunchiHolidayService holidays: PunchiHolidayService {
        enabled: root.settings.topBarCalendarHolidaysEnabled
        regionSetting: root.settings.topBarCalendarHolidayRegion
        weatherCountry: root.settings.topBarWeatherLocation
            ? String(root.settings.topBarWeatherLocation.country || "") : ""
    }
    readonly property PunchiAudioPreferencesAdapter audioPreferences: PunchiAudioPreferencesAdapter {}
    readonly property PunchiAudioOutputsService audioOutputs: PunchiAudioOutputsService {
        bluetooth: root.bluetooth
        deviceObserver: root.audioDeviceObserver
        audioProvider: root.audioProvider
    }
    readonly property PunchiAudioControlService audio: PunchiAudioControlService {
        provider: root.audioProvider
        preferences: root.audioPreferences
    }
    readonly property PunchiAudioEqualizerService audioEqualizer: PunchiAudioEqualizerService {
        provider: root.equalizerLoader.item
        audioProvider: root.audioProvider
        settings: root.settings
    }
    readonly property PunchiAudioWarningService audioWarnings: PunchiAudioWarningService {
        screenLocked: !root.lockProvider || root.lockProvider.screenLocked !== false
        audio: root.audio
        equalizer: root.audioEqualizer
        settings: root.settings
    }
    readonly property PunchiNetworkControlService network: PunchiNetworkControlService {
        provider: root.networkProvider
    }
    readonly property PunchiBluetoothControlService bluetooth: PunchiBluetoothControlService {
        provider: root.bluetoothProvider
    }
    property var sharedAirplaneMode: null
    readonly property var airplaneMode: root.sharedAirplaneMode ?? ownedAirplaneLoader.item
    readonly property LazyLoader ownedAirplaneLoader: LazyLoader {
        active: root.sharedAirplaneMode === null
        component: Component {
            PunchiAirplaneModeService { network: root.network; bluetooth: root.bluetooth }
        }
    }
    readonly property PunchiEnergyService energy: PunchiEnergyService {
        provider: root.energyProvider
    }
    readonly property var weatherProvider: weatherLoader.item
    readonly property PunchiWeatherService weather: PunchiWeatherService {
        provider: root.weatherProvider
        settings: root.settings
    }
    readonly property var telemetryProvider: telemetryLoader.item
    readonly property Binding telemetrySamplingBinding: Binding {
        target: root.telemetryProvider
        property: "fastSampling"
        value: root.clockBalloonOpen
        when: root.telemetryProvider !== null
    }
    readonly property PunchiSystemTelemetryService telemetry: PunchiSystemTelemetryService {
        provider: root.telemetryProvider
    }
    readonly property var virtualDesktopProvider: virtualDesktopLoader.item
    readonly property PunchiVirtualDesktopService desktops: PunchiVirtualDesktopService {
        provider: root.virtualDesktopProvider
    }
    readonly property var spectrumProvider: spectrumLoader.item
    readonly property PunchiAudioSpectrumService spectrum: PunchiAudioSpectrumService {
        provider: root.spectrumProvider
    }
    readonly property var trayProvider: trayLoader.item
    readonly property PunchiSystemTrayService tray: PunchiSystemTrayService {
        provider: root.trayProvider
    }
    readonly property var keyboardLayoutProvider: keyboardLayoutLoader.item
    readonly property PunchiKeyboardLayoutService keyboardLayout: PunchiKeyboardLayoutService {
        provider: root.keyboardLayoutProvider
    }
    readonly property var kdeConnectProvider: kdeConnectLoader.item
    readonly property PunchiKdeConnectService kdeConnect: PunchiKdeConnectService {
        provider: root.kdeConnectProvider
    }
    readonly property var plasmaVaultProvider: plasmaVaultLoader.item
    readonly property PunchiPlasmaVaultService plasmaVault: PunchiPlasmaVaultService {
        provider: root.plasmaVaultProvider
    }
    readonly property var cameraProvider: cameraLoader.item
    readonly property PunchiCameraMonitorService camera: PunchiCameraMonitorService {
        provider: root.cameraProvider
    }
    readonly property var printerProvider: printerLoader.item
    readonly property PunchiPrinterService printers: PunchiPrinterService {
        provider: root.printerProvider
    }
    readonly property var keyLocksProvider: keyLocksLoader.item
    readonly property PunchiKeyboardLocksService keyLocks: PunchiKeyboardLocksService {
        provider: root.keyLocksProvider
    }
    readonly property PunchiClipboardAdapter clipboard: PunchiClipboardAdapter {
        active: root.active
    }
    readonly property var storage: root.storageProvider
    function launchKRunner(): bool { return root.tools.launchKRunner() }
    function launchBluetoothWizard(): bool { return root.tools.launchBluetoothWizard() }
    readonly property bool screenCaptureAvailable: root.tools.screenCaptureAvailable
    function launchScreenCapture(recording: bool): bool { return root.tools.launchScreenCapture(recording) }
    readonly property bool plasmaWeatherAvailable: root.tools.plasmaWeatherAvailable
    function launchPlasmaWeather(): bool { return root.tools.launchPlasmaWeather() }
    readonly property bool kweatherAvailable: root.tools.kweatherAvailable
    function launchKWeather(): bool { return root.tools.launchKWeather() }
    readonly property bool displayOsdAvailable: root.tools.displayOsdAvailable
    function launchDisplayOsd(): bool { return root.tools.launchDisplayOsd() }
    readonly property bool kdeConnectAppAvailable: root.tools.kdeConnectAvailable
    function launchKdeConnect(): bool { return root.tools.launchKdeConnect() }
    readonly property bool desktopCubeAvailable: root.tools.desktopCubeAvailable
    function launchDesktopOverview(): bool { return root.tools.launchDesktopOverview() }
    function launchDesktopCube(): bool { return root.tools.launchDesktopCube() }
    function desktopWallpaperUrl(screenIndex: int, preferDark: bool): string {
        return root.tools.desktopWallpaperUrl(screenIndex, preferDark)
    }
    function activateDesktopWindow(winId: string, desktopId: string): bool {
        return root.runningApplications ? root.runningApplications.activatePreviewWindow(winId, desktopId) : false
    }
    signal notificationAppUnavailable(string appName, string appIcon, bool appIconIsFile)
    signal notificationAppActivated(string desktopId)
    signal playerWindowActivated(string desktopId)
    signal playerWindowUnavailable()
    // Injected by PunchiTopBarHost from a visible bar window so Wayland
    // xdg-activation tokens can be obtained when launching a closed app.
    property var notificationLauncher: null
    property var pendingNotificationActivations: ({})
    property var pendingPlayerActivations: ({})
    // Focus an existing player window without minimizing it if already active.
    // Waits for the backend reply and tries the normalized playerName once when
    // the MPRIS desktopEntry returns not-found or rejected.
    function activatePlayerWindow(desktopEntry: string, playerName: string): int {
        const first = String(desktopEntry || "").trim()
        const second = String(playerName || "").trim().toLowerCase().replace(/\s+/g, "-")
        const candidates = []
        if (first.length > 0) candidates.push(first)
        if (second.length > 0 && second.toLowerCase() !== first.toLowerCase())
            candidates.push(second)
        return root.dispatchNextPlayerActivation(candidates)
    }
    function dispatchNextPlayerActivation(candidates: var): int {
        const activation = root.runningApplications ? root.runningApplications.windowActivation : null
        const useFocus = activation && typeof activation.requestFocus === "function"
        const useActivate = activation && typeof activation.requestActivate === "function"
        if (!Array.isArray(candidates) || candidates.length === 0 || (!useFocus && !useActivate)) {
            root.playerWindowUnavailable()
            return 0
        }
        const current = candidates[0]
        const remaining = candidates.slice(1)
        const requestId = useFocus
            ? activation.requestFocus(current)
            : activation.requestActivate(current)
        if (requestId <= 0) {
            if (remaining.length > 0) return root.dispatchNextPlayerActivation(remaining)
            root.playerWindowUnavailable()
            return 0
        }
        const next = Object.assign({}, root.pendingPlayerActivations)
        next[requestId] = {desktopId: current, remaining: remaining}
        root.pendingPlayerActivations = next
        return requestId
    }
    // Map background notifier helpers that have no window of their own to the
    // real user-facing application desktop entry.
    function normalizeNotificationDesktopId(desktopId: string): string {
        const clean = String(desktopId || "").trim()
        if (clean.length === 0) return ""
        const lower = clean.toLowerCase()
        if (lower === "org.kde.discover.notifier" || lower === "org.kde.discover.notifier.desktop")
            return "org.kde.discover"
        return clean
    }
    // Launch a validated installed .desktop entry when focusing an open window
    // finds none. Never executes raw commands; DesktopLauncher verifies via
    // KService.
    function tryLaunchNotificationApplication(desktopId: string): bool {
        const launcher = root.notificationLauncher
        if (!launcher || typeof launcher.launch !== "function")
            return false
        const clean = root.normalizeNotificationDesktopId(desktopId)
        if (clean.length === 0 || clean.indexOf("..") >= 0 || clean.indexOf("/") >= 0)
            return false
        const candidate = clean.endsWith(".desktop") ? clean : clean + ".desktop"
        if (launcher.launch(candidate)) {
            root.notificationAppActivated(candidate)
            return true
        }
        return false
    }
    // Focus an existing window for a notification's sanitized desktop-entry
    // hint (never minimizing if already active), and launch the installed
    // application when no open window is found. Reports failure via
    // notificationAppUnavailable only when neither focus nor launch succeeds.
    function activateNotificationApplication(
        desktopId: string, appName: string, appIcon: string, appIconIsFile: bool): int {
        const id = root.normalizeNotificationDesktopId(desktopId)
        const safeName = String(appName || "")
        const safeIcon = String(appIcon || "")
        const safeIsFile = appIconIsFile === true
        if (!id) {
            root.notificationAppUnavailable(safeName, safeIcon, safeIsFile)
            return 0
        }
        const activation = root.runningApplications ? root.runningApplications.windowActivation : null
        const useFocus = activation && typeof activation.requestFocus === "function"
        const useActivate = activation && typeof activation.requestActivate === "function"
        if (!useFocus && !useActivate) {
            if (!root.tryLaunchNotificationApplication(id))
                root.notificationAppUnavailable(safeName, safeIcon, safeIsFile)
            return 0
        }
        const requestId = useFocus
            ? activation.requestFocus(id)
            : activation.requestActivate(id)
        if (requestId <= 0) {
            if (!root.tryLaunchNotificationApplication(id))
                root.notificationAppUnavailable(safeName, safeIcon, safeIsFile)
            return 0
        }
        const next = Object.assign({}, root.pendingNotificationActivations)
        next[requestId] = {desktopId: id, appName: safeName, appIcon: safeIcon, appIconIsFile: safeIsFile}
        root.pendingNotificationActivations = next
        return requestId
    }
    readonly property Connections notificationActivationChanges: Connections {
        target: root.runningApplications ? root.runningApplications.windowActivation : null
        ignoreUnknownSignals: true
        function onFinished(requestId, desktopId, status) {
            const playerIntent = root.pendingPlayerActivations[requestId]
            if (playerIntent) {
                const nextPlayer = Object.assign({}, root.pendingPlayerActivations)
                delete nextPlayer[requestId]
                root.pendingPlayerActivations = nextPlayer
                if (status === "activated" || status === "requested") {
                    root.playerWindowActivated(desktopId || playerIntent.desktopId)
                } else if ((status === "not-found" || status === "rejected")
                        && playerIntent.remaining.length > 0) {
                    root.dispatchNextPlayerActivation(playerIntent.remaining)
                } else {
                    root.playerWindowUnavailable()
                }
                return
            }
            const intent = root.pendingNotificationActivations[requestId]
            if (!intent) return
            const next = Object.assign({}, root.pendingNotificationActivations)
            delete next[requestId]
            root.pendingNotificationActivations = next
            if (status === "activated" || status === "requested" || status === "starting") {
                root.notificationAppActivated(desktopId || intent.desktopId)
            } else if (!root.tryLaunchNotificationApplication(intent.desktopId)) {
                root.notificationAppUnavailable(intent.appName, intent.appIcon, intent.appIconIsFile)
            }
        }
    }
    function openSettingsModule(module: string): bool {
        return root.tools.openSettingsModule(module)
    }
    function openAbout(): bool { return root.tools.openAbout() }
    function openSystemSettings(): bool { return root.tools.openSystemSettings() }
    function openSystemMonitor(): bool { return root.tools.openSystemMonitor() }
    function requestSessionAction(action: string): bool {
        return root.sessionActions.request(action)
    }
    readonly property LazyLoader notificationHistoryLoader: LazyLoader {
        active: root.active
        component: Component { PunchiNotificationHistoryAdapter {} }
    }
    readonly property LazyLoader notificationLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiNotificationStateAdapter { active: true }
        }
    }
    readonly property LazyLoader notificationFallbackLoader: LazyLoader {
        active: root.active && (root.settings.notificationFallbackEnabled || root.settings.audioWarningsEnabled)
        component: Component {
            PunchiNotificationFallbackAdapter {
                watchLock: root.active && root.settings.audioWarningsEnabled
                enabled: root.active && root.settings.notificationFallbackEnabled
                historyEnabled: root.settings.notificationFallbackHistoryEnabled
                ownerState: root.dnd.ownerState
                absenceSettled: root.dnd.absenceSettled
                manualDndActive: root.dnd.manualActive
            }
        }
    }
    readonly property LazyLoader mediaLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiMprisAdapter { active: true }
        }
    }
    readonly property LazyLoader brightnessLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiBrightnessAdapter {
                active: true
                showOsd: root.settings.topBarBrightnessOsdVisible
            }
        }
    }
    readonly property LazyLoader audioLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiAudioAdapter { active: true }
        }
    }
    readonly property LazyLoader audioDeviceObserverLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiAudioDeviceObserverAdapter { active: true }
        }
    }
    readonly property LazyLoader networkLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiNetworkAdapter { active: true }
        }
    }
    readonly property LazyLoader bluetoothLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiBluetoothAdapter { active: true }
        }
    }
    readonly property LazyLoader storageLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiStorageAdapter { active: true }
        }
    }
    readonly property LazyLoader energyLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiEnergyAdapter { active: true }
        }
    }
    readonly property LazyLoader weatherLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiWeatherAdapter { active: true }
        }
    }
    readonly property LazyLoader shortcutHintsLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiGlobalShortcutHintsAdapter { active: true }
        }
    }
    readonly property LazyLoader nightLightLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiNightLightAdapter { active: true }
        }
    }
    readonly property LazyLoader keyboardBrightnessLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiKeyboardBrightnessAdapter { active: true }
        }
    }
    readonly property LazyLoader themeModeLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiThemeModeAdapter { active: true }
        }
    }
    readonly property LazyLoader telemetryLoader: LazyLoader {
        active: root.telemetryNeeded
        component: Component {
            PunchiSystemTelemetryAdapter { active: true }
        }
    }
    readonly property LazyLoader virtualDesktopLoader: LazyLoader {
        active: root.desktopsNeeded
        component: Component {
            PunchiVirtualDesktopAdapter { active: true }
        }
    }
    readonly property LazyLoader spectrumLoader: LazyLoader {
        active: root.audioSpectrumNeeded
        component: Component {
            PunchiAudioSpectrumAdapter { active: true }
        }
    }
    readonly property LazyLoader equalizerLoader: LazyLoader {
        active: root.audioEqualizerNeeded
        component: Component {
            PunchiAudioEqualizerAdapter {
                nodeNames: root.audioProvider ? root.audioProvider.playbackNodeNames : []
            }
        }
    }
    readonly property LazyLoader trayLoader: LazyLoader {
        active: root.systemTrayNeeded
        component: Component {
            PunchiSystemTrayAdapter { active: true }
        }
    }
    readonly property LazyLoader keyboardLayoutLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiKeyboardLayoutAdapter { active: true }
        }
    }
    readonly property LazyLoader kdeConnectLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiKdeConnectAdapter { active: true }
        }
    }
    readonly property LazyLoader plasmaVaultLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiPlasmaVaultAdapter { active: true }
        }
    }
    readonly property LazyLoader cameraLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiCameraMonitorAdapter { active: true }
        }
    }
    readonly property LazyLoader printerLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiPrinterAdapter {
                active: true
                detailActive: false
            }
        }
    }
    readonly property LazyLoader keyLocksLoader: LazyLoader {
        active: root.active
        component: Component {
            PunchiKeyboardLocksAdapter { active: true }
        }
    }
}
