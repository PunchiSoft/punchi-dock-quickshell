# KDE adapters

QML types that reach KDE Frameworks, KWin and Plasma services for the dock. Each one
owns a capability contract and reports its unsupported case instead of faking it.

## QML adapters

| Type | Capability |
| --- | --- |
| `PunchiApplicationCatalogAdapter` | desktop-entry catalog and launch dispatch |
| `PunchiApplicationMediaAdapter` | Plasma MPRIS model behind `PunchiApplicationMediaService` |
| `PunchiApplicationSearchAdapter` | search across installed desktop entries |
| `PunchiAudioAdapter` | PipeWire default sink, volume, mute and device list |
| `PunchiBluetoothAdapter` | BlueZ adapters, devices, pairing and power |
| `PunchiBrightnessAdapter` | PowerDevil display brightness |
| `PunchiDecorationButtonProvider` | window-decoration button paths and sizes |
| `PunchiDesktopApplicationAdapter` | launch an application through KService and activation |
| `PunchiDistributionInfo` | distribution name and logo |
| `PunchiEnergyAdapter` | read-only PowerDevil and UPower energy, battery and profile state |
| `PunchiFilePlacesAdapter` | KIO places for the container surfaces |
| `PunchiIconThemeAdapter` | KDE icon theme lookup and refresh |
| `PunchiKdeToolAdapter` | KRunner and KDE settings module dispatch |
| `PunchiMotionPreferences` | Kirigami animation durations |
| `PunchiMprisAdapter` | the shared MPRIS player model |
| `PunchiNetworkAdapter` | NetworkManager connectivity and Wi-Fi state |
| `PunchiNotificationStateAdapter` | Plasma Do Not Disturb inhibition state |
| `PunchiRecentApplicationsAdapter`, `PunchiRecentApplicationsSelection` | KDE recent-application history and its selection model |
| `PunchiRecentDocumentsAdapter` | recent documents through KDE history |
| `PunchiSessionManagementAdapter` | KDE session actions and confirmation |
| `PunchiStorageAdapter` | UDisks2 safe-removal state |
| `PunchiUserProfile` | the account name and avatar |

## Native types

`native/` holds the C++ types registered into the `Punchi.Kde` QML module, grouped by
domain. Cross-group includes resolve through the group include path that `CMakeLists.txt`
sets, so no header reaches another group with a `../` chain.

| Group | Types |
| --- | --- |
| `applications/` | `PunchiApplicationCatalog`, `DockApplicationsModel`, `DockItemCatalog`, `PunchiRecentApplicationsAdapter`, `RecentApplicationsModel`, `DesktopEntry`, `DesktopLauncher`, `PunchiRunningApplications` |
| `windows/` | `WindowActivation`, `WindowVisibilityState`, `ScreenInfo`, `KWinMinimizeEffect`, `KWinTilingEditor`, `AutoHideEdge` |
| `files/` | `FilePlaces`, `FolderContents`, `RecentDocuments`, `TrashState`, `FileDragSource` |
| `appearance/` | `IconThemeCatalog`, `IconThemeRefresh`, `PopupBlurController`, `DecorationButtonProvider` |
| `brightness/` | `ScreenBrightnessControl`, `KeyboardBrightnessControl`, `NightLightControl` |
| `calendar/` | `HolidayProvider` |
| `desktop/` | `KdeToolLauncher`, `CameraMonitorControl`, `ClipboardControl`, `KdeConnectControl`, `KeyboardLayoutControl`, `KeyboardLocksControl`, `NetworkRadioControl`, `PlasmaVaultControl`, `PrinterControl`, `RuntimeMemoryControl`, `ThemeModeControl`, `WifiConnector` |
| `media/` | `AudioMixerControl`, `AudioSpectrumControl`, `PipeWireAudioBackend`, `SpectrumAnalyzer` |
| `notifications/` | `NotificationStateControl`, `NotificationFallbackServer`, `NotificationHistoryLauncher` |
| `power/` | `EnergyControl`, `EnergyParser`, `InhibitionLease` |
| `profile/` | `ProfileFile`, `TranslationController`, `DistributionInfo` |
| `shortcuts/` | `MenuShortcutController`, `GlobalShortcutHints` |
| `storage/` | `StorageControl`, `StorageParser` |
| `telemetry/` | `SystemTelemetryControl`, `TelemetryParser` |
| `tray/` | `SystemTrayHostControl`, `SystemTrayMenu`, `TrayParser` |
| `updates/` | `UpdateState` |
| `weather/` | `WeatherClient`, `WeatherParser` |

## Other

- `protocols/`: Wayland protocol XML scanned into headers at build time.
- `window-state/`: the standalone `punchi-window-state` process, its registration and
  the window models it publishes. `activationdecision.h` holds the free functions that
  decide an activation (`supportsWindowActivation`, `applicationWindow`,
  `activateWindowRequest`), which the backend and its tests share; the `WindowActivation`
  QML type lives in `native/windows/`, and no two headers share a name.
