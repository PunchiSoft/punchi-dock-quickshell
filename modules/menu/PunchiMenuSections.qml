// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../components"

// Continuous application listing. The service prepares display rows (a heading
// row per named section and rows of at most `columns` applications), and this
// view creates one delegate per row. The delegate count therefore follows the
// viewport instead of the catalogue: a category with 500 applications never
// becomes 500 delegates. The wheel belongs to Kirigami's handler, which applies
// the system's scroll lines and smooth-scroll preference.
FocusScope {
    id: root

    required property var menuState
    property bool motionEnabled: true
    property bool showLabels: true
    // Off unless the profile enables it, matching the product default.
    property bool showScrollBar: false
    property real iconScale: 1.0
    property string hoverAnimation: "pulse"
    // Which modality owns the single band. The pointer owns it while it moves
    // over the surface; the next key press hands it back to the keyboard, so two
    // tiles never paint a band at the same time.
    property bool pointerEmphasis: true
    property point lastPointerPosition: Qt.point(-1, -1)
    // The surface states whether it is on screen, so an opening menu always
    // starts at the top and a closed one does not keep a stale position.
    property bool active: false
    // False releases the row model once the surface is unmapped. It defaults to
    // true so a host that only exercises the grid keeps materializing rows.
    property bool materialized: true
    property bool textShadow: false

    readonly property PunchiMenuMetrics metrics: PunchiMenuMetrics {}
    readonly property bool measured: root.width > 1 && root.height > 1
        && root.gridWidth > 1 && root.gridHeight > 1
    readonly property int columnCount: root.menuState
        ? Math.max(1, root.menuState.columns) : root.metrics.referenceColumns
    readonly property real safeIconScale: {
        const requested = Number(root.iconScale)
        return Number.isFinite(requested) ? Math.max(0.75, Math.min(1.5, requested)) : 1.0
    }
    readonly property real scrollBarReserve: root.showScrollBar
        ? scrollBar.implicitWidth + Kirigami.Units.smallSpacing : 0
    // The content rectangle; the grid is centred inside it, not stretched.
    readonly property real availableWidth: Math.max(1,
        root.width - root.scrollBarReserve)
    readonly property real columnSpacing: Kirigami.Units.smallSpacing
    readonly property real referenceGridWidth: root.columnCount
        * root.metrics.referenceCellWidth
    readonly property real referenceGridHeight: root.metrics.referenceRows
        * root.metrics.referenceCellHeight
    // S = min(W / W0, H / H0): preserve the reference proportions on both axes.
    readonly property real gridScale: root.width > 1 && root.height > 1
        ? Math.min(root.availableWidth / Math.max(1, root.referenceGridWidth),
            root.height / Math.max(1, root.referenceGridHeight))
        : 1
    readonly property real cellWidth: Math.max(1,
        root.metrics.referenceCellWidth * root.gridScale)
    readonly property real cellHeight: Math.max(1,
        root.metrics.referenceCellHeight * root.gridScale)
    // The selection surface is the square inside the rectangular cell.
    readonly property real cardSize: Math.max(1, Math.min(root.cellWidth,
        root.cellHeight) - root.metrics.cardInset)
    readonly property int visibleRows: root.metrics.referenceRows
    readonly property real gridWidth: root.columnCount * root.cellWidth
    readonly property real gridHeight: root.height > 0
        ? Math.min(root.height, root.visibleRows * root.cellHeight) : 0
    readonly property real labelHeight: root.showLabels
        ? Math.ceil(root.metrics.referenceLabelSize * 1.6) : 0
    readonly property real desiredIconSize: Math.max(1,
        Math.round(root.metrics.referenceIconSize * root.gridScale
            * root.safeIconScale))
    readonly property real minimumCellHeight: Math.max(Kirigami.Units.iconSizes.medium,
        root.desiredIconSize + root.labelHeight + Kirigami.Units.smallSpacing * 4)
    // Short displays withhold the label before capping the glyph.
    readonly property bool showCellLabels: root.showLabels
        && root.cellHeight >= root.minimumCellHeight
    readonly property real effectiveLabelHeight: root.showCellLabels ? root.labelHeight : 0
    readonly property int iconSize: root.cellHeight > 0
        ? Math.max(1, Math.min(root.desiredIconSize,
            root.cellHeight - root.effectiveLabelHeight - Kirigami.Units.smallSpacing * 4))
        : Math.max(1, Math.round(root.desiredIconSize))
    // The state owns the keyboard page step; use the same five rows the
    // reference grid shows.
    Component.onCompleted: if (root.menuState) root.menuState.rows = root.visibleRows

    signal launchRequested(int index)
    // A tile asked for its application menu. The position is in this surface's
    // coordinates, ready for the fullscreen overlay.
    signal contextRequested(int index, point position)

    function categoryTitle(categoryId: string): string {
        switch (String(categoryId || "")) {
        case "Network": return qsTr("Internet")
        case "Graphics": return qsTr("Graphics")
        case "AudioVideo": return qsTr("Multimedia")
        case "Office": return qsTr("Office")
        case "Development": return qsTr("Development")
        case "System": return qsTr("System")
        case "Utility": return qsTr("Utilities")
        case "Game": return qsTr("Games")
        case "Education": return qsTr("Education")
        case "Other": return qsTr("Other")
        default: return ""
        }
    }
    readonly property real compactHeaderHeight: Math.min(root.cellHeight,
        Math.round(Kirigami.Units.gridUnit * 2.0))
    readonly property real headerTopGap: Math.min(
        Math.round(root.cellHeight * 0.25), Kirigami.Units.largeSpacing * 2)
    function rowHeight(row, rowIndex): real {
        if (!row || row.kind !== "header") return root.cellHeight
        const extra = (rowIndex !== undefined && rowIndex > 0) ? root.headerTopGap : 0
        return Math.min(root.cellHeight, root.compactHeaderHeight + extra)
    }
    function rowTop(rowIndex: int): real {
        const rows = root.menuState ? root.menuState.displayRows : []
        let top = 0
        for (let row = 0; row < rowIndex && row < rows.length; ++row)
            top += root.rowHeight(rows[row], row)
        return top
    }
    function takeKeyboardEmphasis(): void {
        root.pointerEmphasis = false
        root.revealCurrent()
    }
    // The Menu key (or Shift+F10) opens the actions of the current cell at its
    // centre. The grid geometry already knows the cell, so no tile lookup is
    // needed and a row that no delegate built yet still resolves.
    function openContextForCurrent(): void {
        const state = root.menuState
        if (!root.active || !state || state.currentIndex < 0) return
        const rows = state.displayRows
        const row = state.displayRowFor(state.currentIndex)
        if (row < 0 || row >= rows.length) return
        const members = rows[row].members
        if (!members || members.length === 0) return
        const columnIndex = state.currentIndex - members[0].index
        const x = sectionList.x + columnIndex * root.cellWidth + root.cellWidth / 2
        const y = sectionList.y + root.rowTop(row) - sectionList.contentY
            + root.cellHeight / 2
        root.contextRequested(state.currentIndex, Qt.point(x, y))
    }
    // Hit-test a surface point against the visible, unclipped grid cells so a
    // secondary click made while another app's context menu is open can switch
    // directly to the tile underneath.
    function requestContextAt(position: point): bool {
        const state = root.menuState
        if (!root.active || !state) return false
        const listX = position.x - sectionList.x
        const listY = position.y - sectionList.y
        if (listX < 0 || listX >= sectionList.width
                || listY < 0 || listY >= sectionList.height)
            return false
        const contentPosY = listY + sectionList.contentY
        if (contentPosY < 0) return false
        const rows = state.displayRows
        if (!rows || rows.length === 0) return false
        let top = 0
        let targetRow = null
        for (let r = 0; r < rows.length; ++r) {
            const h = root.rowHeight(rows[r], r)
            if (contentPosY < top + h) {
                targetRow = rows[r]
                break
            }
            top += h
        }
        if (!targetRow || targetRow.kind === "header") return false
        const members = targetRow.members
        if (!members || members.length === 0) return false
        const columnIndex = Math.floor(listX / root.cellWidth)
        if (columnIndex < 0 || columnIndex >= members.length) return false
        const member = members[columnIndex]
        if (!member || member.index === undefined) return false
        state.currentIndex = member.index
        root.contextRequested(member.index, position)
        return true
    }
    // The view knows the display row of the current cell, so revealing a
    // keyboard selection is one indexed call instead of measuring the content.
    function revealCurrent(): void {
        const state = root.menuState
        if (!root.active || !state || state.currentIndex < 0) return
        const row = state.displayRowFor(state.currentIndex)
        if (row >= 0) sectionList.positionViewAtIndex(row, ListView.Contain)
    }
    // A wheel gesture stops wherever the system delta leaves it, which can cut a
    // row through the middle. Once the gesture settles, move the list to the
    // nearest row boundary so a resting menu never shows half a cell.
    function scheduleSnap(): void {
        if (!root.active) return
        // A new gesture takes the list back from the settle animation instead
        // of letting the old target fight the wheel.
        snapAnimation.stop()
        snapTimer.restart()
    }
    function snapToRow(): void {
        const state = root.menuState
        if (!root.active || !state) return
        const rows = state.displayRows
        if (!rows || rows.length === 0) return
        const current = sectionList.contentY
        const maximum = Math.max(0, sectionList.contentHeight - sectionList.height)
        let top = 0
        let best = 0
        let bestDistance = Math.abs(current)
        for (let row = 0; row < rows.length; ++row) {
            const distance = Math.abs(top - current)
            if (distance < bestDistance) {
                best = top
                bestDistance = distance
            }
            top += root.rowHeight(rows[row], row)
            // Rows further than one pitch away cannot be the nearest boundary.
            if (top > current + root.cellHeight) break
        }
        const target = Math.min(maximum, Math.max(0, best))
        if (Math.abs(target - current) < 0.5) return
        if (!root.motionEnabled) {
            snapAnimation.stop()
            sectionList.contentY = target
            return
        }
        snapAnimation.to = target
        snapAnimation.start()
    }

    HoverHandler {
        id: surfacePointer
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x
                    && position.y === root.lastPointerPosition.y) return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }

    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Applications grouped by category")

    PunchiPopupShadowLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Kirigami.Units.gridUnit
        width: parent.width - Kirigami.Units.gridUnit * 2
        visible: root.menuState && root.menuState.filtered.length === 0
        shadowEnabled: root.textShadow
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: qsTr("No application matches your search")
        color: Kirigami.Theme.disabledTextColor
    }

    ListView {
        id: sectionList
        objectName: "menuSectionsView"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        // The viewport is exactly the scaled reference grid: whole rows and
        // whole columns, centred. A partial row is never mapped.
        width: root.gridWidth
        height: root.gridHeight
        // Do not create delegates against a zero-sized viewport: a Label born
        // with zero width can keep its empty text texture after the cell grows.
        model: root.measured && root.materialized && root.menuState
            ? root.menuState.displayRows : []
        // One row of preload: the budget is the viewport plus one row, not a
        // section-sized cache.
        cacheBuffer: root.cellHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        pixelAligned: true
        // A drag or flick leaves the same partial row a wheel gesture does.
        onMovementEnded: root.scheduleSnap()
        // The system decides how far one notch scrolls and whether the move is
        // smooth; intercepting the wheel would bypass the user's KDE setting.
        Kirigami.WheelHandler {
            objectName: "menuScrollWheel"
            target: sectionList
            onWheel: root.scheduleSnap()
        }
        Controls.ScrollBar.vertical: Controls.ScrollBar {
            id: scrollBar
            objectName: "menuScrollBar"
            policy: root.showScrollBar
                ? Controls.ScrollBar.AsNeeded : Controls.ScrollBar.AlwaysOff
        }

        footer: Item {
            width: sectionList.width
            // Keep the final legal scroll limit closer to the preceding row
            // boundary than the next one, so clamping cannot leave a partial row.
            height: Math.min(Kirigami.Units.gridUnit * 1.5, root.cellHeight * 0.4)
        }

        delegate: Item {
            id: displayRow
            objectName: "menuRowDelegate"
            required property var modelData
            required property int index

            readonly property bool isHeader: displayRow.modelData.kind === "header"
            readonly property string heading: displayRow.isHeader
                ? root.categoryTitle(String(displayRow.modelData.categoryId || ""))
                : ""

            width: sectionList.width
            height: root.rowHeight(displayRow.modelData, displayRow.index)

            Item {
                objectName: "menuSectionHeading"
                visible: displayRow.isHeader
                width: parent.width
                height: displayRow.height
                anchors.top: parent.top
                Accessible.role: Accessible.Heading
                Accessible.name: displayRow.heading

                PunchiPopupShadowLabel {
                    id: headerLabel
                    objectName: "menuSectionHeadingLabel"
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Kirigami.Units.smallSpacing
                    text: displayRow.heading
                    textFormat: Text.PlainText
                    font.weight: Font.DemiBold
                    shadowEnabled: root.textShadow
                }
                Kirigami.Separator {
                    anchors.left: headerLabel.right
                    anchors.right: parent.right
                    anchors.leftMargin: root.columnSpacing
                    anchors.verticalCenter: headerLabel.verticalCenter
                }
            }

            Row {
                objectName: "menuDisplayRow"
                visible: !displayRow.isHeader
                width: parent.width
                height: root.cellHeight
                // The reference cell pitch already contains the horizontal air;
                // the square card is centred inside the cell.
                spacing: 0

                Repeater {
                    model: displayRow.isHeader ? [] : displayRow.modelData.members

                    delegate: PunchiMenuTile {
                        id: menuTile
                        required property var modelData

                        readonly property int absoluteIndex: modelData.index

                        width: root.cellWidth
                        height: root.cellHeight
                        cardSize: root.cardSize
                        labelPixelSize: root.metrics.referenceLabelSize
                        title: String(modelData.application.name
                            || modelData.application.title || "")
                        iconName: String(modelData.application.iconName || "")
                        showLabel: root.showCellLabels
                        motionEnabled: root.motionEnabled
                        textShadow: root.textShadow
                        hoverAnimation: root.hoverAnimation
                        iconSize: root.iconSize
                        selected: root.menuState
                            && root.menuState.currentIndex === absoluteIndex
                        // The surface owns the single band: without this the
                        // tile keeps its pointer default and the keyboard
                        // selection never paints.
                        pointerEmphasis: root.pointerEmphasis
                        onPointerEntered: {
                            if (root.menuState)
                                root.menuState.currentIndex = absoluteIndex
                        }
                        onActivated: root.launchRequested(absoluteIndex)
                        onContextRequested: function(position) {
                            root.contextRequested(absoluteIndex,
                                menuTile.mapToItem(root, position.x, position.y))
                        }
                    }
                }
            }
        }
    }

    NumberAnimation {
        id: snapAnimation
        objectName: "menuSnapAnimation"
        target: sectionList
        property: "contentY"
        // A bounded settle with a known target; the theme duration keeps it
        // consistent with the rest of the shell, and the shared movement curve
        // avoids a hard start on a long snap.
        duration: root.motionEnabled ? Kirigami.Units.longDuration : 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.move
    }
    Timer {
        id: snapTimer
        // Long enough to absorb a trackpad gesture, short enough that the list
        // still feels attached to the hand.
        interval: 300
        repeat: false
        onTriggered: root.snapToRow()
    }

    onActiveChanged: {
        if (!root.active) {
            snapTimer.stop()
            return
        }
        // The state reset belongs to the opening request. Taking the band for
        // the pointer and placing the view first keeps a stale selection from
        // revealing itself during the transition.
        root.pointerEmphasis = true
        sectionList.positionViewAtBeginning()
    }

    onMotionEnabledChanged: {
        if (!root.motionEnabled && snapAnimation.running) {
            const target = snapAnimation.to
            snapAnimation.stop()
            sectionList.contentY = target
        }
    }

    Connections {
        target: root.menuState
        ignoreUnknownSignals: true
        function onCurrentIndexChanged() {
            if (!root.pointerEmphasis) root.revealCurrent()
        }
        // A new query or a different order replaces the rows; the surface
        // returns to its top instead of keeping an offset from the previous one.
        function onDisplayRowsChanged() {
            sectionList.positionViewAtBeginning()
            if (!root.pointerEmphasis) root.revealCurrent()
        }
    }
}
