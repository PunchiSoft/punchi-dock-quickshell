// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Virtual desktop strip, KWin overview/cube triggers, and per-desktop window
// list hosted inside the Desktops tab of the top-panel clock balloon.
Item {
    id: root
    property var desktops: null
    property var previewWindows: []
    property rect previewScreen: Qt.rect(0, 0, 0, 0)
    property bool desktopCubeAvailable: false
    property var applicationCatalog: null
    property string wallpaperSource: ""
    property bool pointerEmphasis: true

    signal overviewRequested()
    signal cubeRequested()
    signal settingsRequested()
    signal windowActivateRequested(string winId, string desktopId)

    objectName: "clockDesktopsTab"
    readonly property var desktopList: root.desktops && root.desktops.desktops ? root.desktops.desktops : []
    readonly property int desktopCount: root.desktopList.length
    readonly property bool isAvailable: !!(root.desktops && root.desktops.available)
    readonly property real screenAspectRatio: root.previewScreen.width > 0 && root.previewScreen.height > 0
        ? Math.max(1.2, Math.min(2.4, root.previewScreen.width / root.previewScreen.height))
        : (16 / 9)
    readonly property string currentDesktopId: root.desktops && root.desktops.currentDesktopId
        ? String(root.desktops.currentDesktopId) : ""
    property string selectedDesktopId: ""
    readonly property string effectiveSelectedDesktopId: {
        if (root.selectedDesktopId.length > 0) {
            for (let i = 0; i < root.desktopList.length; ++i) {
                if (String(root.desktopList[i].id) === root.selectedDesktopId)
                    return root.selectedDesktopId
            }
        }
        if (root.currentDesktopId.length > 0) return root.currentDesktopId
        return root.desktopList.length > 0 ? String(root.desktopList[0].id) : ""
    }
    readonly property string selectedDesktopName: {
        for (let i = 0; i < root.desktopList.length; ++i) {
            const entry = root.desktopList[i]
            if (String(entry.id) === root.effectiveSelectedDesktopId) {
                return entry.name ? String(entry.name)
                    : qsTr("Desktop %1").arg((entry.position || 0) + 1)
            }
        }
        return qsTr("Desktop")
    }

    onCurrentDesktopIdChanged: root.selectedDesktopId = ""

    readonly property var windowDataByDesktop: {
        const grouped = {}
        const windows = root.previewWindows || []
        const sx = root.previewScreen.x
        const sy = root.previewScreen.y
        const sw = root.previewScreen.width
        const sh = root.previewScreen.height
        const allDesktopIds = []
        for (let d = 0; d < root.desktopList.length; ++d)
            allDesktopIds.push(String(root.desktopList[d].id))
        for (let i = 0; i < windows.length; ++i) {
            const entry = windows[i]
            if (!entry) continue
            const targetDesktops = entry.pinned
                ? allDesktopIds
                : (entry.desktops || entry.desktopIds || [])
            if (!targetDesktops || targetDesktops.length === 0) continue
            const isMin = !!entry.minimized
            let rx = Number(entry.x || 0)
            let ry = Number(entry.y || 0)
            let rw = Number(entry.width || 0)
            let rh = Number(entry.height || 0)
            let hasGeometry = !isMin && rw > 0 && rh > 0
            if (hasGeometry && sw > 0 && sh > 0) {
                const left = Math.max(sx, rx)
                const top = Math.max(sy, ry)
                const right = Math.min(sx + sw, rx + rw)
                const bottom = Math.min(sy + sh, ry + rh)
                rx = left - sx
                ry = top - sy
                rw = right - left
                rh = bottom - top
                hasGeometry = rw > 0 && rh > 0
            }
            const rect = Qt.rect(rx, ry, rw, rh)
            const item = {
                winId: String(entry.winId || ""),
                appId: String(entry.appId || ""),
                title: String(entry.title || ""),
                minimized: isMin,
            }
            for (let j = 0; j < targetDesktops.length; ++j) {
                const key = String(targetDesktops[j])
                if (!grouped[key])
                    grouped[key] = { rects: [], previewItems: [], open: [], minimized: [], all: [] }
                if (hasGeometry) {
                    grouped[key].rects.push(rect)
                    grouped[key].previewItems.push({ rect: rect, appId: item.appId })
                }
                if (isMin) grouped[key].minimized.push(item)
                else grouped[key].open.push(item)
            }
        }
        const keys = Object.keys(grouped)
        for (let k = 0; k < keys.length; ++k) {
            const bucket = grouped[keys[k]]
            bucket.all = bucket.open.concat(bucket.minimized)
        }
        return grouped
    }
    readonly property var windowsByDesktop: {
        const rectsOnly = {}
        const keys = Object.keys(root.windowDataByDesktop)
        for (let i = 0; i < keys.length; ++i)
            rectsOnly[keys[i]] = root.windowDataByDesktop[keys[i]].rects
        return rectsOnly
    }
    readonly property var selectedDesktopBucket: root.windowDataByDesktop[root.effectiveSelectedDesktopId]
        || ({ rects: [], previewItems: [], open: [], minimized: [], all: [] })
    readonly property var selectedDesktopWindows: root.selectedDesktopBucket.all

    function resolveAppIcon(appId: string): string {
        if (!appId) return "window"
        if (root.applicationCatalog) {
            const revision = root.applicationCatalog.revision
            const candidates = [
                appId,
                appId + ".desktop",
                "desktop:" + appId + ".desktop",
                "desktop:" + appId,
            ]
            for (let i = 0; i < candidates.length; ++i) {
                const app = root.applicationCatalog.application(candidates[i])
                if (app && app.iconName && String(app.iconName).length > 0)
                    return String(app.iconName)
            }
        }
        return appId
    }

    function formatDesktopTooltip(desktopName: string, bucket: var): string {
        const openList = bucket && bucket.open ? bucket.open : []
        const minList = bucket && bucket.minimized ? bucket.minimized : []
        const lines = [desktopName]
        if (openList.length === 0 && minList.length === 0) {
            lines.push(qsTr("No open windows"))
            return lines.join("\n")
        }
        if (openList.length > 0) {
            lines.push(qsTr("%1 open:").arg(openList.length))
            const maxOpen = Math.min(openList.length, 6)
            for (let i = 0; i < maxOpen; ++i)
                lines.push("  \u2022 " + (openList[i].title || openList[i].appId || qsTr("Window")))
            if (openList.length > maxOpen)
                lines.push(qsTr("  \u2026 and %1 more").arg(openList.length - maxOpen))
        }
        if (minList.length > 0) {
            if (openList.length > 0) lines.push("")
            lines.push(qsTr("%1 minimized:").arg(minList.length))
            const maxMin = Math.min(minList.length, 4)
            for (let i = 0; i < maxMin; ++i)
                lines.push("  \u2022 " + (minList[i].title || minList[i].appId || qsTr("Window")))
            if (minList.length > maxMin)
                lines.push(qsTr("  \u2026 and %1 more").arg(minList.length - maxMin))
        }
        return lines.join("\n")
    }

    implicitWidth: contentColumn.implicitWidth
    implicitHeight: contentColumn.implicitHeight

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing * 1.5

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 0.75

            Label {
                objectName: "clockDesktopsHeading"
                text: qsTr("Virtual desktops (%1)").arg(root.desktopCount)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            ToolButton {
                id: overviewButton
                objectName: "clockDesktopsOverviewButton"
                PunchiPointerCursor {}
                visible: root.isAvailable
                icon.name: "view-grid"
                display: AbstractButton.IconOnly
                Accessible.name: qsTr("Show KWin Overview")
                PunchiBalloonTooltip {
                    targetItem: overviewButton
                    text: qsTr("Overview")
                    visible: overviewButton.hovered
                }
                onClicked: root.overviewRequested()
            }

            ToolButton {
                id: cubeButton
                objectName: "clockDesktopsCubeButton"
                PunchiPointerCursor {}
                visible: root.isAvailable && root.desktopCubeAvailable
                icon.name: "view-presentation"
                display: AbstractButton.IconOnly
                Accessible.name: qsTr("Show KWin Desktop Cube")
                PunchiBalloonTooltip {
                    targetItem: cubeButton
                    text: qsTr("Desktop Cube")
                    visible: cubeButton.hovered
                }
                onClicked: root.cubeRequested()
            }

            Button {
                objectName: "clockDesktopsAddButton"
                PunchiPointerCursor {}
                visible: root.isAvailable
                enabled: !(root.desktops && root.desktops.busy)
                icon.name: "list-add"
                text: qsTr("New desktop")
                onClicked: {
                    if (root.desktops && typeof root.desktops.createDesktop === "function")
                        root.desktops.createDesktop("")
                }
            }

            ToolButton {
                id: settingsButton
                objectName: "clockDesktopsSettingsButton"
                PunchiPointerCursor {}
                visible: root.isAvailable
                icon.name: "settings-configure"
                Accessible.name: qsTr("Configure virtual desktops")
                PunchiBalloonTooltip {
                    targetItem: settingsButton
                    text: qsTr("Configure virtual desktops")
                    visible: settingsButton.hovered
                }
                onClicked: root.settingsRequested()
            }
        }

        ListView {
            id: desktopStrip
            objectName: "clockDesktopsStrip"
            visible: root.isAvailable
            Layout.fillWidth: true
            readonly property int visibleSlots: Math.max(1, Math.min(4, root.desktopCount))
            readonly property real cardWidth: Math.max(Kirigami.Units.gridUnit * 6.5,
                (width - spacing * (visibleSlots - 1)) / visibleSlots)
            readonly property real cardHeight: Math.round(cardWidth * 0.52) + Kirigami.Units.gridUnit * 3.1
            implicitHeight: cardHeight
            orientation: ListView.Horizontal
            spacing: Kirigami.Units.smallSpacing
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.desktopList

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxScroll = Math.max(0, desktopStrip.contentWidth - desktopStrip.width)
                    if (maxScroll <= 0) return
                    const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y
                    desktopStrip.contentX = Math.max(0, Math.min(maxScroll, desktopStrip.contentX - delta))
                    event.accepted = true
                }
            }

            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                objectName: "clockDesktopsTile-" + card.modelData.id
                readonly property string desktopId: String(card.modelData.id)
                readonly property bool isCurrent: card.desktopId === root.currentDesktopId
                readonly property bool isSelected: card.desktopId === root.effectiveSelectedDesktopId
                readonly property var bucket: root.windowDataByDesktop[card.desktopId]
                    || ({ rects: [], previewItems: [], open: [], minimized: [], all: [] })
                readonly property int openCount: card.bucket.open.length
                readonly property int minCount: card.bucket.minimized.length
                readonly property string desktopLabel: card.modelData.name
                    ? String(card.modelData.name)
                    : qsTr("Desktop %1").arg((card.modelData.position || 0) + 1)

                width: desktopStrip.cardWidth
                height: desktopStrip.cardHeight
                radius: Kirigami.Units.cornerRadius
                color: card.isCurrent
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    : (card.isSelected
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
                        : (tileMouse.containsMouse
                            ? Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            : Qt.alpha(Kirigami.Theme.textColor, 0.03)))
                border.color: card.isCurrent
                    ? Kirigami.Theme.highlightColor
                    : (card.isSelected
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.14))
                border.width: card.isCurrent ? 2 : 1

                PunchiBalloonTooltip {
                    objectName: "clockDesktopsTileTooltip"
                    targetItem: card
                    text: root.formatDesktopTooltip(card.desktopLabel, card.bucket)
                    visible: tileMouse.containsMouse && !removeDesktopBtn.hovered
                }

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton
                    onClicked: {
                        root.selectedDesktopId = card.desktopId
                        if (root.desktops && typeof root.desktops.switchDesktop === "function")
                            root.desktops.switchDesktop(card.modelData.id)
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing * 0.85
                    spacing: Kirigami.Units.smallSpacing * 0.5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing * 0.6

                        Rectangle {
                            implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.15)
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: card.isCurrent
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.12)
                            Layout.alignment: Qt.AlignVCenter

                            Label {
                                anchors.centerIn: parent
                                text: String((card.modelData.position !== undefined
                                    ? Number(card.modelData.position) : 0) + 1)
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                color: card.isCurrent
                                    ? Kirigami.Theme.highlightedTextColor
                                    : Kirigami.Theme.textColor
                                textFormat: Text.PlainText
                            }
                        }

                        Label {
                            text: card.desktopLabel
                            font.family: Kirigami.Theme.smallFont.family
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.weight: card.isCurrent ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }

                        ToolButton {
                            id: removeDesktopBtn
                            objectName: "clockDesktopsRemove-" + card.modelData.id
                            PunchiPointerCursor {}
                            visible: root.desktopCount > 1
                            enabled: !(root.desktops && root.desktops.busy)
                            icon.name: "list-remove"
                            implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.35)
                            implicitHeight: implicitWidth
                            Accessible.name: qsTr("Remove %1").arg(card.modelData.name || card.modelData.id)
                            PunchiBalloonTooltip {
                                objectName: "clockDesktopsRemoveTooltip"
                                targetItem: removeDesktopBtn
                                text: qsTr("Remove desktop")
                                visible: removeDesktopBtn.hovered
                            }
                            onClicked: {
                                if (root.desktops && typeof root.desktops.removeDesktop === "function")
                                    root.desktops.removeDesktop(card.modelData.id)
                            }
                        }
                    }

                    Item {
                        id: preview
                        objectName: "clockDesktopPreview-" + card.modelData.id
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        clip: true
                        Accessible.ignored: true
                        readonly property real sceneScale: root.previewScreen.width > 0 && root.previewScreen.height > 0
                            ? Math.min(width / root.previewScreen.width, height / root.previewScreen.height) : 0
                        readonly property real offsetX: (width - root.previewScreen.width * sceneScale) / 2
                        readonly property real offsetY: (height - root.previewScreen.height * sceneScale) / 2

                        Rectangle {
                            anchors.fill: parent
                            radius: Math.max(3, Kirigami.Units.cornerRadius - 2)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                            clip: true
                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Qt.alpha(Kirigami.Theme.alternateBackgroundColor, 0.90)
                                }
                            }

                            Image {
                                id: wallpaperImage
                                objectName: "clockDesktopPreviewWallpaper"
                                anchors.fill: parent
                                source: root.wallpaperSource
                                sourceSize: Qt.size(240, 135)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                visible: status === Image.Ready
                                opacity: 0.72
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: wallpaperImage.visible
                                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.16)
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Math.max(2, Math.round(parent.height * 0.04))
                                width: Math.round(parent.width * 0.52)
                                height: Math.max(2, Math.round(parent.height * 0.055))
                                radius: height / 2
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.24)
                            }
                        }

                        Repeater {
                            model: card.bucket.previewItems
                            delegate: Rectangle {
                                id: miniWin
                                required property var modelData
                                required property int index
                                objectName: "clockDesktopPreviewWindow"
                                readonly property bool topWindow: miniWin.index === card.bucket.previewItems.length - 1
                                x: preview.offsetX + modelData.rect.x * preview.sceneScale
                                y: preview.offsetY + modelData.rect.y * preview.sceneScale
                                width: modelData.rect.width * preview.sceneScale
                                height: modelData.rect.height * preview.sceneScale
                                visible: width >= 1 && height >= 1
                                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.84)
                                border.color: miniWin.topWindow
                                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.72)
                                    : Qt.alpha(Kirigami.Theme.textColor, 0.36)
                                border.width: 1
                                radius: Math.min(Kirigami.Units.cornerRadius, height / 4)
                                clip: true
                                Accessible.ignored: true

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: Math.min(3, Math.max(1, Math.round(parent.height * 0.1)))
                                    color: miniWin.topWindow
                                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                                        : Qt.alpha(Kirigami.Theme.textColor, 0.16)
                                    visible: parent.height >= 8
                                }

                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    source: root.resolveAppIcon(miniWin.modelData.appId)
                                    fallback: "window"
                                    implicitWidth: Math.min(parent.width * 0.44, parent.height * 0.44, 16)
                                    implicitHeight: implicitWidth
                                    visible: parent.width >= 14 && parent.height >= 12
                                        && miniWin.modelData.appId.length > 0
                                    opacity: 0.9
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: cardFooterRow
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing * 0.5

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: countChipLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.2
                            implicitWidth: countChipLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.2
                            implicitHeight: countChipLabel.implicitHeight + 2
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

                            Label {
                                id: countChipLabel
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - Kirigami.Units.smallSpacing)
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                text: card.minCount > 0
                                    ? qsTr("%1 win · %2 min").arg(card.openCount).arg(card.minCount)
                                    : qsTr("%1 win").arg(card.openCount)
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                textFormat: Text.PlainText
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Label {
                            id: currentLabel
                            visible: card.isCurrent
                            text: qsTr("Current")
                            font.family: Kirigami.Theme.smallFont.family
                            font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                            color: Kirigami.Theme.highlightColor
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }

        RowLayout {
            visible: root.isAvailable
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                objectName: "clockDesktopsWindowListHeading"
                text: qsTr("Windows on %1").arg(root.selectedDesktopName)
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            Label {
                visible: root.selectedDesktopWindows.length > 0
                text: root.selectedDesktopBucket.minimized.length > 0
                    ? qsTr("%1 open · %2 minimized")
                        .arg(root.selectedDesktopBucket.open.length)
                        .arg(root.selectedDesktopBucket.minimized.length)
                    : qsTr("%1 open").arg(root.selectedDesktopBucket.open.length)
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            visible: root.isAvailable
            Layout.fillWidth: true
            readonly property int rowStep: Math.round(Kirigami.Units.gridUnit * 2.15)
            implicitHeight: root.selectedDesktopWindows.length === 0
                ? Math.round(Kirigami.Units.gridUnit * 2.6)
                : Math.min(Kirigami.Units.gridUnit * 9.5,
                    root.selectedDesktopWindows.length * rowStep + Kirigami.Units.smallSpacing)
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.03)
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            border.width: 1

            Label {
                objectName: "clockDesktopsEmptyWindowsLabel"
                anchors.centerIn: parent
                visible: root.selectedDesktopWindows.length === 0
                text: qsTr("No windows on this desktop")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }

            ListView {
                id: windowListView
                objectName: "clockDesktopsWindowList"
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing * 0.5
                visible: root.selectedDesktopWindows.length > 0
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: root.selectedDesktopWindows

                ScrollBar.vertical: PunchiVerticalScrollBar {
                    id: windowListScrollBar
                }

                delegate: ItemDelegate {
                    id: windowRow
                    required property var modelData
                    required property int index
                    objectName: "clockDesktopsWindowRow-" + windowRow.index
                    width: Math.max(0, windowListView.width - windowListScrollBar.clearance)
                    height: Math.round(Kirigami.Units.gridUnit * 2.05)
                    hoverEnabled: true
                    padding: 0
                    leftPadding: Kirigami.Units.smallSpacing
                    rightPadding: Kirigami.Units.smallSpacing

                    Accessible.role: Accessible.Button
                    Accessible.name: windowRow.modelData.title || windowRow.modelData.appId || qsTr("Window")

                    PunchiPointerCursor {}

                    HoverHandler {
                        onPointChanged: if (hovered) root.pointerEmphasis = true
                    }

                    onVisualFocusChanged: if (visualFocus) root.pointerEmphasis = false

                    onClicked: root.windowActivateRequested(
                        windowRow.modelData.winId,
                        windowRow.modelData.appId)

                    background: PunchiPopupRowHighlight {
                        hovered: windowRow.hovered && root.pointerEmphasis
                        focused: windowRow.visualFocus && !root.pointerEmphasis
                        pressed: windowRow.down
                        radius: Math.max(4, Kirigami.Units.cornerRadius - 2)
                    }

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            source: root.resolveAppIcon(windowRow.modelData.appId)
                            fallback: "window"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            opacity: windowRow.modelData.minimized ? 0.6 : 1.0
                        }

                        Label {
                            text: windowRow.modelData.title || windowRow.modelData.appId || qsTr("Window")
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            opacity: windowRow.modelData.minimized ? 0.72 : 1.0
                            textFormat: Text.PlainText
                        }

                        Rectangle {
                            visible: !!windowRow.modelData.minimized
                            implicitWidth: minBadgeLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.4
                            implicitHeight: minBadgeLabel.implicitHeight + 4
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

                            Label {
                                id: minBadgeLabel
                                anchors.centerIn: parent
                                text: qsTr("Minimized")
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }

        Label {
            visible: !root.isAvailable
            text: qsTr("Virtual desktop management requires an active KWin session.")
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
            textFormat: Text.PlainText
        }
    }
}
