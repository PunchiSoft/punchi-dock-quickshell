// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Pointer gesture that takes a listed entry out of its popup. Touch is left out
// because the same movement scrolls the listing.
DragHandler {
    id: root
    signal dragStarted()
    target: null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    grabPermissions: PointerHandler.CanTakeOverFromAnything
    onActiveChanged: if (root.active) root.dragStarted()
}
