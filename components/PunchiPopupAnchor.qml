// SPDX-License-Identifier: GPL-3.0-or-later
// One popup anchor per surface: it captures the launcher the popup was opened from
// and follows the rendered icon while the magnification moves it. The dock contexts,
// the folder container and the recent container share it.
pragma ComponentBehavior: Bound
import QtQuick

QtObject {
    id: root
    property Item sourceItem: null
    property bool followRenderedIcon: false
    property string itemName: ""
    property rect capturedGeometry: Qt.rect(0, 0, 1, 1)
    readonly property rect anchorGeometry: followRenderedIcon && sourceItem
        ? renderedItemGeometry(sourceItem) : capturedGeometry
    function renderedItemGeometry(item: var): rect {
        if (!item || !item.Window.contentItem) return capturedGeometry
        if (item.iconTopCenter === undefined || item.iconSize === undefined) return capturedGeometry
        const dockView = item.parent
        // Capture the geometry and the notifying translation before mapToItem,
        // which does not register these binding dependencies itself.
        const { x, y, width, height, scale, sceneTranslation } = dockView
        const top = dockView.mapToItem(item.Window.contentItem, item.iconTopCenter.x, item.iconTopCenter.y)
        const size = item.iconSize * item.visualIconScale
        return Qt.rect(top.x - size / 2, top.y, size, size)
    }
    function captureItem(item: var, title: string): bool {
        if (!item || !item.Window.contentItem) return false
        sourceItem = item
        itemName = title
        if (item.iconTopCenter !== undefined && item.iconSize !== undefined) {
            const top = item.parent.mapToItem(item.Window.contentItem, item.iconTopCenter.x, item.iconTopCenter.y)
            const size = item.iconSize * item.visualIconScale
            capturedGeometry = Qt.rect(top.x - size / 2, top.y, size, size)
        } else {
            capturedGeometry = item.mapToItem(item.Window.contentItem, Qt.rect(0, 0, item.width, item.height))
        }
        return true
    }
    function capturePoint(item: Item, position: point): bool {
        if (!item || !item.Window.contentItem) return false
        sourceItem = item
        itemName = ""
        const point = item.mapToItem(item.Window.contentItem, position.x, position.y)
        capturedGeometry = Qt.rect(point.x, point.y, 1, 1)
        return true
    }
}
