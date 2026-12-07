// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Removable storage of the provider. Unmounted volumes can be mounted directly
// or mounted and opened in KDE's file manager (`inode/directory` via KIO).
// Mounted volumes show live QStorageInfo usage when available and can be
// opened or unmounted independently; "Safe to remove" asks the provider to
// unmount every volume of a drive and confirms the result cleanly.
ColumnLayout {
    id: root
    property var control: null
    property bool forceVisible: false
    property bool showHeader: true
    property string expandedVolumePath: ""
    objectName: "topBarStorageControl"
    readonly property var devices: root.control ? root.control.devices : []
    readonly property var volumeActions: root.control && root.control.volumeActions
        && typeof root.control.volumeActions === "object"
        && typeof root.control.volumeActions.length === "number"
        ? root.control.volumeActions : []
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
            if (root.control.lastOperation === "check") return qsTr("No errors found")
            if (root.control.lastOperation === "open"
                    || root.control.lastOperation === "action") return ""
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
        case "check-errors": return qsTr("Errors found")
        case "action-failed": return qsTr("Could not launch action")
        case "open-failed": return qsTr("Could not open folder")
        default: return qsTr("Failed")
        }
    }
    spacing: Kirigami.Units.smallSpacing
    function clearTransientResult(): void {
        root.expandedVolumePath = ""
        if (root.control && !root.pending) root.control.clearResult()
    }
    RowLayout {
        visible: root.showHeader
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
            objectName: root.showHeader ? "topBarStorageOutcome" : ""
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
        delegate: Rectangle {
            id: deviceDelegate
            required property var modelData
            objectName: "topBarStorageDevice"
            Layout.fillWidth: true
            implicitHeight: deviceColumn.implicitHeight + Kirigami.Units.smallSpacing * 2.5
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

            ColumnLayout {
                id: deviceColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Kirigami.Units.smallSpacing * 1.25
                }
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        objectName: "topBarStorageDriveIcon"
                        source: "drive-removable-media-usb"
                        fallback: "drive-removable-media"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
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
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: deviceDelegate.modelData.volumes
                        delegate: Rectangle {
                            id: volumeDelegate
                            required property var modelData
                            readonly property bool actionsExpanded: root.expandedVolumePath.length > 0
                                && root.expandedVolumePath === String(volumeDelegate.modelData.path || "")
                            readonly property bool isMounted: volumeDelegate.modelData.mounted === true
                            readonly property real sizeBytes: Number(volumeDelegate.modelData.bytesTotal
                                !== undefined ? volumeDelegate.modelData.bytesTotal
                                : (volumeDelegate.modelData.size || 0))
                            readonly property real availBytes: Number(volumeDelegate.modelData.bytesAvailable
                                !== undefined ? volumeDelegate.modelData.bytesAvailable : -1)
                            readonly property bool hasCapacity: volumeDelegate.isMounted
                                && volumeDelegate.sizeBytes > 0 && volumeDelegate.availBytes >= 0
                            readonly property real usedFraction: volumeDelegate.hasCapacity
                                ? Math.max(0, Math.min(1,
                                    (volumeDelegate.sizeBytes - volumeDelegate.availBytes) / volumeDelegate.sizeBytes))
                                : 0
                            readonly property string sizeText: volumeDelegate.sizeBytes > 0
                                ? Qt.locale().formattedDataSize(volumeDelegate.sizeBytes) : ""
                            readonly property string freeText: volumeDelegate.hasCapacity
                                ? qsTr("%1 free").arg(Qt.locale().formattedDataSize(volumeDelegate.availBytes)) : ""
                            readonly property string fsTypeText: volumeDelegate.modelData.fsType
                                ? String(volumeDelegate.modelData.fsType) : ""
                            readonly property string displayLabel: volumeDelegate.modelData.hasLabel === false
                                && volumeDelegate.sizeText.length > 0
                                ? qsTr("%1 Removable Media").arg(volumeDelegate.sizeText)
                                : String(volumeDelegate.modelData.label || "")
                            readonly property string statusSummary: {
                                const parts = []
                                if (volumeDelegate.fsTypeText.length > 0) parts.push(volumeDelegate.fsTypeText)
                                if (volumeDelegate.hasCapacity) {
                                    parts.push(qsTr("%1% used").arg(Math.round(volumeDelegate.usedFraction * 100)))
                                    parts.push(volumeDelegate.freeText)
                                } else if (volumeDelegate.isMounted) {
                                    if (volumeDelegate.sizeText.length > 0) parts.push(volumeDelegate.sizeText)
                                    parts.push(qsTr("Mounted"))
                                } else {
                                    parts.push(qsTr("Unmounted"))
                                    if (volumeDelegate.sizeText.length > 0) parts.push(volumeDelegate.sizeText)
                                }
                                return parts.join(" · ")
                            }

                            objectName: "topBarStorageVolume"
                            Layout.fillWidth: true
                            implicitHeight: volumeColumn.implicitHeight + Kirigami.Units.smallSpacing * 2
                            radius: Math.max(4, Kirigami.Units.cornerRadius - 2)
                            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.45)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

                            ColumnLayout {
                                id: volumeColumn
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: Kirigami.Units.smallSpacing
                                }
                                spacing: Math.max(3, Kirigami.Units.smallSpacing * 0.75)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Kirigami.Units.smallSpacing
                                    Kirigami.Icon {
                                        objectName: "topBarStorageVolumeIcon"
                                        source: "drive-harddisk-symbolic"
                                        fallback: "drive-harddisk"
                                        isMask: true
                                        color: Kirigami.Theme.textColor
                                        implicitWidth: Kirigami.Units.iconSizes.small
                                        implicitHeight: implicitWidth
                                        Layout.alignment: Qt.AlignVCenter
                                        Accessible.ignored: true
                                    }
                                    Label {
                                        objectName: "topBarStorageVolumeLabel"
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: volumeDelegate.displayLabel
                                        textFormat: Text.PlainText
                                        font: Kirigami.Theme.smallFont
                                        color: Kirigami.Theme.textColor
                                        elide: Text.ElideRight
                                    }
                                    Label {
                                        objectName: "topBarStorageVolumeMeta"
                                        Layout.maximumWidth: Math.round(volumeColumn.width * 0.50)
                                        visible: volumeDelegate.statusSummary.length > 0
                                        text: volumeDelegate.statusSummary
                                        textFormat: Text.PlainText
                                        font.family: Kirigami.Theme.smallFont.family
                                        font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                        color: Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    objectName: "topBarStorageCapacityRail"
                                    visible: volumeDelegate.hasCapacity || volumeDelegate.isMounted
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4
                                    radius: 2
                                    color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                                    Rectangle {
                                        objectName: "topBarStorageCapacityFill"
                                        visible: volumeDelegate.hasCapacity
                                        height: parent.height
                                        width: Math.round(parent.width * volumeDelegate.usedFraction)
                                        radius: parent.radius
                                        color: Kirigami.Theme.highlightColor
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Kirigami.Units.smallSpacing
                                    Button {
                                        objectName: "topBarStorageMountAndOpen"
                                        PunchiPointerCursor {}
                                        icon.name: "system-file-manager"
                                        icon.color: "transparent"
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
                                        icon.color: "transparent"
                                        text: qsTr("Mount")
                                        font: Kirigami.Theme.smallFont
                                        visible: !volumeDelegate.isMounted
                                        enabled: !root.pending && root.control !== null
                                            && typeof root.control.mountVolume === "function"
                                        Accessible.name: qsTr("Mount %1").arg(volumeDelegate.displayLabel)
                                        onClicked: if (root.control && typeof root.control.mountVolume === "function")
                                            root.control.mountVolume(volumeDelegate.modelData.path)
                                    }
                                    Button {
                                        objectName: "topBarStorageOpen"
                                        PunchiPointerCursor {}
                                        icon.name: "system-file-manager"
                                        icon.color: "transparent"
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
                                        icon.name: "media-eject"
                                        icon.color: "transparent"
                                        text: qsTr("Unmount")
                                        font: Kirigami.Theme.smallFont
                                        enabled: !root.pending && root.control !== null
                                        visible: volumeDelegate.isMounted
                                        Accessible.name: qsTr("Unmount %1").arg(volumeDelegate.displayLabel)
                                        onClicked: if (root.control)
                                            root.control.unmountVolume(volumeDelegate.modelData.path)
                                    }
                                    Item { Layout.fillWidth: true }
                                    ToolButton {
                                        id: moreActionsBtn
                                        objectName: "topBarStorageMoreActions"
                                        PunchiPointerCursor {}
                                        icon.name: "overflow-menu"
                                        checkable: true
                                        checked: volumeDelegate.actionsExpanded
                                        visible: !volumeDelegate.isMounted || root.volumeActions.length > 0
                                        Accessible.name: volumeDelegate.actionsExpanded
                                            ? qsTr("Hide more actions for %1").arg(volumeDelegate.displayLabel)
                                            : qsTr("More actions for %1").arg(volumeDelegate.displayLabel)
                                        PunchiBalloonTooltip {
                                            objectName: "topBarStorageMoreActionsTooltip"
                                            targetItem: moreActionsBtn
                                            text: qsTr("More actions")
                                            visible: moreActionsBtn.hovered
                                        }
                                        onClicked: {
                                            const path = String(volumeDelegate.modelData.path || "")
                                            root.expandedVolumePath = volumeDelegate.actionsExpanded ? "" : path
                                        }
                                    }
                                }

                                ColumnLayout {
                                    id: actionsDrawer
                                    objectName: "topBarStorageActionsDrawer"
                                    visible: volumeDelegate.actionsExpanded
                                    Layout.fillWidth: true
                                    spacing: 2

                                    MenuSeparator {
                                        Layout.fillWidth: true
                                    }

                                    ItemDelegate {
                                        objectName: "topBarStorageCheckErrors"
                                        PunchiPointerCursor {}
                                        Layout.fillWidth: true
                                        visible: !volumeDelegate.isMounted
                                        enabled: !root.pending && root.control !== null
                                            && typeof root.control.checkVolume === "function"
                                        Accessible.name: qsTr("Check for errors on %1").arg(volumeDelegate.displayLabel)
                                        onClicked: if (root.control && typeof root.control.checkVolume === "function")
                                            root.control.checkVolume(volumeDelegate.modelData.path)
                                        contentItem: RowLayout {
                                            spacing: Kirigami.Units.smallSpacing
                                            Kirigami.Icon {
                                                source: "tools-wizard"
                                                implicitWidth: Kirigami.Units.iconSizes.small
                                                implicitHeight: implicitWidth
                                                Accessible.ignored: true
                                            }
                                            Label {
                                                text: qsTr("Check for errors")
                                                font: Kirigami.Theme.smallFont
                                                color: Kirigami.Theme.textColor
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }

                                    Repeater {
                                        model: root.volumeActions
                                        delegate: ItemDelegate {
                                            id: actionDelegate
                                            required property var modelData
                                            objectName: "topBarStorageAction-" + actionDelegate.modelData.id
                                            PunchiPointerCursor {}
                                            Layout.fillWidth: true
                                            enabled: !root.pending && root.control !== null
                                                && typeof root.control.triggerVolumeAction === "function"
                                            Accessible.name: String(actionDelegate.modelData.label || "")
                                            onClicked: if (root.control && typeof root.control.triggerVolumeAction === "function")
                                                root.control.triggerVolumeAction(volumeDelegate.modelData.path, actionDelegate.modelData.id)
                                            contentItem: RowLayout {
                                                spacing: Kirigami.Units.smallSpacing
                                                Kirigami.Icon {
                                                    source: String(actionDelegate.modelData.iconName || "system-run")
                                                    fallback: "system-run"
                                                    implicitWidth: Kirigami.Units.iconSizes.small
                                                    implicitHeight: implicitWidth
                                                    Accessible.ignored: true
                                                }
                                                Label {
                                                    text: String(actionDelegate.modelData.label || "")
                                                    font: Kirigami.Theme.smallFont
                                                    color: Kirigami.Theme.textColor
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
