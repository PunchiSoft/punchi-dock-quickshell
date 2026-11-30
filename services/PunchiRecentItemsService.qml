// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Recent files from all applications in the current KDE activity.
QtObject {
    id: root
    readonly property Native.RecentDocuments documents: Native.RecentDocuments {
        acrossApplications: true
    }
    readonly property bool available: root.documents.available
    readonly property int count: root.documents.count
    function refreshAvailability(): void { root.documents.refreshAvailability() }
}
