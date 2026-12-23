// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive service facade over KDE Plasma Vault's org.kde.plasmavault adapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var vaults: root.provider
        ? PunchiNativeLists.toArray(root.provider.vaults) : []
    readonly property int vaultCount: root.provider && root.provider.vaultCount !== undefined
        ? Number(root.provider.vaultCount) : root.vaults.length
    readonly property int openCount: root.provider && root.provider.openCount !== undefined
        ? Number(root.provider.openCount) : 0
    readonly property bool hasOpenVaults: !!(root.provider && root.provider.hasOpenVaults)
    readonly property string statusText: root.provider && root.provider.statusText
        ? String(root.provider.statusText) : ""

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function openVault(device: string): bool {
        return !!(root.provider && typeof root.provider.openVault === "function"
            && root.provider.openVault(device))
    }
    function closeVault(device: string): bool {
        return !!(root.provider && typeof root.provider.closeVault === "function"
            && root.provider.closeVault(device))
    }
    function forceCloseVault(device: string): bool {
        return !!(root.provider && typeof root.provider.forceCloseVault === "function"
            && root.provider.forceCloseVault(device))
    }
    function openVaultInFileManager(device: string): bool {
        return !!(root.provider && typeof root.provider.openVaultInFileManager === "function"
            && root.provider.openVaultInFileManager(device))
    }
    function configureVault(device: string): bool {
        return !!(root.provider && typeof root.provider.configureVault === "function"
            && root.provider.configureVault(device))
    }
    function requestNewVault(): bool {
        return !!(root.provider && typeof root.provider.requestNewVault === "function"
            && root.provider.requestNewVault())
    }
    function requestImportVault(): bool {
        return !!(root.provider && typeof root.provider.requestImportVault === "function"
            && root.provider.requestImportVault())
    }
    function closeAllVaults(): bool {
        return !!(root.provider && typeof root.provider.closeAllVaults === "function"
            && root.provider.closeAllVaults())
    }
}
