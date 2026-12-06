// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiControlCenterItems.js" as LegacyItems
import "../../config/PunchiMotion.js" as PunchiMotion

ColumnLayout {
    id: root
    property var entries: []
    property var omittedEntries: ({})
    property var itemModes: ({})
    property bool showAll: false
    property bool screenCaptureAvailable: false
    property int storageDeviceCount: 0
    property int currentPage: 0
    property bool reducedMotion: false
    property real wheelAccumulator: 0
    signal entryRequested(string id, Item anchor)
    signal screenCaptureRequested(bool recording)
    signal configureRequested()

    readonly property var tileIds: ["dnd", "storage", "screenshot", "record", "clipboard", "energy"]
    readonly property var visibleIds: root.tileIds.filter(id =>
        id === "screenshot" || id === "record" ? root.screenCaptureAvailable
        : (LegacyItems.forced(root.itemModes, root.showAll, id) || !root.omittedEntries[id])
            && LegacyItems.visible(root.itemModes, root.showAll, id, true))
    readonly property int visibleCount: root.visibleIds.length
    // Reference: four compact rectangles in one row. Derive their width from
    // the measured centre column so smaller layouts page whole tiles.
    readonly property int gap: Kirigami.Units.smallSpacing * 2
    readonly property int pageSize: Math.max(1, Math.min(4, Math.floor(
        (width + gap) / (Kirigami.Units.gridUnit * 4 + gap))))
    readonly property int pageCount: Math.ceil(visibleCount / pageSize)
    readonly property int tileWidth: Math.max(0, Math.floor((width - gap * (pageSize - 1)) / pageSize))
    readonly property int tileHeight: Math.round(Kirigami.Units.gridUnit * 4.2)
    readonly property int emptySlotCount: Math.max(0, root.pageCount * root.pageSize - root.visibleCount)

    objectName: "controlCenterTiles"
    Layout.minimumWidth: 0
    Layout.maximumWidth: Number.POSITIVE_INFINITY
    visible: visibleCount > 0
    spacing: Kirigami.Units.smallSpacing
    onPageCountChanged: {
        currentPage = Math.min(currentPage, Math.max(0, pageCount - 1))
        wheelAccumulator = 0
    }
    onCurrentPageChanged: wheelAccumulator = 0

    function stepPage(delta: int): bool {
        if (root.pageCount <= 1 || delta === 0) return false
        const next = Math.max(0, Math.min(root.pageCount - 1, root.currentPage + delta))
        if (next === root.currentPage) return false
        root.currentPage = next
        return true
    }

    function colorfulGlyph(id: string, entryObj: var, dndActive: bool): string {
        switch (id) {
        case "dnd":
            return dndActive ? "notifications-disabled" : "preferences-desktop-notification-bell"
        case "storage":
            return "drive-removable-media"
        case "screenshot":
            return "spectacle"
        case "record":
            return "media-record"
        case "clipboard":
            return "klipper"
        default:
            return "preferences-system-power-management"
        }
    }

    function focusTile(start: int, step: int): bool {
        for (let index = start; index >= 0 && index < root.visibleCount; index += step) {
            const tile = tiles.itemAt(root.tileIds.indexOf(root.visibleIds[index]))
            if (!tile || !tile.enabled) continue
            root.currentPage = Math.floor(index / root.pageSize)
            tile.forceActiveFocus(step > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
            return true
        }
        return false
    }

    function focusFirst(): bool {
        return root.visible && root.focusTile(root.currentPage * root.pageSize, 1)
    }

    Item {
        id: viewport
        objectName: "controlCenterTileViewport"
        Layout.fillWidth: true
        implicitHeight: root.tileHeight
        clip: true

        readonly property real pageStride: viewport.width + root.gap
        property real visualPage: root.currentPage
        readonly property bool animatingPage: !root.reducedMotion
            && Math.abs(visualPage - root.currentPage) > 0.001

        // Use the shell's shared elastic expansion profile so wheel/dot page
        // switches rebound gently without leaving clipped tiles focusable once settled.
        Behavior on visualPage {
            enabled: !root.reducedMotion && root.visible && viewport.width > 0
            NumberAnimation {
                duration: Kirigami.Units.longDuration * 1.6
                easing.type: PunchiMotion.referenceOutElastic
                easing.amplitude: PunchiMotion.expansionElasticAmplitude
                easing.period: PunchiMotion.expansionElasticPeriod
            }
        }

        WheelHandler {
            id: wheelPaging
            objectName: "controlCenterTileWheel"
            enabled: root.pageCount > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const useAngle = Math.abs(event.angleDelta.x) > 0 || Math.abs(event.angleDelta.y) > 0
                const rawDelta = useAngle
                    ? (Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                        ? event.angleDelta.x : event.angleDelta.y)
                    : (Math.abs(event.pixelDelta.x) > Math.abs(event.pixelDelta.y)
                        ? event.pixelDelta.x : event.pixelDelta.y)
                if (rawDelta === 0) return
                if (root.wheelAccumulator !== 0 && ((rawDelta > 0) !== (root.wheelAccumulator > 0)))
                    root.wheelAccumulator = 0
                const threshold = useAngle ? 120 : 40
                root.wheelAccumulator += rawDelta
                if (Math.abs(root.wheelAccumulator) >= threshold) {
                    const step = root.wheelAccumulator < 0 ? 1 : -1
                    root.wheelAccumulator = 0
                    root.stepPage(step)
                }
                event.accepted = true
            }
        }

        Repeater {
            id: tiles
            model: root.tileIds
            delegate: Button {
                id: tile
                required property string modelData
                readonly property int position: root.visibleIds.indexOf(modelData)
                readonly property int pageIndex: position >= 0 ? Math.floor(position / root.pageSize) : -1
                readonly property int columnIndex: position >= 0 ? position % root.pageSize : 0
                readonly property var entry: root.entries.find(item => item.id === tile.modelData)
                readonly property bool capture: modelData === "screenshot" || modelData === "record"
                readonly property bool dndActive: modelData === "dnd" && !!entry && entry.relevant === true
                readonly property int deviceCount: modelData === "storage" ? root.storageDeviceCount : 0
                readonly property string label: modelData === "screenshot" ? qsTr("Screenshot")
                    : modelData === "record" ? qsTr("Record Screen")
                    : modelData === "storage" ? qsTr("Storage")
                    : entry ? entry.text : ""
                readonly property string glyph: root.colorfulGlyph(modelData, entry, dndActive)

                objectName: "controlCenterTile-" + modelData
                PunchiPointerCursor {}
                visible: position >= 0 && (pageIndex === root.currentPage || viewport.animatingPage)
                activeFocusOnTab: activeFocus || (visible && pageIndex === root.currentPage)
                enabled: !entry || entry.enabled !== false
                x: pageIndex >= 0
                    ? columnIndex * (root.tileWidth + root.gap)
                        + (pageIndex - viewport.visualPage) * viewport.pageStride
                    : 0
                y: 0
                width: root.tileWidth
                height: root.tileHeight
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                leftPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                rightPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                hoverEnabled: true
                Accessible.name: label
                Accessible.description: modelData === "storage"
                    ? (deviceCount > 0 ? qsTr("Removable storage · %n device(s)", "", deviceCount)
                        : qsTr("Removable storage"))
                    : modelData === "dnd" && entry ? (entry.status || "") : ""
                Keys.onLeftPressed: event => { event.accepted = root.focusTile(position - 1, -1) }
                Keys.onRightPressed: event => { event.accepted = root.focusTile(position + 1, 1) }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Home) event.accepted = root.focusTile(0, 1)
                    else if (event.key === Qt.Key_End) event.accepted = root.focusTile(root.visibleCount - 1, -1)
                }
                onClicked: {
                    if (capture) root.screenCaptureRequested(modelData === "record")
                    else root.entryRequested(modelData, tile)
                }

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.tint(Kirigami.Theme.backgroundColor,
                        Qt.alpha(tile.dndActive ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor,
                            tile.down ? 0.20 : tile.dndActive ? 0.17 : tile.hovered ? 0.12 : 0.06))
                    border.width: 1
                    border.color: tile.visualFocus ? Kirigami.Theme.focusColor
                        : Qt.alpha(tile.dndActive ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor,
                            tile.dndActive ? 0.55 : 0.12)
                }
                contentItem: Item {
                    implicitHeight: contentCol.implicitHeight
                    ColumnLayout {
                        id: contentCol
                        anchors.fill: parent
                        spacing: 2
                        Kirigami.Icon {
                            objectName: "controlCenterTileIcon"
                            source: tile.glyph
                            isMask: false
                            opacity: tile.enabled ? 1.0 : 0.45
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                            Layout.alignment: Qt.AlignHCenter
                            Accessible.ignored: true
                        }
                        Label {
                            objectName: "controlCenterTileLabel"
                            text: tile.label
                            textFormat: Text.PlainText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumWidth: 0
                            font: Kirigami.Theme.smallFont
                            Accessible.ignored: true
                        }
                    }
                    Rectangle {
                        objectName: "controlCenterTileBadge"
                        visible: tile.deviceCount > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        implicitWidth: Math.max(height, countLabel.implicitWidth + Kirigami.Units.smallSpacing)
                        implicitHeight: Kirigami.Units.iconSizes.small
                        radius: height / 2
                        color: Kirigami.Theme.highlightColor
                        Label {
                            id: countLabel
                            anchors.centerIn: parent
                            text: tile.deviceCount > 99 ? qsTr("99+") : String(tile.deviceCount)
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.highlightedTextColor
                            Accessible.ignored: true
                        }
                    }
                }
            }
        }

        Repeater {
            id: placeholderTiles
            model: root.emptySlotCount
            delegate: Button {
                id: addTile
                required property int index
                readonly property int slotIndex: root.visibleCount + index
                readonly property int pageIndex: Math.floor(slotIndex / root.pageSize)
                readonly property int columnIndex: slotIndex % root.pageSize

                objectName: "controlCenterTileAdd-" + index
                PunchiPointerCursor {}
                visible: pageIndex === root.currentPage || viewport.animatingPage
                activeFocusOnTab: activeFocus || (visible && pageIndex === root.currentPage)
                x: columnIndex * (root.tileWidth + root.gap)
                    + (pageIndex - viewport.visualPage) * viewport.pageStride
                y: 0
                width: root.tileWidth
                height: root.tileHeight
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                leftPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                rightPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                hoverEnabled: true
                Accessible.name: qsTr("Add")
                onClicked: root.configureRequested()

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.tint(Kirigami.Theme.backgroundColor,
                        Qt.alpha(Kirigami.Theme.textColor, addTile.down ? 0.14 : addTile.hovered ? 0.09 : 0.03))
                    border.width: 1
                    border.color: addTile.visualFocus ? Kirigami.Theme.focusColor
                        : Qt.alpha(Kirigami.Theme.textColor, addTile.hovered ? 0.24 : 0.10)
                }
                contentItem: Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 2
                        Kirigami.Icon {
                            objectName: "controlCenterTileAddIcon"
                            source: "list-add"
                            isMask: true
                            color: Kirigami.Theme.textColor
                            opacity: 0.72
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                            Layout.alignment: Qt.AlignHCenter
                            Accessible.ignored: true
                        }
                        Label {
                            objectName: "controlCenterTileAddLabel"
                            text: qsTr("Add")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            color: Kirigami.Theme.textColor
                            opacity: 0.72
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            font: Kirigami.Theme.smallFont
                            Accessible.ignored: true
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        objectName: "controlCenterTilePages"
        Layout.alignment: Qt.AlignHCenter
        visible: root.pageCount > 1
        spacing: 0
        Repeater {
            model: root.pageCount > 1 ? root.pageCount : 0
            delegate: Button {
                id: page
                required property int index
                readonly property bool selected: index === root.currentPage
                objectName: "controlCenterTilePage-" + index
                PunchiPointerCursor {}
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.25
                Layout.preferredHeight: Kirigami.Units.gridUnit
                flat: true
                padding: 0
                Accessible.name: qsTr("Page %1 of %2").arg(index + 1).arg(root.pageCount)
                Accessible.selected: selected
                onClicked: root.currentPage = index
                contentItem: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: page.selected ? Kirigami.Units.smallSpacing * 4 : height
                        height: Kirigami.Units.smallSpacing
                        radius: height / 2
                        color: page.selected ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.36)
                    }
                }
            }
        }
    }
}
