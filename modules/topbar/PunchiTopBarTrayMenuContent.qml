// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Balloon-hosted DBusMenu content for third-party SNI tray items.
// Renders native separators, disabled rows, Breeze hover/focus bands,
// toggles, shortcuts, and lateral submenus (with narrow-screen drilldown).
ColumnLayout {
    id: root
    objectName: "topBarTrayMenuContent"
    property string targetItemId: ""
    property var menuItems: []
    property int menuSerial: 0
    property real maximumHeight: 0
    property real primaryContentWidth: width
    property real sideWidth: 0
    property real sideGap: Kirigami.Units.smallSpacing
    property real menuInset: 0
    property bool sideOnLeft: false
    property bool motionEnabled: true
    property bool pointerEmphasis: true

    property var drilldownStack: []
    property var activeSubmenuNode: null
    property var pendingHoverSubmenuNode: null
    property int hoveredSubmenuSourceIndex: -1
    property point lastPointerPosition: Qt.point(-1, -1)

    signal itemTriggered(int commandId)
    signal submenuRequested(int menuId)
    signal closeRequested()

    readonly property var currentLevelItems: root.drilldownStack.length > 0
        ? (root.drilldownStack[root.drilldownStack.length - 1].children || [])
        : (root.menuItems || [])
    readonly property bool lateralSubmenu: root.activeSubmenuNode !== null
        && root.sideWidth > 0 && root.drilldownStack.length === 0
    readonly property var submenuItems: root.activeSubmenuNode
        ? (root.activeSubmenuNode.children || []) : []
    readonly property real primaryContentHeight: flick.height
    readonly property rect submenuPanelRect: root.lateralSubmenu
        ? Qt.rect(submenuFlick.x, submenuFlick.y, submenuFlick.width, submenuFlick.height)
        : Qt.rect(0, 0, 0, 0)

    function listHasLeadingVisuals(items): bool {
        if (!items) return false
        for (const entry of items) {
            if (!entry || entry.separator) continue
            if (String(entry.iconSource || "").length > 0) return true
            const tt = String(entry.toggleType || "")
            if (tt === "checkmark" || tt === "radio") return true
        }
        return false
    }

    readonly property bool primaryHasLeading: root.listHasLeadingVisuals(root.currentLevelItems)
    readonly property bool submenuHasLeading: root.listHasLeadingVisuals(root.submenuItems)

    function measureDesiredWidth(items): real {
        let maxRow = Kirigami.Units.gridUnit * 12
        const list = items || []
        const hasLeading = root.listHasLeadingVisuals(list)
        for (const entry of list) {
            if (!entry || entry.separator) continue
            let w = labelMetrics.advanceWidth(String(entry.label || "")) + Kirigami.Units.smallSpacing * 6
            if (hasLeading)
                w += Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
            if (entry.hasSubmenu)
                w += Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
            const sc = String(entry.shortcut || "")
            if (sc.length > 0)
                w += labelMetrics.advanceWidth(sc) + Kirigami.Units.smallSpacing * 3
            maxRow = Math.max(maxRow, w)
        }
        return Math.min(Kirigami.Units.gridUnit * 22, Math.max(Kirigami.Units.gridUnit * 13, maxRow))
    }

    readonly property real desiredPrimaryWidth: root.measureDesiredWidth(root.currentLevelItems)
    readonly property real desiredSideWidth: root.activeSubmenuNode
        ? Math.min(Kirigami.Units.gridUnit * 20, Math.max(Kirigami.Units.gridUnit * 12,
            root.measureDesiredWidth(root.submenuItems)))
        : 0

    FontMetrics { id: labelMetrics; font: Kirigami.Theme.defaultFont }

    Layout.fillWidth: true
    spacing: 0

    function syncActiveSubmenuNodeFromTree(nodes, targetId: int): var {
        if (!nodes) return null
        for (const node of nodes) {
            if (!node) continue
            if (Number(node.id) === targetId) return node
            if (node.children && node.children.length > 0) {
                const found = root.syncActiveSubmenuNodeFromTree(node.children, targetId)
                if (found) return found
            }
        }
        return null
    }

    onMenuSerialChanged: {
        if (root.activeSubmenuNode) {
            const refreshed = root.syncActiveSubmenuNodeFromTree(
                root.menuItems, Number(root.activeSubmenuNode.id))
            if (refreshed) root.activeSubmenuNode = refreshed
        }
        if (root.drilldownStack.length > 0) {
            const nextStack = []
            for (const lvl of root.drilldownStack) {
                const updated = root.syncActiveSubmenuNodeFromTree(root.menuItems, Number(lvl.id))
                if (updated) nextStack.push(updated)
            }
            root.drilldownStack = nextStack
        }
    }

    function resetSubmenus(): void {
        hoverOpenTimer.stop()
        hoverCloseTimer.stop()
        root.pendingHoverSubmenuNode = null
        root.activeSubmenuNode = null
        root.drilldownStack = []
        root.hoveredSubmenuSourceIndex = -1
    }

    function openSubmenuForNode(node, rowIndex: int, viaKeyboard: bool): void {
        if (!node || !node.hasSubmenu) return
        hoverOpenTimer.stop()
        hoverCloseTimer.stop()
        root.submenuRequested(Number(node.id))
        if (root.sideWidth > 0 && root.drilldownStack.length === 0) {
            root.activeSubmenuNode = node
            root.hoveredSubmenuSourceIndex = rowIndex
            if (viaKeyboard) {
                Qt.callLater(function() {
                    if (root.visible && root.lateralSubmenu)
                        root.focusFirstInColumn(submenuRows)
                })
            }
        } else {
            root.activeSubmenuNode = null
            root.drilldownStack = root.drilldownStack.concat([node])
            Qt.callLater(function() {
                if (root.visible && drilldownBack.visible)
                    drilldownBack.forceActiveFocus(Qt.PopupFocusReason)
            })
        }
    }

    function closeSubmenu(restoreFocus: bool): void {
        hoverOpenTimer.stop()
        hoverCloseTimer.stop()
        if (root.drilldownStack.length > 0) {
            const next = root.drilldownStack.slice(0, root.drilldownStack.length - 1)
            root.drilldownStack = next
            if (restoreFocus) Qt.callLater(() => root.focusFirst())
            return
        }
        if (root.activeSubmenuNode !== null) {
            const idx = root.hoveredSubmenuSourceIndex
            root.activeSubmenuNode = null
            root.hoveredSubmenuSourceIndex = -1
            if (restoreFocus) {
                Qt.callLater(function() {
                    if (idx >= 0 && idx < primaryRepeater.count) {
                        const row = primaryRepeater.itemAt(idx)
                        if (row && row.enabled) {
                            row.forceActiveFocus(Qt.PopupFocusReason)
                            return
                        }
                    }
                    root.focusFirst()
                })
            }
        }
    }

    function focusFirstInColumn(col): void {
        if (!col) return
        for (let i = 0; i < col.children.length; ++i) {
            const child = col.children[i]
            if (child && child.visible && child.enabled && child.focusPolicy !== Qt.NoFocus) {
                child.forceActiveFocus(Qt.PopupFocusReason)
                return
            }
        }
    }

    function focusFirst(): void {
        if (root.drilldownStack.length > 0 && drilldownBack.visible) {
            drilldownBack.forceActiveFocus(Qt.PopupFocusReason)
            return
        }
        root.focusFirstInColumn(primaryRows)
    }

    Timer {
        id: hoverOpenTimer
        interval: 160
        repeat: false
        onTriggered: {
            if (root.pendingHoverSubmenuNode && root.sideWidth > 0 && root.drilldownStack.length === 0) {
                root.openSubmenuForNode(root.pendingHoverSubmenuNode, root.hoveredSubmenuSourceIndex, false)
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (!submenuHover.hovered && root.activeSubmenuNode !== null)
                root.closeSubmenu(false)
        }
    }

    HoverHandler {
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x && position.y === root.lastPointerPosition.y)
                return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }

    Keys.onEscapePressed: event => {
        if (root.activeSubmenuNode !== null || root.drilldownStack.length > 0) {
            root.closeSubmenu(true)
            event.accepted = true
        } else {
            root.closeRequested()
            event.accepted = true
        }
    }

    component TrayMenuRow: ItemDelegate {
        id: rowItem
        required property var entryData
        required property int rowIndex
        property bool showLeadingColumn: false
        property bool inSubmenu: false
        readonly property bool isSubmenu: rowItem.entryData.hasSubmenu === true
        readonly property string iconText: String(rowItem.entryData.iconSource || "")
        readonly property bool isBitmapIcon: iconText.startsWith("data:")
            || iconText.startsWith("file:") || iconText.startsWith("/")
        readonly property string toggleType: String(rowItem.entryData.toggleType || "")
        readonly property int toggleState: rowItem.entryData.toggleState !== undefined
            ? Number(rowItem.entryData.toggleState) : -1
        readonly property string shortcutLabel: String(rowItem.entryData.shortcut || "")
        readonly property bool submenuHighlighted: !rowItem.inSubmenu && rowItem.isSubmenu
            && root.activeSubmenuNode !== null
            && Number(root.activeSubmenuNode.id) === Number(rowItem.entryData.id)

        objectName: (rowItem.inSubmenu ? "topBarTraySubmenuRow-" : "topBarTrayMenuRow-")
            + String(rowItem.entryData.id || rowItem.rowIndex)
        Layout.fillWidth: true
        enabled: rowItem.entryData.enabled !== false
        text: String(rowItem.entryData.label || "")
        focusPolicy: enabled ? Qt.StrongFocus : Qt.NoFocus
        activeFocusOnTab: enabled
        hoverEnabled: true
        padding: Kirigami.Units.smallSpacing
        horizontalPadding: Kirigami.Units.smallSpacing * 2
        spacing: Kirigami.Units.smallSpacing * 1.5
        font: Kirigami.Theme.defaultFont
        Accessible.name: rowItem.text
        Accessible.description: rowItem.isSubmenu ? qsTr("Submenu") : rowItem.shortcutLabel
        implicitHeight: Math.max(rowMetrics.height, Kirigami.Units.iconSizes.small)
            + topPadding + bottomPadding

        FontMetrics { id: rowMetrics; font: rowItem.font }

        HoverHandler {
            enabled: rowItem.enabled
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (!hovered || rowItem.inSubmenu) return
                root.pointerEmphasis = true
                if (rowItem.isSubmenu) {
                    hoverCloseTimer.stop()
                    root.pendingHoverSubmenuNode = rowItem.entryData
                    root.hoveredSubmenuSourceIndex = rowItem.rowIndex
                    if (root.sideWidth > 0 && root.drilldownStack.length === 0)
                        hoverOpenTimer.restart()
                } else {
                    hoverOpenTimer.stop()
                    root.pendingHoverSubmenuNode = null
                    if (root.activeSubmenuNode !== null)
                        hoverCloseTimer.restart()
                }
            }
        }

        background: PunchiPopupRowHighlight {
            id: rowHighlight
            anchors.margins: 0
            radius: Kirigami.Units.cornerRadius
            hovered: rowItem.enabled && ((rowItem.hovered && root.pointerEmphasis) || rowItem.submenuHighlighted)
            focused: rowItem.enabled && rowItem.visualFocus && !root.pointerEmphasis
            pressed: rowItem.enabled && rowItem.down
            motionEnabled: root.motionEnabled
        }

        contentItem: RowLayout {
            spacing: rowItem.spacing

            Item {
                visible: rowItem.showLeadingColumn
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(Kirigami.Units.iconSizes.small, Kirigami.Units.iconSizes.small)
                    source: rowItem.isBitmapIcon ? rowItem.iconText : ""
                    visible: rowItem.isBitmapIcon && status === Image.Ready
                    Accessible.ignored: true
                }

                Kirigami.Icon {
                    anchors.fill: parent
                    source: !rowItem.isBitmapIcon && rowItem.iconText.length > 0
                        ? rowItem.iconText
                        : ((rowItem.toggleType === "checkmark" || rowItem.toggleType === "radio")
                            && rowItem.toggleState === 1 ? "dialog-ok" : "")
                    visible: !rowItem.isBitmapIcon && source.length > 0
                    color: !rowItem.enabled ? Kirigami.Theme.disabledTextColor
                        : rowHighlight.marked ? Kirigami.Theme.highlightedTextColor
                        : Kirigami.Theme.textColor
                    Accessible.ignored: true
                }
            }

            Label {
                objectName: "topBarTrayMenuLabel"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: rowItem.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font: rowItem.font
                color: !rowItem.enabled ? Kirigami.Theme.disabledTextColor
                    : rowHighlight.marked ? Kirigami.Theme.highlightedTextColor
                    : Kirigami.Theme.textColor
                Layout.alignment: Qt.AlignVCenter
            }

            Label {
                visible: rowItem.shortcutLabel.length > 0 && !rowItem.isSubmenu
                text: rowItem.shortcutLabel
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: !rowItem.enabled ? Kirigami.Theme.disabledTextColor
                    : rowHighlight.marked ? Kirigami.Theme.highlightedTextColor
                    : Kirigami.Theme.disabledTextColor
                Layout.alignment: Qt.AlignVCenter
            }

            Kirigami.Icon {
                objectName: "topBarTrayMenuSubmenuArrow"
                visible: rowItem.isSubmenu
                source: (!rowItem.inSubmenu && root.lateralSubmenu && root.sideOnLeft)
                    ? "go-previous" : "go-next"
                color: !rowItem.enabled ? Kirigami.Theme.disabledTextColor
                    : rowHighlight.marked ? Kirigami.Theme.highlightedTextColor
                    : Kirigami.Theme.textColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true
            }
        }

        onClicked: {
            if (!rowItem.enabled) return
            if (rowItem.isSubmenu) {
                root.openSubmenuForNode(rowItem.entryData, rowItem.rowIndex, false)
            } else {
                root.itemTriggered(Number(rowItem.entryData.id))
            }
        }

        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        Keys.onRightPressed: event => {
            if (!rowItem.inSubmenu && rowItem.isSubmenu && !root.sideOnLeft) {
                root.openSubmenuForNode(rowItem.entryData, rowItem.rowIndex, true)
                event.accepted = true
            } else if (rowItem.inSubmenu && root.sideOnLeft) {
                root.closeSubmenu(true)
                event.accepted = true
            } else {
                event.accepted = false
            }
        }
        Keys.onLeftPressed: event => {
            if (!rowItem.inSubmenu && rowItem.isSubmenu && root.sideOnLeft) {
                root.openSubmenuForNode(rowItem.entryData, rowItem.rowIndex, true)
                event.accepted = true
            } else if (rowItem.inSubmenu && !root.sideOnLeft) {
                root.closeSubmenu(true)
                event.accepted = true
            } else {
                event.accepted = false
            }
        }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(flick.height,
            submenuFlick.visible ? submenuFlick.y + submenuFlick.height : 0)

        Flickable {
            id: flick
            objectName: "topBarTrayMenuFlickable"
            x: root.lateralSubmenu && root.sideOnLeft ? root.sideWidth + root.sideGap : 0
            width: root.primaryContentWidth
            height: implicitHeight
            implicitHeight: root.maximumHeight > 0
                ? Math.min(primaryRows.implicitHeight, root.maximumHeight)
                : primaryRows.implicitHeight
            contentWidth: width
            contentHeight: primaryRows.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: primaryScroll
            }

            ColumnLayout {
                id: primaryRows
                objectName: "topBarTrayMenuRows"
                width: Math.max(0, flick.width - primaryScroll.clearance)
                spacing: 2

                ItemDelegate {
                    id: drilldownBack
                    objectName: "topBarTrayMenuBack"
                    visible: root.drilldownStack.length > 0
                    Layout.fillWidth: true
                    text: root.drilldownStack.length > 0
                        ? String(root.drilldownStack[root.drilldownStack.length - 1].label || qsTr("Back"))
                        : qsTr("Back")
                    focusPolicy: visible ? Qt.StrongFocus : Qt.NoFocus
                    hoverEnabled: true
                    padding: Kirigami.Units.smallSpacing
                    horizontalPadding: Kirigami.Units.smallSpacing * 2
                    HoverHandler {
                        enabled: drilldownBack.visible
                        cursorShape: Qt.PointingHandCursor
                    }
                    background: PunchiPopupRowHighlight {
                        hovered: drilldownBack.hovered && root.pointerEmphasis
                        focused: drilldownBack.visualFocus && !root.pointerEmphasis
                        pressed: drilldownBack.down
                        motionEnabled: root.motionEnabled
                    }
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Kirigami.Icon {
                            source: "go-previous"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            color: Kirigami.Theme.textColor
                            Accessible.ignored: true
                        }
                        Label {
                            text: drilldownBack.text
                            font.bold: true
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }
                    }
                    onClicked: root.closeSubmenu(true)
                    Keys.onLeftPressed: root.closeSubmenu(true)
                    Keys.onReturnPressed: root.closeSubmenu(true)
                    Keys.onEnterPressed: root.closeSubmenu(true)
                }

                PunchiPopupSeparator {
                    visible: root.drilldownStack.length > 0
                    Layout.fillWidth: true
                }

                Repeater {
                    id: primaryRepeater
                    model: root.currentLevelItems
                    delegate: Loader {
                        id: rowLoader
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        sourceComponent: modelData.separator ? separatorComponent : actionComponent
                        Component {
                            id: separatorComponent
                            PunchiPopupSeparator {
                                objectName: "topBarTrayMenuSeparator-" + String(rowLoader.modelData.id || rowLoader.index)
                                width: primaryRows.width
                            }
                        }
                        Component {
                            id: actionComponent
                            TrayMenuRow {
                                width: primaryRows.width
                                entryData: rowLoader.modelData
                                rowIndex: rowLoader.index
                                showLeadingColumn: root.primaryHasLeading
                                inSubmenu: false
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            objectName: "topBarTraySubmenuSurface"
            x: submenuFlick.x
            y: submenuFlick.y
            width: submenuFlick.width
            height: submenuFlick.height
            visible: root.lateralSubmenu
            color: Kirigami.Theme.backgroundColor
            radius: Kirigami.Units.cornerRadius * 1.5
            border.width: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 4))
            border.color: Kirigami.ColorUtils.linearInterpolation(
                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
        }

        Flickable {
            id: submenuFlick
            objectName: "topBarTraySubmenu"
            x: root.lateralSubmenu
                ? (root.sideOnLeft ? -root.menuInset
                    : root.primaryContentWidth + root.menuInset + root.sideGap)
                : 0
            y: {
                if (!root.lateralSubmenu) return 0
                const rowItem = root.hoveredSubmenuSourceIndex >= 0
                    && root.hoveredSubmenuSourceIndex < primaryRepeater.count
                    ? primaryRepeater.itemAt(root.hoveredSubmenuSourceIndex) : null
                const targetY = rowItem ? rowItem.y - flick.contentY - root.menuInset : 0
                const maxH = root.maximumHeight > 0 ? root.maximumHeight : flick.height
                return Math.max(-root.menuInset, Math.min(targetY, Math.max(0, maxH - height)))
            }
            width: root.lateralSubmenu ? root.sideWidth : 0
            height: root.lateralSubmenu
                ? Math.min(contentHeight, root.maximumHeight > 0 ? root.maximumHeight : contentHeight)
                : 0
            contentWidth: width
            contentHeight: submenuRows.implicitHeight + root.menuInset * 2
            visible: root.lateralSubmenu
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: submenuScroll
            }

            HoverHandler {
                id: submenuHover
                onHoveredChanged: if (hovered) hoverCloseTimer.stop()
            }

            ColumnLayout {
                id: submenuRows
                objectName: "topBarTraySubmenuRows"
                x: root.menuInset
                y: root.menuInset
                width: Math.max(0, submenuFlick.width - root.menuInset * 2 - submenuScroll.clearance)
                spacing: 2

                Repeater {
                    model: root.submenuItems
                    delegate: Loader {
                        id: subRowLoader
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        sourceComponent: modelData.separator ? subSeparatorComponent : subActionComponent
                        Component {
                            id: subSeparatorComponent
                            PunchiPopupSeparator {
                                objectName: "topBarTraySubmenuSeparator-"
                                    + String(subRowLoader.modelData.id || subRowLoader.index)
                                width: submenuRows.width
                            }
                        }
                        Component {
                            id: subActionComponent
                            TrayMenuRow {
                                width: submenuRows.width
                                entryData: subRowLoader.modelData
                                rowIndex: subRowLoader.index
                                showLeadingColumn: root.submenuHasLeading
                                inSubmenu: true
                            }
                        }
                    }
                }
            }
        }
    }
}
