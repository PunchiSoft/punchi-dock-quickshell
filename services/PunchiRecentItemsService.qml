// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../adapters/kde"

// Recent files from all applications in the current KDE activity.
QtObject {
    id: root
    readonly property PunchiRecentDocumentsAdapter documents: PunchiRecentDocumentsAdapter {
        acrossApplications: true
    }
    readonly property bool available: root.documents.available
    readonly property int count: root.documents.count
    function refreshAvailability(): void { root.documents.refreshAvailability() }
}
