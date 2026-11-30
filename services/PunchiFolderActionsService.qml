// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Coordinates the file actions a folder container offers. The native boundary
// owns the KIO jobs and the Dolphin/Ark delegation; this service exposes one
// stable surface to the view, so tests can inject a recording double.
QtObject {
    id: root
    property var actions: null
    readonly property bool available: root.actions !== null
    readonly property bool dolphinAvailable: root.actions !== null
        && root.actions.dolphinAvailable === true
    readonly property bool arkAvailable: root.actions !== null
        && root.actions.arkAvailable === true
    readonly property bool busy: root.actions !== null && root.actions.busy === true
    readonly property string lastError: root.actions !== null ? String(root.actions.lastError || "") : ""
    signal operationFinished(string operation, bool success, string error)

    readonly property Connections backend: Connections {
        target: root.actions
        function onOperationFinished(operation, success, error) {
            root.operationFinished(operation, success, String(error || ""))
        }
    }

    function openInDolphin(location: url): bool {
        return root.available && root.actions.openInDolphin(location)
    }
    function openInNewDolphinWindow(location: url): bool {
        return root.available && root.actions.openInNewDolphinWindow(location)
    }
    function revealInDolphin(itemUrl: url): bool {
        return root.available && root.actions.revealInDolphin(itemUrl)
    }
    function showProperties(itemUrl: url): bool {
        return root.available && root.actions.showProperties(itemUrl)
    }
    function newFolder(parentUrl: url, name: string): bool {
        return root.available && root.actions.newFolder(parentUrl, name)
    }
    function rename(itemUrl: url, name: string): bool {
        return root.available && root.actions.rename(itemUrl, name)
    }
    function duplicate(itemUrl: url): bool {
        return root.available && root.actions.duplicate(itemUrl)
    }
    function createLink(itemUrl: url): bool {
        return root.available && root.actions.createLink(itemUrl)
    }
    function compress(itemUrl: url): bool {
        return root.available && root.actions.compress(itemUrl)
    }
}
