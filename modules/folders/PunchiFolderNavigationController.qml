// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml

QtObject {
    id: root
    required property var contents
    property var opener: null
    property url rootLocation: contents.downloadsUrl
    property string rootTitle: ""
    property string title: rootTitle
    property var history: []
    // Whether activating a directory enters it. When the owner turns this off,
    // the same activation opens the directory in the file manager, so the entry
    // still leads somewhere.
    property bool browseSubfolders: true
    property url selectedUrl: ""
    // Durable multi-selection. It is separate from selectedUrl, which stays the
    // keyboard current row; only the pointer modifiers or the selection menu
    // change this list.
    property var selectedUrls: []
    property string selectionAnchorUrl: ""
    property real scrollPosition: 0
    readonly property int selectionCount: root.selectedUrls.length
    readonly property bool selectionActive: root.selectionCount > 0
    readonly property bool canGoBack: history.length > 0
    readonly property Connections listingWatcher: Connections {
        target: root.contents
        function onEntriesChanged() { root.pruneSelection() }
    }
    readonly property int selectedIndex: {
        contents.revision
        const index = selectedUrl.toString().length ? contents.indexOfUrl(selectedUrl) : -1
        return index >= 0 ? index : contents.count > 0 ? 0 : -1
    }
    signal openDispatched()
    signal operationRejected()
    signal restoreRequested()
    function begin(): void {
        history = []; selectedUrl = ""; selectedUrls = []; selectionAnchorUrl = ""
        scrollPosition = 0; title = rootTitle
        contents.location = rootLocation
        contents.active = true
    }
    function finish(): void { contents.active = false }
    function select(index: int): void {
        const entry = contents.get(index)
        if (!entry.entryUrl) return
        selectedUrl = entry.entryUrl
        // Keyboard focus movement replaces the durable set; a plain activation
        // does too, so a stale batch cannot survive navigation.
        if (root.selectionActive) root.clearSelection()
        root.selectionAnchorUrl = selectedUrl.toString()
    }
    function isSelectedUrl(url): bool {
        return root.selectedUrls.indexOf(String(url)) >= 0
    }
    function focusIndex(index: int): void {
        const entry = root.contents.get(index)
        if (entry.entryUrl) root.selectedUrl = entry.entryUrl
    }
    function isSelectedIndex(index: int): bool {
        const entry = root.contents.get(index)
        return entry.entryUrl ? root.isSelectedUrl(entry.entryUrl) : false
    }
    function clearSelection(): void {
        if (!root.selectionActive) return
        root.selectedUrls = []
        root.selectionAnchorUrl = ""
    }
    function toggleSelected(index: int): void {
        const entry = contents.get(index)
        if (!entry.entryUrl) return
        const url = String(entry.entryUrl)
        const next = root.selectedUrls.slice()
        const position = next.indexOf(url)
        if (position >= 0) next.splice(position, 1)
        else next.push(url)
        root.selectedUrls = next
        root.selectionAnchorUrl = url
        root.selectedUrl = entry.entryUrl
    }
    function extendSelected(index: int): void {
        const entry = contents.get(index)
        if (!entry.entryUrl) return
        const anchor = root.selectionAnchorUrl.length > 0
            ? contents.indexOfUrl(root.selectionAnchorUrl) : root.selectedIndex
        const first = anchor >= 0 ? Math.min(anchor, index) : index
        const last = anchor >= 0 ? Math.max(anchor, index) : index
        const next = root.selectedUrls.slice()
        for (let position = first; position <= last; ++position) {
            const row = contents.get(position)
            if (!row.entryUrl) continue
            const url = String(row.entryUrl)
            if (next.indexOf(url) < 0) next.push(url)
        }
        if (root.selectionAnchorUrl.length === 0 && selectedUrl.toString().length > 0)
            root.selectionAnchorUrl = selectedUrl.toString()
        root.selectedUrls = next
    }
    function selectAll(): void {
        const next = []
        for (let position = 0; position < contents.count; ++position) {
            const row = contents.get(position)
            if (row.entryUrl) next.push(String(row.entryUrl))
        }
        root.selectedUrls = next
        if (next.length > 0 && root.selectionAnchorUrl.length === 0)
            root.selectionAnchorUrl = next[0]
    }
    function pruneSelection(): void {
        if (!root.selectionActive) return
        const present = []
        for (const url of root.selectedUrls) {
            if (contents.indexOfUrl(url) >= 0) present.push(url)
        }
        if (present.length !== root.selectedUrls.length) root.selectedUrls = present
    }
    function activate(index: int): bool {
        const entry = contents.get(index)
        if (!entry.entryUrl) return false
        root.clearSelection()
        if (entry.directory && !root.browseSubfolders) return open(entry.entryUrl)
        if (entry.directory) {
            history = history.concat([{location: contents.location, title,
                selectedUrl: entry.entryUrl, scrollPosition}])
            selectedUrl = ""; scrollPosition = 0; title = entry.entryName
            contents.location = entry.entryUrl
            restoreRequested()
            return true
        }
        return open(entry.entryUrl)
    }
    // Fan rows are a leaf: a directory opens in the file manager instead of
    // replacing the arc with its contents.
    function openEntry(index: int): bool {
        const entry = contents.get(index)
        if (!entry.entryUrl) return false
        return open(entry.entryUrl)
    }
    function back(): void {
        if (!canGoBack) return
        const next = history.slice()
        const previous = next.pop()
        history = next
        title = previous.title; selectedUrl = previous.selectedUrl
        root.clearSelection()
        scrollPosition = previous.scrollPosition
        contents.location = previous.location
        restoreRequested()
    }
    function open(location: url): bool {
        root.clearSelection()
        if (opener && opener.openFolderUrl(contents, location)) { openDispatched(); return true }
        operationRejected()
        return false
    }
    function openLocation(): bool { return open(contents.location) }
    // Local path behind a listing URL, used by the actions that copy or reveal
    // an entry. A remote or malformed location resolves to an empty string, so
    // the caller can disable the action instead of copying nonsense.
    function localPath(location): string {
        const text = String(location || "")
        if (!text.startsWith("file://")) return ""
        try {
            return decodeURIComponent(text.slice(7))
        } catch (error) {
            return ""
        }
    }
}
