// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over KDE Plasma Vault's org.kde.plasmavault D-Bus daemon.
QtObject {
    id: root
    property bool active: false
    readonly property Native.PlasmaVaultControl control: Native.PlasmaVaultControl {
        active: root.active
    }
    readonly property bool available: control.available
    readonly property var vaults: control.vaults
    readonly property int vaultCount: control.vaultCount
    readonly property int openCount: control.openCount
    readonly property bool hasOpenVaults: control.hasOpenVaults
    readonly property string statusText: control.statusText

    function refresh(): void { control.refresh() }
    function openVault(device: string): bool { return control.openVault(device) }
    function closeVault(device: string): bool { return control.closeVault(device) }
    function forceCloseVault(device: string): bool { return control.forceCloseVault(device) }
    function openVaultInFileManager(device: string): bool { return control.openVaultInFileManager(device) }
    function configureVault(device: string): bool { return control.configureVault(device) }
    function requestNewVault(): bool { return control.requestNewVault() }
    function requestImportVault(): bool { return control.requestImportVault() }
    function closeAllVaults(): bool { return control.closeAllVaults() }
}
