// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Removable storage of the provider. Unmounted volumes can be mounted directly
// or mounted and opened in KDE's file manager (`inode/directory` via KIO).
// Each mounted volume can be opened or unmounted on its own; "Safe to remove"
// on a drive asks the provider to unmount every volume of that drive,
// including a drive with several partitions, and only reports success when the
// provider confirms the whole request.
ColumnLayout {
    id: root
    property var control: null
    property bool forceVisible: false
    objectName: "topBarStorageControl"
    readonly property var devices: root.control ? root.control.devices : []
    readonly property bool pending: root.control ? root.control.pending === true : false
    readonly property bool available: root.control ? root.control.available === true : false
    // Keep a disconnected result visible even after the provider removed the
    // last device; the card clears it when the popup is opened again.
    visible: root.forceVisible || root.devices.length > 0 || root.outcomeText.length > 0
    signal settingsRequested()
    readonly property string outcomeText: {
        if (!root.control || !root.control.lastOperation) return ""
        if (root.control.lastSuccess) {
            if (root.control.lastOperation === "unmount") return qsTr("Unmounted")
            if (root.control.lastOperation === "mount"
                    || root.control.lastOperation === "mount-open") return qsTr("Mounted")
            if (root.control.lastOperation === "open") return ""
            return qsTr("Safe to remove")
        }
        switch (root.control.lastError) {
        case "busy": return qsTr("Busy")
        case "rejected": return qsTr("Rejected")
        case "disconnected": return qsTr("Disconnected")
        case "timeout": return qsTr("Not confirmed")
        case "protected": return qsTr("Protected volume mounted")
        case "not-mounted": return qsTr("Not mounted")
        case "already-mounted": return qsTr("Already mounted")
        case "open-failed": return qsTr("Could not open folder")
        default: return qsTr("Failed")
        }
    }
    spacing: Kirigami.Units.smallSpacing
    function clearTransientResult(): void {
        if (root.control && !root.pending) root.control.clearResult()
    }
    RowLayout {
        Layout.fillWidth: true
        Label {
            objectName: "topBarStorageTitle"
            Layout.fillWidth: true
            text: qsTr("Removable storage")
            textFormat: Text.PlainText
            font: Kirigami.Theme.defaultFont
            color: Kirigami.Theme.textColor
        }
        ToolButton {
            id: storageSettingsBtn
            objectName: "topBarStorageSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            Accessible.name: qsTr("Removable devices settings")
            PunchiBalloonTooltip {
                objectName: "topBarStorageSettingsTooltip"
                targetItem: storageSettingsBtn
                preferredEdge: "bottom"
                text: qsTr("Removable devices settings")
                visible: storageSettingsBtn.hovered
            }
            onClicked: root.settingsRequested()
        }
        Label {
            objectName: "topBarStorageOutcome"
            visible: root.outcomeText.length > 0
            text: root.outcomeText
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
            color: root.control && root.control.lastSuccess === false
                ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
        }
    }
    Label {
        objectName: "topBarStorageEmpty"
        Layout.fillWidth: true
        visible: root.devices.length === 0 && root.outcomeText.length === 0
        text: root.control && !root.available ? qsTr("Unavailable") : qsTr("No removable storage")
        textFormat: Text.PlainText
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
    }
    Repeater {
        model: root.devices
        delegate: ColumnLayout {
            id: deviceDelegate
            required property var modelData
            objectName: "topBarStorageDevice"
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: "drive-removable-media"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    color: Kirigami.Theme.textColor
                    Accessible.ignored: true
                }
                Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: deviceDelegate.modelData.name
                    textFormat: Text.PlainText
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }
                ToolButton {
                    objectName: "topBarStorageRemove"
                    PunchiPointerCursor {}
                    text: qsTr("Safe to remove")
                    font: Kirigami.Theme.smallFont
                    enabled: !root.pending && root.control !== null
                        && deviceDelegate.modelData.canRemove !== false
                    Accessible.name: qsTr("Safely remove %1").arg(deviceDelegate.modelData.name)
                    onClicked: if (root.control) root.control.removeDrive(deviceDelegate.modelData.id)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing / 2
                Repeater {
                    model: deviceDelegate.modelData.volumes
                    delegate: RowLayout {
                        id: volumeDelegate
                        required property var modelData
                        readonly property bool isMounted: volumeDelegate.modelData.mounted === true
                        readonly property real sizeBytes: Number(volumeDelegate.modelData.size || 0)
                        readonly property string sizeText: sizeBytes > 0
                            ? Qt.locale().formattedDataSize(sizeBytes) : ""
                        readonly property string fsTypeText: volumeDelegate.modelData.fsType
                            ? String(volumeDelegate.modelData.fsType) : ""
                        readonly property string displayLabel: volumeDelegate.modelData.hasLabel === false
                            && sizeText.length > 0
                            ? qsTr("%1 Removable Media").arg(sizeText)
                            : String(volumeDelegate.modelData.label || "")
                        readonly property string metaText: {
                            const parts = []
                            if (fsTypeText.length > 0) parts.push(fsTypeText)
                            if (volumeDelegate.modelData.hasLabel !== false && sizeText.length > 0)
                                parts.push(sizeText)
                            if (isMounted) parts.push(qsTr("Mounted"))
                            return parts.join(" · ")
                        }

                        objectName: "topBarStorageVolume"
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 0
                            Label {
                                objectName: "topBarStorageVolumeLabel"
                                Layout.fillWidth: true
                                text: volumeDelegate.displayLabel
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.textColor
                                elide: Text.ElideRight
                            }
                            Label {
                                objectName: "topBarStorageVolumeMeta"
                                Layout.fillWidth: true
                                visible: volumeDelegate.metaText.length > 0
                                text: volumeDelegate.metaText
                                textFormat: Text.PlainText
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                            }
                        }
                        ToolButton {
                            objectName: "topBarStorageMountAndOpen"
                            PunchiPointerCursor {}
                            icon.name: "folder-open-symbolic"
                            text: qsTr("Mount and open")
                            font: Kirigami.Theme.smallFont
                            visible: !volumeDelegate.isMounted
                            enabled: !root.pending && root.control !== null
                                && typeof root.control.mountAndOpenVolume === "function"
                            Accessible.name: qsTr("Mount and open %1").arg(volumeDelegate.displayLabel)
                            onClicked: if (root.control && typeof root.control.mountAndOpenVolume === "function")
                                root.control.mountAndOpenVolume(volumeDelegate.modelData.path)
                        }
                        ToolButton {
                            id: mountOnlyBtn
                            objectName: "topBarStorageMount"
                            PunchiPointerCursor {}
                            icon.name: "media-mount"
                            visible: !volumeDelegate.isMounted
                            enabled: !root.pending && root.control !== null
                                && typeof root.control.mountVolume === "function"
                            Accessible.name: qsTr("Mount %1").arg(volumeDelegate.displayLabel)
                            PunchiBalloonTooltip {
                                objectName: "topBarStorageMountTooltip"
                                targetItem: mountOnlyBtn
                                text: qsTr("Mount")
                                visible: mountOnlyBtn.hovered
                            }
                            onClicked: if (root.control && typeof root.control.mountVolume === "function")
                                root.control.mountVolume(volumeDelegate.modelData.path)
                        }
                        ToolButton {
                            objectName: "topBarStorageOpen"
                            PunchiPointerCursor {}
                            icon.name: "folder-open-symbolic"
                            text: qsTr("Open")
                            font: Kirigami.Theme.smallFont
                            visible: volumeDelegate.isMounted
                            enabled: !root.pending && root.control !== null
                                && typeof root.control.openVolume === "function"
                            Accessible.name: qsTr("Open %1").arg(volumeDelegate.displayLabel)
                            onClicked: if (root.control && typeof root.control.openVolume === "function")
                                root.control.openVolume(volumeDelegate.modelData.path)
                        }
                        ToolButton {
                            objectName: "topBarStorageUnmount"
                            PunchiPointerCursor {}
                            text: qsTr("Unmount")
                            font: Kirigami.Theme.smallFont
                            enabled: !root.pending && root.control !== null
                            visible: volumeDelegate.isMounted
                            Accessible.name: qsTr("Unmount %1").arg(volumeDelegate.displayLabel)
                            onClicked: if (root.control)
                                root.control.unmountVolume(volumeDelegate.modelData.path)
                        }
                    }
                }
            }
        }
    }
}
