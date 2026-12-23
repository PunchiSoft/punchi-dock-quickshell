// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../../components"

// Only one detail is mounted; native provider instances are injected and shared.
Flickable {
    id: root
    property string entryId: ""
    property bool showBatteryPercentage: false
    property var controls: null
    property var audioMixer: null
    property bool active: false
    property bool reducedMotion: false
    property real maximumHeight: Kirigami.Units.gridUnit * 24
    signal backRequested()
    signal showBatteryPercentageRequested(bool value)
    signal settingsRequested(string module)
    signal enableFallbackRequested()
    signal bluetoothPairingRequested()
    signal kdeConnectRequested()
    objectName: "topBarEntryContent"
    implicitHeight: root.entryId === "storage"
        ? Math.min(root.maximumHeight, Kirigami.Units.gridUnit * 20, content.implicitHeight)
        : Math.min(root.maximumHeight, content.implicitHeight)
    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: PunchiVerticalScrollBar {
        id: contentScrollBar
        objectName: "topBarEntryScrollBar"
    }
    readonly property var loadedControl: content.item
    function focusFirst(): void {
        if (!root.active || !root.enabled) return
        if (root.loadedControl && typeof root.loadedControl.focusFirst === "function") root.loadedControl.focusFirst()
        else root.forceActiveFocus(Qt.PopupFocusReason)
    }
    Loader {
        id: content
        width: Math.max(0, root.width - contentScrollBar.clearance)
        active: root.active
        sourceComponent: {
            switch (root.entryId) {
            case "wifi": case "bluetooth": return connectivity
            case "volume": return audio
            case "brightness": return brightness
            case "media": return media
            case "storage": return storage
            case "dnd": return dnd
            case "energy": return energy
            case "energyMenu": return energyMenu
            case "keyboard": return keyboard
            case "kdeconnect": return kdeconnect
            case "vault": return vault
            case "camera": return camera
            case "printers": return printers
            case "keylocks": return keylocks
            default: return null
            }
        }
        onLoaded: Qt.callLater(root.focusFirst)
    }
    Component {
        id: connectivity
        PunchiTopBarConnectivityDetail {
            width: content.width
            implicitHeight: Kirigami.Units.gridUnit * 20
            bluetooth: root.entryId === "bluetooth"
            control: root.controls ? (bluetooth ? root.controls.bluetooth : root.controls.network) : null
            reducedMotion: root.reducedMotion
            onBackRequested: root.backRequested()
            onSettingsRequested: root.settingsRequested(bluetooth ? "bluetooth" : "network")
            onBluetoothPairingRequested: root.bluetoothPairingRequested()
        }
    }
    Component {
        id: audio
        PunchiTopBarAudioDetail {
            control: root.audioMixer
            active: root.active
            onBackRequested: root.backRequested()
            onSettingsRequested: root.settingsRequested("audio")
        }
    }
    Component {
        id: brightness
        PunchiTopBarBrightnessDetail {
            brightness: root.controls ? root.controls.brightness : null
            keyboardBrightness: root.controls ? root.controls.keyboardBrightness : null
            nightLight: root.controls ? root.controls.nightLight : null
            reducedMotion: root.reducedMotion
            onBackRequested: root.backRequested()
            onDisplaySettingsRequested: root.settingsRequested("display")
            onSettingsRequested: root.settingsRequested("nightlight")
        }
    }
    Component {
        id: media
        PunchiTopBarMediaControl { control: root.controls ? root.controls.media : null; forceVisible: true; reducedMotion: root.reducedMotion }
    }
    Component {
        id: storage
        PunchiTopBarStorageControl {
            control: root.controls ? root.controls.storage : null
            forceVisible: true
            onSettingsRequested: root.settingsRequested("storage")
        }
    }
    Component {
        id: dnd
        PunchiTopBarDoNotDisturbControl {
            control: root.controls ? root.controls.dnd : null
            onSettingsRequested: root.settingsRequested("notifications")
            onEnableFallbackRequested: root.enableFallbackRequested()
        }
    }
    Component {
        id: energyMenu
        Column {
            width: content.width
            function focusFirst(): void { information.forceActiveFocus(Qt.PopupFocusReason) }
            PunchiPopupActionRow {
                id: information
                objectName: "topBarEnergyInformationAction"
                width: parent.width
                text: qsTr("Show Energy Information…")
                icon.name: "documentinfo"
                motionEnabled: !root.reducedMotion
                onClicked: root.settingsRequested("energyInfo")
            }
            PunchiPopupActionRow {
                objectName: "topBarBatteryPercentageAction"
                width: parent.width
                text: qsTr("Show Battery Percentage When Not Fully Charged")
                icon.name: "format-number-percent"
                motionEnabled: !root.reducedMotion
                visible: !!root.controls?.energy?.hasInternalBatteries
                checkable: true
                checked: root.showBatteryPercentage
                marked: checked
                onClicked: root.showBatteryPercentageRequested(!root.showBatteryPercentage)
            }
            PunchiPopupActionRow {
                objectName: "topBarEnergySettingsAction"
                width: parent.width
                text: qsTr("Configure Power Management…")
                icon.name: "configure"
                motionEnabled: !root.reducedMotion
                onClicked: root.settingsRequested("energy")
            }
        }
    }
    Component {
        id: energy
        PunchiTopBarEnergyControl {
            control: root.controls ? root.controls.energy : null
            onBackRequested: root.backRequested()
            onSettingsRequested: root.settingsRequested("energy")
        }
    }
    Component {
        id: keyboard
        PunchiTopBarKeyboardControl {
            control: root.controls ? root.controls.keyboardLayout : null
            reducedMotion: root.reducedMotion
            onSettingsRequested: root.settingsRequested("keyboard")
            onLayoutSelected: root.backRequested()
        }
    }
    Component {
        id: kdeconnect
        PunchiTopBarKdeConnectControl {
            control: root.controls ? root.controls.kdeConnect : null
            appAvailable: !!(root.controls && root.controls.kdeConnectAppAvailable !== false)
            reducedMotion: root.reducedMotion
            onOpenAppRequested: root.kdeConnectRequested()
            onActionDispatched: root.backRequested()
        }
    }
    Component {
        id: vault
        PunchiTopBarVaultControl {
            control: root.controls ? root.controls.plasmaVault : null
            reducedMotion: root.reducedMotion
            onActionDispatched: root.backRequested()
        }
    }
    Component {
        id: camera
        PunchiTopBarCameraControl {
            control: root.controls ? root.controls.camera : null
            reducedMotion: root.reducedMotion
        }
    }
    Component {
        id: printers
        PunchiTopBarPrintersControl {
            control: root.controls ? root.controls.printers : null
            active: root.active && root.entryId === "printers"
        }
    }
    Component {
        id: keylocks
        PunchiTopBarKeyLocksControl {
            control: root.controls ? root.controls.keyLocks : null
        }
    }
}
