#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify the real adapter surface consumed by services, inside Quickshell.

The QML unit tests use mocks, so a service can call a method that the real
adapter never exposes without any test noticing. This probe instantiates every
real adapter that services and modules consume and checks the expected members
without invoking side-effecting actions such as opening the Trash or launching
applications.
"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='punchi-adapter-contract-') as directory:
        config = Path(directory)
        shutil.copytree(root / 'adapters', config / 'adapters')
        shutil.copytree(root / 'services', config / 'services')
        shutil.copytree(root / 'config', config / 'config')
        (config / 'shell.qml').write_text('''//@ pragma UseQApplication
//@ pragma RespectSystemStyle
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "adapters/kde"
import "services"
import Punchi.Kde as Native
ShellRoot {
    id: probe
    property int failures: 0
    function fail(reason: string): void {
        probe.failures++
        console.error("PUNCHI_ADAPTER_CONTRACT_FAILED", reason)
    }
    function checkMethods(owner, name, methods) {
        for (const method of methods)
            if (typeof owner[method] !== "function") probe.fail(name + "." + method + " is not callable")
    }
    function checkProperties(owner, name, properties) {
        for (const property of properties)
            if (!(property in owner)) probe.fail(name + "." + property + " is missing")
    }
    PunchiDesktopApplicationAdapter { id: application }
    PunchiApplicationCatalogAdapter { id: catalog }
    PunchiApplicationSearchAdapter { id: search }
    PunchiRecentDocumentsAdapter { id: recent }
    PunchiRecentApplicationsAdapter { id: recentApplications }
    PunchiRecentApplicationsSelection { id: recentApplicationsSelection }
    PunchiFilePlacesAdapter { id: places }
    PunchiApplicationMediaAdapter { id: media }
    PunchiUserProfile { id: profile }
    PunchiMotionPreferences { id: motion }
    PunchiNetworkAdapter { id: network }
    PunchiBluetoothAdapter { id: bluetooth }
    PunchiStorageAdapter { id: storage }
    PunchiBrightnessAdapter { id: brightness }
    PunchiEnergyAdapter { id: energy }
    PunchiEnergyService { id: energyService; provider: energy }
    PunchiMprisAdapter { id: mpris }
    PunchiNotificationStateAdapter { id: notificationState }
    PunchiNotificationHistoryAdapter { id: notificationHistory }
    PunchiMprisAdapter { id: sessionMedia }
    PunchiAudioControlService { id: audioControl }
    PunchiKdeToolAdapter { id: tools }
    PunchiGlobalShortcutHintsAdapter { id: shortcutHints }
    PunchiNightLightAdapter { id: nightLight }
    PunchiKeyboardBrightnessAdapter { id: keyboardBrightness }
    PunchiThemeModeAdapter { id: themeMode }
    PunchiSystemTelemetryAdapter { id: systemTelemetry }
    PunchiSystemTelemetryService { id: systemTelemetryService; provider: systemTelemetry }
    PunchiWeatherAdapter { id: weather }
    PunchiWeatherService { id: weatherService; provider: weather }
    PunchiVirtualDesktopAdapter { id: virtualDesktops }
    PunchiDesktopPeekAdapter { id: desktopPeek }
    PunchiRunningApplications { id: runningService; catalog: QtObject {} }
    PunchiVirtualDesktopService { id: virtualDesktopService; provider: virtualDesktops }
    PunchiAudioSpectrumAdapter { id: audioSpectrum }
    PunchiAudioSpectrumService { id: audioSpectrumService; provider: audioSpectrum }
    PunchiSystemTrayAdapter { id: systemTray }
    PunchiSystemTrayService { id: systemTrayService; provider: systemTray }
    PunchiKeyboardLayoutAdapter { id: keyboardLayout }
    PunchiKeyboardLayoutService { id: keyboardLayoutService; provider: keyboardLayout }
    PunchiKdeConnectAdapter { id: kdeConnect }
    PunchiKdeConnectService { id: kdeConnectService; provider: kdeConnect }
    PunchiPlasmaVaultAdapter { id: plasmaVault }
    PunchiPlasmaVaultService { id: plasmaVaultService; provider: plasmaVault }
    PunchiCameraMonitorAdapter { id: cameraMonitor }
    PunchiCameraMonitorService { id: cameraMonitorService; provider: cameraMonitor }
    PunchiPrinterAdapter { id: printerAdapter }
    PunchiPrinterService { id: printerService; provider: printerAdapter }
    PunchiKeyboardLocksAdapter { id: keyLocksAdapter }
    PunchiKeyboardLocksService { id: keyLocksService; provider: keyLocksAdapter }
    PunchiClipboardAdapter { id: clipboard }
    PunchiAudioMixerAdapter { id: mixer }
    PunchiAudioPreferencesAdapter { id: audioPreferences }
    PunchiSessionManagementAdapter { id: sessionAdapter }
    PunchiSessionActionService { id: sessionActions; provider: sessionAdapter }
    // The real native KWin action owner the settings window consumes. Only its
    // member surface is read here; open() is never invoked.
    Native.KWinTilingEditor { id: tilingEditor }
    Component.onCompleted: Qt.callLater(function() {
        // Consumers: PunchiApplicationLaunchService, PunchiApplicationActivationService,
        // PunchiApplicationContextService, PunchiTrashService, PunchiFolderNavigationController,
        // PunchiDock.qml and the settings catalog projections.
        probe.checkMethods(application, "PunchiDesktopApplicationAdapter",
            ["launch", "actions", "launchAction", "canLaunchNewWindow", "openTrash",
             "openDownloads", "openHome", "openFolderLocation", "openFolderPath", "openFolderUrl",
             "openPlace", "openRecent"])
        probe.checkProperties(application, "PunchiDesktopApplicationAdapter",
            ["applicationCount", "activationItem", "launchFinished"])
        let discoverUpdates = false
        const discoverActions = application.actions("org.kde.discover.desktop")
        for (const action of discoverActions)
            if (action && action.actionId === "Updates" && action.name === "Updates fixture") discoverUpdates = true
        if (!discoverUpdates)
            probe.fail("org.kde.discover.desktop does not expose the Updates action")
        probe.checkMethods(catalog, "PunchiApplicationCatalogAdapter", ["get", "application"])
        probe.checkProperties(catalog, "PunchiApplicationCatalogAdapter", ["count", "revision", "presets"])
        // The fullscreen menu groups rows by the desktop entry's categories, so
        // the map a consumer reads must carry that member.
        if (catalog.count > 0)
            probe.checkProperties(catalog.get(0), "PunchiApplicationCatalogAdapter.get(0)", ["categories"])
        probe.checkProperties(search, "PunchiApplicationSearchAdapter", ["sourceModel", "query", "count"])
        probe.checkMethods(recent, "PunchiRecentDocumentsAdapter", ["forget"])
        probe.checkProperties(recent, "PunchiRecentDocumentsAdapter", ["sourceModel", "desktopId", "count"])
        probe.checkMethods(recentApplications, "PunchiRecentApplicationsAdapter",
                            ["recordAccess", "setTrackingEnabled", "openTrackingSettings"])
        probe.checkProperties(recentApplications, "PunchiRecentApplicationsAdapter",
                            ["enabled", "available", "trackingEnabled"])
        probe.checkProperties(recentApplicationsSelection, "PunchiRecentApplicationsSelection",
            ["sourceModel", "enabled", "maximumItems", "excludedStorageIds", "count", "items"])
        probe.checkMethods(places, "PunchiFilePlacesAdapter", ["enterGroup", "leaveGroup", "acceptsUrl"])
        probe.checkProperties(places, "PunchiFilePlacesAdapter",
            ["sourceModel", "desktopId", "count", "remainingCount", "showAll", "groupName"])
        probe.checkMethods(media, "PunchiApplicationMediaAdapter", ["refresh"])
        probe.checkProperties(media, "PunchiApplicationMediaAdapter",
            ["desktopId", "desktopEntry", "revision", "player", "players", "playing"])
        probe.checkProperties(profile, "PunchiUserProfile", ["displayName", "photoUrl", "avatarSource"])
        probe.checkProperties(motion, "PunchiMotionPreferences",
            ["reducedMotion", "clickDuration", "enterDuration", "leaveDuration", "slideDuration"])
        // Top panel providers. Only the contract is read; every action method
        // stays uncalled so the probe cannot change audio, radio or storage.
        // The audio provider is Quickshell's PipeWire service. Creating it
        // requires a live PipeWire socket, which this isolated probe does not
        // own, so its contract runs in tst_topbar_controls with a provider
        // double; the control service is checked here.
        probe.checkMethods(audioControl, "PunchiAudioControlService",
            ["setPercent", "toggleMute", "beginGesture", "endGesture"])
        probe.checkProperties(audioControl, "PunchiAudioControlService",
            ["available", "ready", "description", "volume", "percent", "muted",
             "maximumPercent", "gestureStale"])
        probe.checkMethods(network, "PunchiNetworkAdapter",
            ["setWirelessEnabled", "setScannerEnabled", "setWwanEnabled",
             "startSavedHotspot", "startHotspot", "stopHotspot", "clearHotspotError",
             "isSecure", "isOpenNetwork",
             "requiresPassphrase", "securityName", "connectMode",
             "canConnectNetwork", "connectFailureCode", "connectNetwork",
             "connectNetworkWithPassphrase"])
        probe.checkProperties(network, "PunchiNetworkAdapter",
            ["available", "wirelessEnabled", "wirelessHardwareEnabled", "connected", "connectionName", "signalStrength", "connecting",
             "networks", "scannerEnabled", "scannerSupported", "devicePresent",
             "networkConnectSupported", "passphraseConnectSupported",
             "wwanHardwareEnabled", "wwanEnabled", "hotspotSupported",
             "hotspotActive", "hotspotBusy", "hotspotHasSavedConnection",
             "hotspotSsid", "hotspotError"])
        probe.checkMethods(bluetooth, "PunchiBluetoothAdapter", ["setPowered"])
        probe.checkProperties(bluetooth, "PunchiBluetoothAdapter",
            ["available", "adapterCount", "adapterName", "powered", "blocked", "devices"])
        probe.checkMethods(mpris, "PunchiMprisAdapter", ["playbackStatus"])
        probe.checkProperties(mpris, "PunchiMprisAdapter", ["players", "count"])
        probe.checkMethods(notificationHistory, "PunchiNotificationHistoryAdapter", ["open"])
        probe.checkProperties(notificationHistory, "PunchiNotificationHistoryAdapter", ["available"])
        probe.checkMethods(notificationState, "PunchiNotificationStateAdapter", ["refresh", "setManualEnabled"])
        probe.checkProperties(notificationState, "PunchiNotificationStateAdapter",
            ["available", "reading", "valid", "inhibited", "manualActive", "manualWritable", "ownerState", "absenceSettled", "lastError"])
        probe.checkMethods(brightness, "PunchiBrightnessAdapter", ["refresh", "setPercent"])
        probe.checkProperties(brightness, "PunchiBrightnessAdapter",
            ["available", "displays", "pending", "lastTarget", "lastPercent",
             "lastSuccess", "lastError"])
        probe.checkMethods(energy, "PunchiEnergyAdapter",
            ["refresh", "setProfile", "setManualInhibition"])
        probe.checkProperties(energy, "PunchiEnergyAdapter",
            ["available", "powerDevilAvailable", "upowerAvailable",
             "powerProfilesDaemonAvailable", "powerProfilesAvailable",
             "batteriesValid", "powerProfileValid", "lastError",
             "profileChoices", "currentProfile", "configuredProfile",
             "performanceInhibitedReason", "performanceDegradedReason",
             "profileHolds", "tlpInstalled", "profilePending", "profileError",
             "batteries", "hasBatteries",
             "hasInternalBatteries", "hasCumulative", "percent",
             "percentKnown", "pluggedIn", "chargeState", "healthPercent",
             "healthKnown", "remainingMsec", "chargeStartThreshold",
             "chargeStopThreshold", "conservationModeEnabled",
             "lidPresent", "triggersLidAction", "inhibitsLidAction",
             "hasAnyInhibition", "requestedInhibitions",
             "manualInhibitionAvailable", "manuallyInhibited",
             "manualInhibitionApplicationId",
             "inhibitionPending", "inhibitionError"])
        probe.checkMethods(energyService, "PunchiEnergyService",
            ["refresh", "setProfile", "setManualInhibition"])
        probe.checkProperties(energyService, "PunchiEnergyService",
            ["available", "powerProfilesAvailable", "batteriesAvailable",
             "valid", "profiles", "activeProfile", "activeProfileValid",
             "activeProfileLabel", "defaultProfile", "isInDefaultProfile",
             "profilePending", "profileError",
             "hasBatteries", "hasInternalBatteries", "hasCumulative",
             "pluggedIn", "percent", "percentKnown", "percentText",
             "chargeState", "chargeStateLabel", "healthPercent",
             "healthKnown", "healthText", "remainingMsec",
             "chargeStartThreshold", "chargeStopThreshold",
             "hasChargeLimit", "conservationModeEnabled", "lidPresent",
             "inhibitsLidAction", "hasAnyInhibition",
             "requestedInhibitions", "batteries",
             "manualInhibitionAvailable", "manuallyInhibited",
             "manualInhibitionApplicationId",
             "inhibitionPending", "inhibitionError",
             "activeExternalInhibitions", "autoRelevant",
             "remainingTimeText", "iconName", "statusText"])
        probe.checkMethods(storage, "PunchiStorageAdapter",
            ["refresh", "clearResult", "mountVolume", "mountAndOpenVolume",
             "openVolume", "unmountVolume", "checkVolume", "triggerVolumeAction",
             "removeDrive", "driveConnected"])
        if (typeof storage.clearResult === "function")
            storage.clearResult()
        probe.checkProperties(storage, "PunchiStorageAdapter",
            ["available", "devices", "volumeActions", "pending", "lastOperation",
             "lastTarget", "lastSuccess", "lastError"])
        probe.checkMethods(tools, "PunchiKdeToolAdapter",
            ["launchKRunner", "launchBluetoothWizard", "launchScreenCapture",
             "launchDisplayOsd", "launchDesktopOverview", "launchDesktopCube",
             "desktopWallpaperUrl", "launchPlasmaWeather", "launchKWeather",
             "openSettingsModule", "settingsModuleId", "openAbout",
             "openSystemSettings", "openSystemMonitor"])
        probe.checkMethods(sessionMedia, "PunchiMprisAdapter", ["playbackStatus", "refreshPosition", "seekTo"])
        probe.checkMethods(mixer, "PunchiAudioMixerAdapter",
            ["setVolume", "setMuted", "setDefault", "openOptions",
             "startMicTest", "stopMicTest", "playMicTest", "stopMicTestPlayback", "clearMicTest"])
        probe.checkProperties(mixer, "PunchiAudioMixerAdapter",
            ["active", "available", "outputs", "inputs", "playback", "recording",
             "normalVolume", "maximumVolume",
             "micTestAvailable", "micTestTarget", "micTestRecording",
             "micTestPlaying", "micTestHasRecording", "micTestLevel", "micTestError"])
        probe.checkMethods(audioPreferences, "PunchiAudioPreferencesAdapter", ["setOsdVisible", "setBoostEnabled"])
        probe.checkProperties(audioPreferences, "PunchiAudioPreferencesAdapter", ["osdVisible", "osdWritable", "boostEnabled", "boostWritable"])
        probe.checkMethods(clipboard, "PunchiClipboardAdapter", ["open"])
        probe.checkProperties(clipboard, "PunchiClipboardAdapter", ["active", "available", "lastError"])
        probe.checkProperties(tools, "PunchiKdeToolAdapter", ["active", "screenCaptureAvailable", "displayOsdAvailable", "desktopCubeAvailable", "plasmaWeatherAvailable", "kweatherAvailable"])
        probe.checkMethods(shortcutHints, "PunchiGlobalShortcutHintsAdapter", ["refresh"])
        probe.checkProperties(shortcutHints, "PunchiGlobalShortcutHintsAdapter",
            ["active", "systemMonitor", "suspend", "restart", "shutdown", "lock", "logout", "powerProfile"])
        probe.checkMethods(nightLight, "PunchiNightLightAdapter",
            ["refresh", "setEnabled", "setMode", "setInhibited", "previewStrength", "setStrength", "stopPreview"])
        probe.checkProperties(nightLight, "PunchiNightLightAdapter",
            ["active", "available", "enabled", "running", "inhibited", "busy",
             "currentTemperature", "targetTemperature", "strength", "mode"])
        probe.checkMethods(keyboardBrightness, "PunchiKeyboardBrightnessAdapter", ["refresh", "setPercent"])
        probe.checkProperties(keyboardBrightness, "PunchiKeyboardBrightnessAdapter",
            ["active", "available", "brightness", "maxBrightness", "percent"])
        probe.checkMethods(themeMode, "PunchiThemeModeAdapter", ["refresh", "toggle"])
        probe.checkProperties(themeMode, "PunchiThemeModeAdapter",
            ["active", "available", "darkMode", "pending", "currentPackage", "lightPackage", "darkPackage", "targetPackage", "lastError"])
        probe.checkMethods(systemTelemetry, "PunchiSystemTelemetryAdapter", ["refresh"])
        probe.checkProperties(systemTelemetry, "PunchiSystemTelemetryAdapter",
            ["active", "fastSampling", "available", "cpuPercent", "cpuTemperatureC",
             "memoryPercent", "memoryUsedGiB", "memoryTotalGiB",
             "rootDiskPercent", "rootDiskUsedGiB", "rootDiskTotalGiB",
             "gpuAvailable", "gpuPercent", "gpuTemperatureC", "loadAverageText"])
        probe.checkMethods(systemTelemetryService, "PunchiSystemTelemetryService", ["refresh"])
        probe.checkProperties(systemTelemetryService, "PunchiSystemTelemetryService",
            ["available", "cpuPercent", "cpuTemperatureC",
             "memoryPercent", "memoryUsedGiB", "memoryTotalGiB",
             "rootDiskPercent", "rootDiskUsedGiB", "rootDiskTotalGiB",
             "gpuAvailable", "gpuPercent", "gpuTemperatureC", "loadAverageText"])
        probe.checkMethods(weather, "PunchiWeatherAdapter",
            ["searchLocations", "clearSearch", "fetchForecast", "clearForecast"])
        probe.checkProperties(weather, "PunchiWeatherAdapter",
            ["active", "defaultCelsius", "searching", "searchResults", "searchError",
             "loadingForecast", "forecast", "forecastError", "lastFetchedMs"])
        probe.checkMethods(weatherService, "PunchiWeatherService",
            ["refresh", "searchLocations", "clearSearch", "selectLocation", "clearLocation",
             "conditionText", "shortDayLabel"])
        probe.checkProperties(weatherService, "PunchiWeatherService",
            ["configured", "cityName", "unitMode", "useCelsius", "unitSymbol",
             "providerAvailable", "searching", "searchResults", "searchError",
             "loadingForecast", "forecastError", "hasForecast", "temperature",
             "highTemp", "lowTemp", "iconName", "conditionKey", "conditionLabel", "dailyForecast"])
        probe.checkMethods(desktopPeek, "PunchiDesktopPeekAdapter", ["toggle"])
        probe.checkProperties(desktopPeek, "PunchiDesktopPeekAdapter",
            ["available", "showingDesktop", "pending"])
        probe.checkProperties(runningService, "PunchiRunningApplications",
            ["desktopPreviewWindows", "desktopPreviewsRequested"])
        if (runningService.desktopPreviewsRequested !== undefined) {
            runningService.desktopPreviewsRequested = true
            if (runningService.backend.desktopPreviewsRequested !== true)
                probe.fail("PunchiRunningApplications.desktopPreviewsRequested does not reach the backend")
            runningService.desktopPreviewsRequested = false
        }
        probe.checkMethods(virtualDesktops, "PunchiVirtualDesktopAdapter",
            ["refresh", "switchDesktop", "createDesktop", "removeDesktop", "renameDesktop"])
        probe.checkProperties(virtualDesktops, "PunchiVirtualDesktopAdapter",
            ["active", "available", "desktops", "currentDesktopId", "desktopRows", "busy", "lastError"])
        probe.checkMethods(virtualDesktopService, "PunchiVirtualDesktopService",
            ["refresh", "switchDesktop", "createDesktop", "removeDesktop", "renameDesktop"])
        probe.checkProperties(virtualDesktopService, "PunchiVirtualDesktopService",
            ["available", "desktops", "desktopCount", "currentDesktopId", "desktopRows",
             "busy", "lastError", "currentDesktopName"])
        probe.checkProperties(audioSpectrum, "PunchiAudioSpectrumAdapter",
            ["active", "available", "capturing", "levels"])
        probe.checkProperties(audioSpectrumService, "PunchiAudioSpectrumService",
            ["available", "active", "levels"])
        probe.checkMethods(systemTray, "PunchiSystemTrayAdapter",
            ["refresh", "activate", "secondaryActivate", "requestMenu", "triggerMenuItem"])
        probe.checkProperties(systemTray, "PunchiSystemTrayAdapter",
            ["active", "available", "items", "allItems", "menuItems", "menuItemId"])
        probe.checkMethods(systemTrayService, "PunchiSystemTrayService",
            ["refresh", "activate", "secondaryActivate", "requestMenu", "triggerMenuItem"])
        probe.checkProperties(systemTrayService, "PunchiSystemTrayService",
            ["available", "items", "allItems", "menuItems", "menuItemId"])
        if (!systemTray.items || systemTrayService.items !== systemTray.items
                || !systemTray.allItems || systemTrayService.allItems !== systemTray.allItems
                || typeof systemTray.items.dataChanged !== "function"
                || typeof systemTrayService.menuRequestFinished !== "function")
            probe.fail("Third-party tray must forward the native model and menu completion")
        if (tools.settingsModuleId("display") !== "kcm_kscreen")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(display) is not kcm_kscreen")
        if (!tools.launcher.settingsModuleSupported("kcm_kscreen"))
            probe.fail("KdeToolLauncher does not allow kcm_kscreen")
        if (tools.settingsModuleId("nightlight") !== "kcm_nightlight")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(nightlight) is not kcm_nightlight")
        if (!tools.launcher.settingsModuleSupported("kcm_nightlight"))
            probe.fail("KdeToolLauncher does not allow kcm_nightlight")
        if (tools.settingsModuleId("theme") !== "kcm_lookandfeel")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(theme) is not kcm_lookandfeel")
        if (!tools.launcher.settingsModuleSupported("kcm_lookandfeel"))
            probe.fail("KdeToolLauncher does not allow kcm_lookandfeel")
        if (tools.settingsModuleId("network") !== "kcm_networkmanagement")
            probe.fail("Wi-Fi does not map to kcm_networkmanagement")
        if (tools.settingsModuleId("bluetooth") !== "kcm_bluetooth")
            probe.fail("Bluetooth does not map to kcm_bluetooth")
        if (!tools.launcher.settingsModuleSupported("kcm_networkmanagement"))
            probe.fail("KdeToolLauncher does not allow kcm_networkmanagement")
        if (!tools.launcher.settingsModuleSupported("kcm_bluetooth"))
            probe.fail("KdeToolLauncher does not allow kcm_bluetooth")
        if (tools.settingsModuleId("energy") !== "kcm_powerdevilprofilesconfig")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(energy) is not kcm_powerdevilprofilesconfig")
        if (!tools.launcher.settingsModuleSupported("kcm_powerdevilprofilesconfig"))
            probe.fail("KdeToolLauncher does not allow kcm_powerdevilprofilesconfig")
        if (tools.settingsModuleId("about") !== "kcm_about-distro")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(about) is not the About KCM")
        if (!tools.launcher.settingsModuleSupported("kcm_about-distro"))
            probe.fail("KdeToolLauncher does not allow kcm_about-distro")
        probe.checkMethods(keyboardLayout, "PunchiKeyboardLayoutAdapter",
            ["refresh", "setLayout", "switchToNextLayout", "switchToPreviousLayout"])
        probe.checkProperties(keyboardLayout, "PunchiKeyboardLayoutAdapter",
            ["active", "available", "layouts", "layoutCount", "currentIndex",
             "currentShortName", "currentDisplayName", "currentLongName"])
        probe.checkMethods(keyboardLayoutService, "PunchiKeyboardLayoutService",
            ["refresh", "setLayout", "switchToNextLayout", "switchToPreviousLayout"])
        probe.checkProperties(keyboardLayoutService, "PunchiKeyboardLayoutService",
            ["available", "layouts", "layoutCount", "hasMultipleLayouts", "currentIndex",
             "currentShortName", "currentDisplayName", "currentLongName"])
        if (tools.settingsModuleId("desktops") !== "kcm_kwin_virtualdesktops")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(desktops) is not kcm_kwin_virtualdesktops")
        if (!tools.launcher.settingsModuleSupported("kcm_kwin_virtualdesktops"))
            probe.fail("KdeToolLauncher does not allow kcm_kwin_virtualdesktops")
        probe.checkMethods(kdeConnect, "PunchiKdeConnectAdapter",
            ["refresh", "pingDevice", "ringDevice", "browseDevice"])
        probe.checkProperties(kdeConnect, "PunchiKdeConnectAdapter",
            ["active", "available", "devices", "deviceCount", "reachableCount", "statusText"])
        probe.checkMethods(kdeConnectService, "PunchiKdeConnectService",
            ["refresh", "pingDevice", "ringDevice", "browseDevice"])
        probe.checkProperties(kdeConnectService, "PunchiKdeConnectService",
            ["available", "devices", "deviceCount", "reachableCount", "statusText"])
        probe.checkMethods(plasmaVault, "PunchiPlasmaVaultAdapter",
            ["refresh", "openVault", "closeVault", "forceCloseVault",
             "openVaultInFileManager", "configureVault", "requestNewVault",
             "requestImportVault", "closeAllVaults"])
        probe.checkProperties(plasmaVault, "PunchiPlasmaVaultAdapter",
            ["active", "available", "vaults", "vaultCount", "openCount",
             "hasOpenVaults", "statusText"])
        probe.checkMethods(plasmaVaultService, "PunchiPlasmaVaultService",
            ["refresh", "openVault", "closeVault", "forceCloseVault",
             "openVaultInFileManager", "configureVault", "requestNewVault",
             "requestImportVault", "closeAllVaults"])
        probe.checkProperties(plasmaVaultService, "PunchiPlasmaVaultService",
            ["available", "vaults", "vaultCount", "openCount",
             "hasOpenVaults", "statusText"])
        probe.checkProperties(cameraMonitor, "PunchiCameraMonitorAdapter",
            ["active", "available", "hasCameras", "inUse", "cameraCount",
             "activeCameraCount", "cameras", "activeApps", "statusText"])
        probe.checkProperties(cameraMonitorService, "PunchiCameraMonitorService",
            ["available", "hasCameras", "inUse", "cameraCount",
             "activeCameraCount", "cameras", "activeApps", "statusText"])
        probe.checkProperties(printerAdapter, "PunchiPrinterAdapter",
            ["active", "detailActive", "available", "hasPrinters", "printing",
             "hasError", "printerCount", "activeJobCount", "queueAppAvailable",
             "settingsAvailable", "printers", "jobs", "statusText", "lastError"])
        probe.checkProperties(printerService, "PunchiPrinterService",
            ["available", "hasPrinters", "printing", "hasError", "printerCount",
             "activeJobCount", "queueAppAvailable", "settingsAvailable",
             "printers", "jobs", "statusText", "lastError"])
        probe.checkProperties(keyLocksAdapter, "PunchiKeyboardLocksAdapter",
            ["active", "available", "capsLock", "numLock", "anyLockOn",
             "badgeText", "statusText", "inputMethodName",
             "inputMethodConfigAvailable", "accessibilitySettingsAvailable",
             "keyboardSettingsAvailable"])
        probe.checkProperties(keyLocksService, "PunchiKeyboardLocksService",
            ["available", "capsLock", "numLock", "anyLockOn",
             "badgeText", "statusText", "inputMethodName",
             "inputMethodConfigAvailable", "accessibilitySettingsAvailable",
             "keyboardSettingsAvailable"])
        if (typeof tools.launchKdeConnect !== "function")
            probe.fail("PunchiKdeToolAdapter does not expose launchKdeConnect")
        if (tools.settingsModuleId("keyboard") !== "kcm_keyboard")
            probe.fail("PunchiKdeToolAdapter.settingsModuleId(keyboard) is not kcm_keyboard")
        if (!tools.launcher.settingsModuleSupported("kcm_keyboard"))
            probe.fail("KdeToolLauncher does not allow kcm_keyboard")
        if (tools.launcher.settingsModuleSupported("not-a-real-module"))
            probe.fail("KdeToolLauncher accepted an unknown module")
        probe.checkMethods(sessionAdapter, "PunchiSessionManagementAdapter",
            ["suspend", "lock", "requestReboot", "requestShutdown", "requestLogout"])
        probe.checkProperties(sessionAdapter, "PunchiSessionManagementAdapter",
            ["ready", "canSuspend", "canLock", "canReboot", "canShutdown", "canLogout"])
        probe.checkMethods(tilingEditor, "KWinTilingEditor", ["open", "refresh"])
        probe.checkProperties(tilingEditor, "KWinTilingEditor",
            ["available", "availabilityKnown", "shortcutText"])
        probe.checkMethods(sessionActions, "PunchiSessionActionService", ["canRequest", "request"])
        probe.checkProperties(sessionActions, "PunchiSessionActionService",
            ["ready", "canSuspend", "canLock", "canReboot", "canShutdown", "canLogout"])
        if (probe.failures === 0) {
            console.warn("PUNCHI_ADAPTER_CONTRACT_OK")
            Qt.quit()
        } else {
            Qt.quit()
        }
    })
}
''')
        env = os.environ.copy()
        env.pop('QT_QUICK_CONTROLS_STYLE', None)
        env.pop('WAYLAND_DISPLAY', None)
        env['QT_NO_XDG_DESKTOP_PORTAL'] = '1'
        # Discover is optional. Check native action resolution against a
        # desktop entry owned by the probe on every test machine.
        data_home = config / 'data'
        applications = data_home / 'applications'
        applications.mkdir(parents=True)
        (applications / 'org.kde.discover.desktop').write_text(
            '[Desktop Entry]\nType=Application\nName=Discover fixture\n'
            'Exec=true\nActions=Updates;\n'
            '[Desktop Action Updates]\nName=Updates fixture\nExec=true\n')
        env['XDG_DATA_HOME'] = str(data_home)
        subprocess.run(['kbuildsycoca6', '--noincremental'], env=env,
                       capture_output=True, check=True, timeout=10)
        # The private session bus has no NetworkManager or BlueZ. Quickshell's
        # providers log that absence while the probe only checks adapter members;
        # keep those categories quiet so a real contract error still fails.
        env['QT_LOGGING_RULES'] = ('quickshell.network=false;'
                                   'quickshell.dbus.objectmanager=false')
        result = subprocess.run(['qs', '-p', str(config / 'shell.qml'), '--no-duplicate',
                                 '--no-color'],
                                env=env, capture_output=True, text=True, timeout=12)
        output = result.stdout + result.stderr
        print(output, end='')
        assert result.returncode == 0
        assert 'PUNCHI_ADAPTER_CONTRACT_OK' in output
        assert 'PUNCHI_ADAPTER_CONTRACT_FAILED' not in output
        # Quickshell uses KDE's workspace library for session management. A
        # container has no logind/systemd session backend, so libkworkspace logs
        # this single setup line at startup. It comes from the environment, not
        # from an adapter under test, and a real Plasma session does not emit it;
        # every other WARN or ERROR still fails the probe.
        session_backend_setup = 'Could not load a session backend.'
        unexpected = '\n'.join(line for line in output.splitlines()
                               if 'PUNCHI_ADAPTER_CONTRACT_OK' not in line
                               and session_backend_setup not in line)
        assert not any(marker in unexpected for marker in ('WARN', 'Warning:', 'ERROR', 'Error:'))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
