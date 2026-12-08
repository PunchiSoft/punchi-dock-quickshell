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
    property var statusEntry: null
    property var controls: null
    property var audioMixer: null
    property bool active: false
    property bool reducedMotion: false
    property real maximumHeight: Kirigami.Units.gridUnit * 24
    signal backRequested()
    signal statusEntryRequested()
    signal settingsRequested(string module)
    signal bluetoothPairingRequested()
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
            case "trayStatus": return status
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
        }
    }
    Component {
        id: status
        Column {
            width: content.width
            spacing: Kirigami.Units.smallSpacing
            function focusFirst(): void { statusButton.forceActiveFocus(Qt.PopupFocusReason) }

            Kirigami.Heading {
                width: parent.width
                level: 4
                text: qsTr("System tray")
            }
            Button {
                id: statusButton
                objectName: "topBarTrayStatusEnergy"
                width: parent.width
                text: root.statusEntry ? root.statusEntry.text : ""
                icon.name: root.statusEntry ? root.statusEntry.icon : ""
                enabled: root.statusEntry && root.statusEntry.available
                Accessible.description: root.statusEntry ? root.statusEntry.status : ""
                onClicked: root.statusEntryRequested()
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
}
