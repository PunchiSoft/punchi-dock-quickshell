// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// The complementary KDE entry points of the panel: KRunner and the settings
// modules that own configuration Punchi does not implement. Every target is a
// fixed identifier; the native side launches it with an argument list, never
// through a shell.
QtObject {
    id: root
    property bool active: false
    readonly property Native.KdeToolLauncher launcher: Native.KdeToolLauncher {}
    function launchKRunner(): bool { return root.launcher.launchKRunner() }
    function launchBluetoothWizard(): bool { return root.launcher.launchBluetoothWizard() }
    readonly property bool screenCaptureAvailable: root.active && root.launcher.screenCaptureAvailable()
    function launchScreenCapture(recording: bool): bool { return root.launcher.launchScreenCapture(recording) }
    readonly property bool plasmaWeatherAvailable: root.active && root.launcher.plasmaWeatherAvailable()
    function launchPlasmaWeather(): bool { return root.launcher.launchPlasmaWeather() }
    readonly property bool kweatherAvailable: root.active && root.launcher.kweatherAvailable()
    function launchKWeather(): bool { return root.launcher.launchKWeather() }
    readonly property bool displayOsdAvailable: root.active && root.launcher.displayOsdAvailable()
    readonly property bool kdeConnectAvailable: root.active && root.launcher.kdeConnectAvailable()
    readonly property bool desktopCubeAvailable: root.active && root.launcher.kwinEffectEnabled("cube")
    function launchDisplayOsd(): bool { return root.launcher.launchDisplayOsd() }
    function launchKdeConnect(): bool { return root.launcher.launchKdeConnect() }
    function launchDesktopOverview(): bool { return root.launcher.invokeKwinShortcut("Overview") }
    function launchDesktopCube(): bool { return root.launcher.invokeKwinShortcut("Cube") }
    function desktopWallpaperUrl(screenIndex: int, preferDark: bool): string {
        return root.active ? root.launcher.desktopWallpaperUrl(screenIndex, preferDark) : ""
    }
    function openAbout(): bool { return root.launcher.openAbout() }
    function openSystemSettings(): bool { return root.launcher.openSystemSettings() }
    function openSystemMonitor(): bool { return root.launcher.openSystemMonitor() }
    function settingsModuleId(module: string): string {
        switch (module) {
        case "network": return "kcm_networkmanagement"
        case "bluetooth": return "kcm_bluetooth"
        case "audio": return "kcm_pulseaudio"
        case "storage": return "kcm_device_automounter"
        case "notifications": return "kcm_notifications"
        case "energy": return "kcm_powerdevilprofilesconfig"
        case "energyInfo": return "kcm_energyinfo"
        case "clock": return "kcm_clock"
        case "region": return "kcm_regionandlang"
        case "display": return "kcm_kscreen"
        case "nightlight": return "kcm_nightlight"
        case "theme": return "kcm_lookandfeel"
        case "about": return "kcm_about-distro"
        case "desktops": return "kcm_kwin_virtualdesktops"
        case "taskswitcher": return "kcm_kwintabbox"
        case "keyboard": return "kcm_keyboard"
        }
        return ""
    }
    function settingsModuleAvailable(module: string): bool {
        const id = root.settingsModuleId(module)
        return id.length > 0 && root.launcher.settingsModuleAvailable(id)
    }
    function openSettingsModule(module: string): bool {
        const id = root.settingsModuleId(module)
        return id.length > 0 && root.launcher.openSettingsModule(id)
    }
}
