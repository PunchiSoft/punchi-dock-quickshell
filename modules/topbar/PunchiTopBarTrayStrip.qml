// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Compact passive strip displaying opt-in third-party SNI tray applications
// on the top bar without replacing KDE Plasma's native tray or notifications.
RowLayout {
    id: root
    property var tray: null
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property bool motionEnabled: true
    property bool selectionActive: false
    property string activeTrayKey: ""
    property rect screenGeometry: Qt.rect(0, 0, 0, 0)
    property Item barCoordinateItem: null
    property var pointerOverFn: null
    property real tooltipAnchorFloorY: 0

    signal menuRequested(string key, Item anchor)
    signal closeMenuRequested()
    signal closeOtherPopupsRequested()

    objectName: "topBarThirdPartyTrayStrip"
    spacing: Kirigami.Units.smallSpacing
    visible: !!(root.tray && root.tray.items && root.tray.items.length > 0)

    function globalPoint(item: Item, localX: real, localY: real): point {
        if (root.barCoordinateItem && root.screenGeometry.width > 0) {
            const p = item.mapToItem(root.barCoordinateItem, localX, localY)
            return Qt.point(Math.round(root.screenGeometry.x + p.x),
                Math.round(root.screenGeometry.y + p.y))
        }
        const g = item.mapToGlobal(localX, localY)
        return Qt.point(Math.round(g.x), Math.round(g.y))
    }

    Repeater {
        model: root.tray && root.tray.items ? root.tray.items : []
        delegate: AbstractButton {
            id: trayButton
            required property var modelData
            readonly property string itemId: String(modelData.id || "")
            readonly property string iconSourceText: String(modelData.iconSource || "")
            readonly property string overlayIconSourceText: String(modelData.overlayIconSource || "")
            readonly property bool isBitmapSource: iconSourceText.startsWith("data:")
                || iconSourceText.startsWith("file:")
                || iconSourceText.startsWith("/")
            readonly property bool isOverlayBitmap: overlayIconSourceText.startsWith("data:")
                || overlayIconSourceText.startsWith("file:")
                || overlayIconSourceText.startsWith("/")
            readonly property bool selected: root.activeTrayKey.length > 0
                && root.activeTrayKey === trayButton.itemId
            readonly property bool pointerHovered: root.pointerOverFn
                ? root.pointerOverFn(trayButton) : trayButton.hovered
            readonly property bool hoverEmphasis: trayButton.pointerHovered && !root.selectionActive
            readonly property bool focusVisible: trayButton.activeFocus && trayButton.Window.active
            readonly property string tooltipLabel: String(modelData.toolTipText
                || modelData.title || modelData.itemId || qsTr("Tray application"))

            objectName: "topBarTrayItem-" + String(modelData.itemId || trayButton.itemId)
            focusPolicy: Qt.StrongFocus
            hoverEnabled: true
            padding: Kirigami.Units.smallSpacing
            leftPadding: Kirigami.Units.mediumSpacing * 0.75
            rightPadding: Kirigami.Units.mediumSpacing * 0.75
            topPadding: Kirigami.Units.smallSpacing
            bottomPadding: Kirigami.Units.smallSpacing
            implicitWidth: Math.max(root.iconSize + leftPadding + rightPadding,
                Kirigami.Units.gridUnit * 1.55)
            implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.75,
                root.iconSize + topPadding + bottomPadding)
            Layout.alignment: Qt.AlignVCenter
            Accessible.name: String(modelData.title || modelData.itemId || qsTr("Tray application"))
            Accessible.role: Accessible.Button
            Accessible.onPressAction: trayButton.clicked()
            PunchiBalloonTooltip {
                objectName: "topBarTrayTooltip"
                targetItem: trayButton
                preferredEdge: "bottom"
                anchorBottomFloorY: root.tooltipAnchorFloorY
                text: trayButton.tooltipLabel
                visible: trayButton.hoverEmphasis && trayButton.tooltipLabel.length > 0
            }

            PunchiPointerCursor {}

            contentItem: Item {
                implicitWidth: root.iconSize
                implicitHeight: root.iconSize

                Image {
                    id: pixmapImage
                    objectName: "topBarTrayPixmapImage"
                    anchors.centerIn: parent
                    width: root.iconSize
                    height: root.iconSize
                    sourceSize: Qt.size(root.iconSize, root.iconSize)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    source: trayButton.isBitmapSource ? trayButton.iconSourceText : ""
                    visible: trayButton.isBitmapSource && status === Image.Ready
                    Accessible.ignored: true
                }

                Kirigami.Icon {
                    objectName: "topBarTrayThemeIcon"
                    anchors.centerIn: parent
                    width: root.iconSize
                    height: root.iconSize
                    source: !trayButton.isBitmapSource && trayButton.iconSourceText.length > 0
                        ? trayButton.iconSourceText : "application-x-executable"
                    fallback: "application-x-executable"
                    isMask: false
                    visible: !trayButton.isBitmapSource
                        || pixmapImage.status === Image.Error
                        || pixmapImage.status === Image.Null
                    Accessible.ignored: true
                }

                Image {
                    objectName: "topBarTrayOverlayPixmap"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: Math.max(8, Math.round(root.iconSize * 0.5))
                    height: width
                    sourceSize: Qt.size(width, height)
                    fillMode: Image.PreserveAspectFit
                    source: trayButton.isOverlayBitmap ? trayButton.overlayIconSourceText : ""
                    visible: trayButton.isOverlayBitmap && status === Image.Ready
                    Accessible.ignored: true
                }

                Kirigami.Icon {
                    objectName: "topBarTrayOverlayIcon"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: Math.max(8, Math.round(root.iconSize * 0.5))
                    height: width
                    source: !trayButton.isOverlayBitmap ? trayButton.overlayIconSourceText : ""
                    visible: !trayButton.isOverlayBitmap && trayButton.overlayIconSourceText.length > 0
                    isMask: false
                    Accessible.ignored: true
                }
            }

            background: Rectangle {
                objectName: "topBarTrayItemBackground"
                radius: Kirigami.Units.cornerRadius * 2
                color: trayButton.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.30)
                    : trayButton.selected ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                    : trayButton.hoverEmphasis ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    : "transparent"
                border.width: trayButton.focusVisible
                    ? Math.max(1, Kirigami.Units.smallSpacing / 4) : 0
                border.color: Kirigami.Theme.highlightColor

                Behavior on color {
                    enabled: root.motionEnabled && Kirigami.Units.longDuration > 0
                    ColorAnimation { duration: Kirigami.Units.shortDuration }
                }
            }

            TapHandler {
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onTapped: function(eventPoint, button) {
                    if (!root.tray) return
                    const pt = root.globalPoint(trayButton, eventPoint.position.x, eventPoint.position.y)
                    if (button === Qt.MiddleButton) {
                        root.closeOtherPopupsRequested()
                        root.tray.secondaryActivate(trayButton.itemId, pt.x, pt.y)
                        return
                    }
                    if (trayButton.selected) {
                        root.closeMenuRequested()
                        return
                    }
                    if (trayButton.modelData.hasMenu) {
                        root.menuRequested(trayButton.itemId, trayButton)
                    } else {
                        root.closeOtherPopupsRequested()
                        root.tray.contextMenu(trayButton.itemId, pt.x, pt.y)
                    }
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    if (!root.tray) return
                    if (event.angleDelta.y !== 0)
                        root.tray.scroll(trayButton.itemId, event.angleDelta.y, false)
                    else if (event.angleDelta.x !== 0)
                        root.tray.scroll(trayButton.itemId, event.angleDelta.x, true)
                }
            }

            onClicked: {
                if (!root.tray) return
                if (trayButton.selected) {
                    root.closeMenuRequested()
                    return
                }
                if (trayButton.modelData.itemIsMenu && trayButton.modelData.hasMenu) {
                    root.menuRequested(trayButton.itemId, trayButton)
                    return
                }
                root.closeOtherPopupsRequested()
                const pt = root.globalPoint(trayButton, trayButton.width / 2, trayButton.height / 2)
                root.tray.activate(trayButton.itemId, pt.x, pt.y)
            }
        }
    }
}
