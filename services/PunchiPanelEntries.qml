// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../config/PunchiPanelItems.js" as PanelItems

// Bounded presentation catalogue, not a copy of any provider's device rows.
QtObject {
    id: root
    property var controls: null
    property var modes: ({})
    property bool showAll: false
    property bool mediaInControlCenter: false
    readonly property var network: controls ? controls.network : null
    readonly property var bluetooth: controls ? controls.bluetooth : null
    readonly property var audio: controls ? controls.audio : null
    readonly property var brightness: controls ? controls.brightness : null
    readonly property var keyboardBrightness: controls && controls.keyboardBrightness ? controls.keyboardBrightness : null
    readonly property var nightLight: controls && controls.nightLight ? controls.nightLight : null
    readonly property var media: controls ? controls.media : null
    readonly property var storage: controls ? controls.storage : null
    readonly property var clipboard: controls && controls.clipboard ? controls.clipboard : null
    readonly property var keyboardLayout: controls && controls.keyboardLayout ? controls.keyboardLayout : null
    readonly property var kdeConnect: controls && controls.kdeConnect ? controls.kdeConnect : null
    readonly property var plasmaVault: controls && controls.plasmaVault ? controls.plasmaVault : null
    readonly property var camera: controls && controls.camera ? controls.camera : null
    readonly property var printers: controls && controls.printers ? controls.printers : null
    readonly property var keyLocks: controls && controls.keyLocks ? controls.keyLocks : null
    readonly property var energy: controls && controls.energy ? controls.energy : null
    readonly property var desktopPeek: controls && controls.desktopPeek ? controls.desktopPeek : null
    readonly property var entries: [
        {id: "wifi", text: qsTr("Wi-Fi"), icon: network ? network.iconName : "network-wireless-disconnected",
            relevant: !!(network && network.devicePresent), status: network ? network.statusText : ""},
        {id: "bluetooth", text: qsTr("Bluetooth"), icon: bluetooth ? bluetooth.iconName : "network-bluetooth-inactive",
            relevant: !!(bluetooth && bluetooth.available && bluetooth.powered && !bluetooth.blocked), status: bluetooth ? bluetooth.statusText : ""},
        {id: "brightness", text: qsTr("Brightness and Color"),
            icon: nightLight && nightLight.running ? "redshift-status-on-symbolic" : "brightness-high",
            relevant: !!(brightness && brightness.hasControl)
                || !!(keyboardBrightness && keyboardBrightness.available)
                || !!(nightLight && nightLight.available),
            status: brightness ? brightness.label : ""},
        {id: "volume", text: qsTr("Volume"), icon: audio ? audio.iconName : "audio-volume-muted",
            relevant: !!(audio && audio.ready), status: audio ? audio.description : ""},
        {id: "media", text: qsTr("Media"), icon: media ? media.iconName : "media-playback-stopped",
            relevant: !root.mediaInControlCenter
                && !!(media && media.available && media.playbackStatus !== "stopped"), status: media ? media.title : ""},
        {id: "storage", text: qsTr("Removable storage"), icon: "device-notifier",
            relevant: !!(storage && (storage.devices.length > 0 || storage.lastOperation.length > 0)),
            status: !storage || !storage.devices || storage.devices.length === 0 ? ""
                : (storage.devices.length === 1
                    ? String(storage.devices[0].name || "")
                    : qsTr("%n device(s)", "", storage.devices.length))},
        {id: "energy", text: energy && energy.hasBatteries ? qsTr("Power and battery") : qsTr("Power Management"),
            icon: energy ? energy.iconName : "speedometer", available: !!(energy && energy.trayAvailable),
            status: energy ? energy.statusText : ""},
        {id: "clipboard", text: qsTr("Clipboard"), icon: "klipper-symbolic",
            relevant: !!(clipboard && clipboard.available), enabled: !!(clipboard && clipboard.available), status: ""},
        {id: "keyboard", text: qsTr("Keyboard layout"), icon: "input-keyboard",
            relevant: !!(keyboardLayout && keyboardLayout.available && keyboardLayout.layoutCount > 1),
            enabled: !!(keyboardLayout && keyboardLayout.available),
            status: keyboardLayout ? keyboardLayout.currentLongName : "",
            badge: keyboardLayout ? keyboardLayout.currentDisplayName : ""},
        {id: "keylocks", text: qsTr("Keyboard locks & input"),
            icon: keyLocks && keyLocks.capsLock ? "input-caps-on" : "input-keyboard",
            relevant: false,
            enabled: true,
            status: keyLocks ? keyLocks.statusText : ""},
        {id: "kdeconnect", text: qsTr("KDE Connect"), icon: "kdeconnect",
            relevant: !!(kdeConnect && kdeConnect.available && kdeConnect.reachableCount > 0),
            enabled: !!(kdeConnect && kdeConnect.available),
            status: kdeConnect ? kdeConnect.statusText : ""},
        {id: "vault", text: qsTr("Plasma Vault"),
            icon: plasmaVault && plasmaVault.hasOpenVaults ? "folder-unlocked" : "plasmavault",
            relevant: !!(plasmaVault && plasmaVault.available && plasmaVault.vaultCount > 0),
            enabled: !!(plasmaVault && plasmaVault.available),
            status: plasmaVault ? plasmaVault.statusText : ""},
        {id: "camera", text: qsTr("Camera"),
            icon: camera && camera.inUse ? "camera-on" : "camera-off",
            relevant: !!(camera && camera.available && camera.inUse),
            enabled: !!(camera && camera.available),
            status: camera ? camera.statusText : ""},
        {id: "printers", text: qsTr("Printers"),
            icon: printers && printers.hasError ? "printer-error" : "printer",
            relevant: !!(printers && printers.available && (printers.hasPrinters || printers.activeJobCount > 0)),
            enabled: true,
            status: printers ? printers.statusText : ""},
        {id: "desktopPeek", text: qsTr("Peek at Desktop"), icon: "user-desktop",
            relevant: false, enabled: !!(desktopPeek && desktopPeek.available), status: ""}
    ].map(entry => Object.assign({}, entry, {icon: PanelItems.symbolicIcon(entry.icon)}))
    readonly property var panelEntries: root.entries.filter(
        entry => entry.id !== "desktopPeek" && entry.id !== "energy"
            && PanelItems.inPanel(root.modes, root.showAll, entry.id, entry.relevant))
}
