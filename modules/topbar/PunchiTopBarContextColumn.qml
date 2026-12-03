// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiControlCenterItems.js" as PunchiControlCenterItems

ColumnLayout {
    id: root
    property var controls: null
    property var itemModes: ({})
    property bool showAll: false
    property bool showUtilities: false
    signal settingsRequested(string module)
    spacing: Kirigami.Units.smallSpacing
    function resetTransientResults(): void { storage.clearTransientResult() }
            PunchiTopBarSection {
                id: mediaSection
                objectName: "topBarMediaSection"
                Layout.fillWidth: true
                visible: PunchiControlCenterItems.visible(root.itemModes, root.showAll, "media", root.controls !== null
                    && root.controls.media !== null && root.controls.media.available === true)
                PunchiTopBarMediaControl {
                    id: media
                    forceVisible: PunchiControlCenterItems.forced(root.itemModes, root.showAll, "media")
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.media : null
                }
            }
            PunchiTopBarSection {
                id: storageSection
                objectName: "topBarStorageSection"
                Layout.fillWidth: true
                visible: PunchiControlCenterItems.visible(root.itemModes, root.showAll, "storage", root.controls !== null
                    && root.controls.storage !== null && (root.controls.storage.devices.length > 0
                        || root.controls.storage.lastOperation.length > 0))
                PunchiTopBarStorageControl {
                    id: storage
                    forceVisible: PunchiControlCenterItems.forced(root.itemModes, root.showAll, "storage")
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.storage : null
                    onSettingsRequested: root.settingsRequested("storage")
                }
            }
    GridLayout {
        objectName: "controlCenterNativeUtilities"
        visible: root.showUtilities
        columns: 1
        Layout.fillWidth: true
        Repeater {
            model: [
                {id: "network", text: qsTr("Network settings")},
                {id: "bluetooth", text: qsTr("Bluetooth settings")},
                {id: "audio", text: qsTr("Audio settings")},
                {id: "notifications", text: qsTr("Notification settings")},
                {id: "storage", text: qsTr("Removable storage settings")}
            ]
            delegate: Button {
                required property var modelData
                text: modelData.text
                Layout.fillWidth: true
                onClicked: root.settingsRequested(modelData.id)
            }
        }
    }
}
