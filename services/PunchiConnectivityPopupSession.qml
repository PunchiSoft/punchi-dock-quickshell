// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// One owner for Wi-Fi scanning across centre and per-entry popup transitions.
QtObject {
    id: root
    property var network: null
    property bool requested: false
    function reconcile(): void {
        if (root.network) root.network.setScanning(root.requested
            && root.network.available && root.network.enabled)
    }
    onRequestedChanged: reconcile()
    onNetworkChanged: reconcile()
    readonly property Connections changes: Connections {
        target: root.network
        function onAvailableChanged() { root.reconcile() }
        function onEnabledChanged() { root.reconcile() }
        function onDevicePresentChanged() { root.reconcile() }
    }
    Component.onDestruction: if (root.network) root.network.setScanning(false)
}
