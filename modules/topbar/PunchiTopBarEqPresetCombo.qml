// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import "../../components"

// Keep the style's native popup, delegate, selection and scroll indicator.
ComboBox {
    id: root
    // KDE Union wraps the list in a ScrollView. Basic and Breeze expose it directly.
    readonly property T.ScrollView scroller: popup.contentItem as T.ScrollView
    readonly property ListView list: (scroller ? scroller.contentItem : popup.contentItem) as ListView
    readonly property real popupVerticalPadding: popup.topPadding + popup.bottomPadding
        + (scroller ? scroller.topPadding + scroller.bottomPadding : 0)
    readonly property real rowHeight: list && count > 0 && list.contentHeight > 0
        ? list.contentHeight / count : Math.max(1, implicitHeight)
    readonly property int visibleRows: Math.min(5, count, Math.max(1, Math.floor(
        (Window.height - popupVerticalPadding - Math.max(0, popup.topMargin)
            - Math.max(0, popup.bottomMargin)) / rowHeight)))
    PunchiPointerCursor {}

    Binding {
        target: root.popup
        property: "width"
        value: root.width
        when: root.popup.visible
    }

    Binding {
        target: root.popup
        property: "height"
        value: root.visibleRows * root.rowHeight + root.popupVerticalPadding
        when: root.popup.visible && root.list !== null
    }

    // KDE normally enables wheel scrolling only if the whole window overflows.
    Binding {
        target: root.list
        property: "interactive"
        value: root.count > root.visibleRows
        when: root.popup.visible && root.list !== null
    }
}
