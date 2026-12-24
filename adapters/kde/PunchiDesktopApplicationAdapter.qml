// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Quickshell
import Punchi.Kde as Native

QtObject {
    id: root
    property alias activationItem: desktopLauncher.activationItem
    signal launchFinished(string desktopId, bool success, string error)
    signal fileOperationFailed(string operation, string error)
    readonly property Native.DesktopLauncher nativeLauncher: Native.DesktopLauncher {
        id: desktopLauncher
        onLaunchFinished: function(desktopId, success, error) {
            root.launchFinished(desktopId, success, error)
        }
        onFileOperationFailed: function(operation, error) {
            root.fileOperationFailed(operation, error)
        }
    }
    // Initialize the asynchronous index before the first user activation.
    readonly property int applicationCount: DesktopEntries.applications.values.length

    function launch(desktopId: string): bool {
        // Exact IDs from the configured model; never evaluate a raw Exec string.
        // KDE owns Exec expansion, terminal handling and startup notification.
        return desktopLauncher.launch(desktopId)
    }
    function actions(desktopId: string): list<var> { return desktopLauncher.actions(desktopId) }
    function launchAction(desktopId: string, actionId: string): bool {
        return desktopLauncher.launchAction(desktopId, actionId)
    }
    function canLaunchNewWindow(desktopId: string): bool { return desktopLauncher.canLaunchNewWindow(desktopId) }
    function canEditApplication(desktopId: string): bool { return desktopLauncher.canEditApplication(desktopId) }
    function editApplication(desktopId: string): bool { return desktopLauncher.editApplication(desktopId) }
    function openTrash(): bool { return desktopLauncher.openTrash() }
    function openDownloads(): bool { return desktopLauncher.openDownloads() }
    function openHome(): bool { return desktopLauncher.openHome() }
    function openFolderLocation(location: url): bool { return desktopLauncher.openFolderLocation(location) }
    function openFolderPath(path: string): bool { return desktopLauncher.openFolderPath(path) }
    function openFolderUrl(contents: var, location: url): bool {
        return desktopLauncher.openFolderUrl(contents, location)
    }
    function openPlace(places: var, resource: string): bool {
        return desktopLauncher.openPlace(places, resource)
    }
    function canOpenUrls(desktopId: string, urls: var): bool { return desktopLauncher.canOpenUrls(desktopId, urls) }
    function openableDesktopIds(desktopIds: var, urls: var): var {
        return desktopLauncher.openableDesktopIds(desktopIds, urls)
    }
    function openUrls(desktopId: string, urls: var): bool { return desktopLauncher.openUrls(desktopId, urls) }
    function canTrashUrls(urls: var): bool { return desktopLauncher.canTrashUrls(urls) }
    function trashUrls(urls: var): bool { return desktopLauncher.trashUrls(urls) }
    function canTransferUrls(urls: var, destination: url): bool {
        return desktopLauncher.canTransferUrls(urls, destination)
    }
    function transferUrls(urls: var, destination: url): bool {
        return desktopLauncher.transferUrls(urls, destination)
    }
    function folderUrl(containerId: string, path: string): url { return desktopLauncher.folderUrl(containerId, path) }
    function openRecent(documents: var, resource: string): bool {
        return desktopLauncher.openRecent(documents, resource)
    }
}
