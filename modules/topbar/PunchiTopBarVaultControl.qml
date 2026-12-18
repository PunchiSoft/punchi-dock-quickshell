// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Plasma Vault balloon: lists configured encrypted vaults with live lock state,
// delegates unlock/lock/configure/create/import dialogs to kded6's native
// org.kde.plasmavault service, and opens unlocked vaults in Dolphin.
ColumnLayout {
    id: root
    property var control: null
    property bool reducedMotion: false
    objectName: "topBarVaultControl"
    spacing: Kirigami.Units.smallSpacing
    signal actionDispatched()

    readonly property bool available: !!(root.control && root.control.available)
    readonly property var vaults: root.control && Array.isArray(root.control.vaults)
        ? root.control.vaults : []
    readonly property bool hasOpenVaults: !!(root.control && root.control.hasOpenVaults)

    function focusFirst(): void {
        if (newVaultButton.enabled) newVaultButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: root.hasOpenVaults ? "folder-unlocked-symbolic" : "plasmavault-symbolic"
            fallback: "plasmavault"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: root.hasOpenVaults ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            text: qsTr("Plasma Vault")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        ToolButton {
            id: lockAllButton
            objectName: "topBarVaultLockAll"
            PunchiPointerCursor {}
            visible: root.available && root.hasOpenVaults
            icon.name: "folder-locked-symbolic"
            Accessible.name: qsTr("Lock all vaults")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Lock all open vaults")
            onClicked: {
                if (root.control && root.control.closeAllVaults())
                    root.actionDispatched()
            }
        }

        ToolButton {
            id: importVaultButton
            objectName: "topBarVaultImport"
            PunchiPointerCursor {}
            enabled: root.available
            icon.name: "document-import"
            Accessible.name: qsTr("Import existing vault")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Import existing vault…")
            onClicked: {
                if (root.control && root.control.requestImportVault())
                    root.actionDispatched()
            }
        }

        ToolButton {
            id: newVaultButton
            objectName: "topBarVaultCreate"
            PunchiPointerCursor {}
            enabled: root.available
            icon.name: "list-add"
            Accessible.name: qsTr("Create new vault")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Create new vault…")
            onClicked: {
                if (root.control && root.control.requestNewVault())
                    root.actionDispatched()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Label {
        objectName: "topBarVaultEmpty"
        visible: !root.available || root.vaults.length === 0
        Layout.fillWidth: true
        text: root.available
            ? qsTr("No encrypted vaults yet. Use + to create a new Plasma Vault or import an existing one.")
            : qsTr("Plasma Vault service is unavailable.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available && root.vaults.length > 0

        Repeater {
            id: vaultRepeater
            model: root.vaults
            delegate: PunchiVaultRow {}
        }
    }

    component PunchiVaultRow: Rectangle {
        id: vaultCard
        required property var modelData
        required property int index
        readonly property string devicePath: modelData && modelData.device ? String(modelData.device) : ""
        readonly property string vaultName: modelData && modelData.name ? String(modelData.name) : devicePath
        readonly property bool isOpened: !!(modelData && modelData.isOpened)
        readonly property bool isBusy: !!(modelData && modelData.isBusy)
        readonly property bool isError: !!(modelData && modelData.isError)
        readonly property bool isDeviceMissing: !!(modelData && modelData.isDeviceMissing)
        readonly property string statusText: modelData && modelData.statusText ? String(modelData.statusText) : ""
        readonly property string messageText: modelData && modelData.message ? String(modelData.message) : ""
        readonly property string subtitleText: messageText.length > 0 && (isError || isDeviceMissing)
            ? statusText + " · " + messageText : statusText

        objectName: "topBarVaultRow-" + vaultCard.index
        Layout.fillWidth: true
        implicitHeight: rowContent.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, vaultCard.isOpened ? 0.08 : 0.04)
        border.width: 1
        border.color: vaultCard.isError || vaultCard.isDeviceMissing
            ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.45)
            : (vaultCard.isOpened
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
                : Qt.alpha(Kirigami.Theme.textColor, 0.1))

        RowLayout {
            id: rowContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.mediumSpacing
            anchors.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: vaultCard.isError || vaultCard.isDeviceMissing
                    ? "plasmavault_error"
                    : (vaultCard.isOpened ? "folder-unlocked-symbolic" : "folder-locked-symbolic")
                fallback: "plasmavault"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                isMask: !(vaultCard.isError || vaultCard.isDeviceMissing)
                color: vaultCard.isOpened ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                Accessible.ignored: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: vaultCard.vaultName
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Label {
                    Layout.fillWidth: true
                    text: vaultCard.subtitleText
                    font: Kirigami.Theme.smallFont
                    color: vaultCard.isError || vaultCard.isDeviceMissing
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            ToolButton {
                objectName: "topBarVaultBrowse-" + vaultCard.index
                PunchiPointerCursor {}
                visible: vaultCard.isOpened
                icon.name: "document-open-folder"
                Accessible.name: qsTr("Open %1 in file manager").arg(vaultCard.vaultName)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Open in file manager")
                onClicked: {
                    if (root.control && root.control.openVaultInFileManager(vaultCard.devicePath))
                        root.actionDispatched()
                }
            }

            ToolButton {
                objectName: "topBarVaultToggle-" + vaultCard.index
                PunchiPointerCursor {}
                enabled: !vaultCard.isBusy && !vaultCard.isDeviceMissing
                icon.name: vaultCard.isOpened ? "folder-locked-symbolic" : "folder-unlocked-symbolic"
                Accessible.name: vaultCard.isOpened
                    ? qsTr("Lock %1").arg(vaultCard.vaultName)
                    : qsTr("Unlock %1").arg(vaultCard.vaultName)
                ToolTip.visible: hovered
                ToolTip.text: vaultCard.isOpened ? qsTr("Lock vault") : qsTr("Unlock vault")
                onClicked: {
                    if (!root.control) return
                    const ok = vaultCard.isOpened
                        ? root.control.closeVault(vaultCard.devicePath)
                        : root.control.openVault(vaultCard.devicePath)
                    if (ok) root.actionDispatched()
                }
            }

            ToolButton {
                objectName: "topBarVaultConfigure-" + vaultCard.index
                PunchiPointerCursor {}
                enabled: !vaultCard.isBusy
                icon.name: "configure"
                Accessible.name: qsTr("Configure %1").arg(vaultCard.vaultName)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Configure vault…")
                onClicked: {
                    if (root.control && root.control.configureVault(vaultCard.devicePath))
                        root.actionDispatched()
                }
            }
        }
    }
}
