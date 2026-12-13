// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../adapters/kde"
import "../config/PunchiDockItemIds.js" as PunchiDockItemIds

QtObject {
    id: root
    required property var settings
    required property var catalog
    property string query: ""
    property string selectedAppId: ""
    // Icon chosen in the picker before the item is pinned. It becomes the
    // per-item override when the user accepts, so a discarded edit leaves the
    // dock untouched.
    property string pendingIconName: ""
    readonly property PunchiApplicationSearchAdapter applications: PunchiApplicationSearchAdapter {
        sourceModel: root.catalog
        query: root.query
    }
    readonly property var selectedApplication: {
        if (!catalog || selectedAppId.length === 0) return null
        const revision = catalog.revision
        const app = catalog.application(selectedAppId)
        return app.installed ? app : null
    }
    readonly property string selectedIconName: {
        if (!root.settings) return ""
        const overrides = root.settings.iconOverrides
        if (root.pendingIconName.length > 0) return root.pendingIconName
        if (selectedAppId.length > 0 && root.settings.iconOverride(selectedAppId).length > 0)
            return root.settings.iconOverride(selectedAppId)
        return root.selectedApplication ? String(root.selectedApplication.appIconName) : ""
    }
    readonly property bool canAdd: selectedApplication !== null
        && PunchiDockItemIds.valid(selectedAppId) && settings.pinnedIds.indexOf(selectedAppId) < 0
        && settings.pinnedIds.length < PunchiDockItemIds.maximumPins
    function begin(): void { cancel() }
    function cancel(): void { query = ""; selectedAppId = ""; pendingIconName = "" }
    function search(text: string): void { selectedAppId = ""; pendingIconName = ""; query = text.slice(0, 256) }
    function select(appId: string): void { selectedAppId = appId }
    function chooseIcon(iconName: string): void {
        if (!PunchiDockItemIds.validIconName(iconName)) return
        pendingIconName = iconName
    }
    function accept(): bool {
        if (!canAdd) return false
        if (!settings.addPinnedId(selectedAppId)) return false
        if (pendingIconName.length > 0) settings.setIconOverride(selectedAppId, pendingIconName)
        cancel()
        return true
    }
}
