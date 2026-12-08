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

    signal menuRequested(string key)
    signal trayItemRemoved(string key)
    signal closeMenuRequested()
    signal closeOtherPopupsRequested()

    objectName: "topBarThirdPartyTrayStrip"
    spacing: Kirigami.Units.smallSpacing
    visible: itemRepeater.count > 0

    function buttonForKey(key: string): Item {
        for (let i = 0; i < itemRepeater.count; ++i) {
            const button = itemRepeater.itemAt(i) as PunchiTrayButton
            if (button && button.itemKey === key)
                return button
        }
        return null
    }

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
        id: itemRepeater
        model: root.tray ? root.tray.items : null
        onItemRemoved: (index, item) => {
            const button = item as PunchiTrayButton
            if (button)
                root.trayItemRemoved(button.itemKey)
        }
        delegate: PunchiTrayButton {}
    }

    component PunchiTrayButton: AbstractButton {
        id: trayButton
        required property string itemKey
        required property string itemId
        required property string title
        required property string toolTipTitle
        required property string toolTipText
        required property string iconSource
        required property string overlayIconSource
        required property bool hasMenu
        required property bool itemIsMenu
        readonly property bool isBitmapSource: iconSource.startsWith("data:")
            || iconSource.startsWith("file:")
            || iconSource.startsWith("/")
        readonly property bool isOverlayBitmap: overlayIconSource.startsWith("data:")
            || overlayIconSource.startsWith("file:")
            || overlayIconSource.startsWith("/")
        readonly property bool selected: root.activeTrayKey.length > 0
            && root.activeTrayKey === trayButton.itemKey
        readonly property bool pointerHovered: root.pointerOverFn
            ? root.pointerOverFn(trayButton) : trayButton.hovered
        readonly property bool hoverEmphasis: trayButton.pointerHovered && !root.selectionActive
        readonly property bool focusVisible: trayButton.activeFocus && trayButton.Window.active
        readonly property string accessibleLabel: toolTipTitle || title || itemId || qsTr("Tray application")
        readonly property string tooltipLabel: toolTipText || accessibleLabel

        objectName: "topBarTrayItem-" + (trayButton.itemId || trayButton.itemKey)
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
        Accessible.name: trayButton.accessibleLabel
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
                sourceSize: trayButton.iconSource.startsWith("data:")
                    ? Qt.size(-1, -1) : Qt.size(root.iconSize * 2, root.iconSize * 2)
                cache: !trayButton.iconSource.startsWith("data:")
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: trayButton.isBitmapSource ? trayButton.iconSource : ""
                visible: trayButton.isBitmapSource && (status === Image.Ready || status === Image.Loading)
                Accessible.ignored: true
            }

            Kirigami.Icon {
                objectName: "topBarTrayThemeIcon"
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                source: !trayButton.isBitmapSource && trayButton.iconSource.length > 0
                    ? trayButton.iconSource : "application-x-executable"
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
                sourceSize: trayButton.overlayIconSource.startsWith("data:")
                    ? Qt.size(-1, -1) : Qt.size(width * 2, height * 2)
                cache: !trayButton.overlayIconSource.startsWith("data:")
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                source: trayButton.isOverlayBitmap ? trayButton.overlayIconSource : ""
                visible: trayButton.isOverlayBitmap && (status === Image.Ready || status === Image.Loading)
                Accessible.ignored: true
            }

            Kirigami.Icon {
                objectName: "topBarTrayOverlayIcon"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.max(8, Math.round(root.iconSize * 0.5))
                height: width
                source: !trayButton.isOverlayBitmap ? trayButton.overlayIconSource : ""
                visible: !trayButton.isOverlayBitmap && trayButton.overlayIconSource.length > 0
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
                    root.tray.secondaryActivate(trayButton.itemKey, pt.x, pt.y)
                    return
                }
                if (trayButton.selected) {
                    root.closeMenuRequested()
                    return
                }
                if (trayButton.hasMenu) {
                    root.menuRequested(trayButton.itemKey)
                } else {
                    root.closeOtherPopupsRequested()
                    root.tray.contextMenu(trayButton.itemKey, pt.x, pt.y)
                }
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                if (!root.tray) return
                if (event.angleDelta.y !== 0)
                    root.tray.scroll(trayButton.itemKey, event.angleDelta.y, false)
                else if (event.angleDelta.x !== 0)
                    root.tray.scroll(trayButton.itemKey, event.angleDelta.x, true)
            }
        }

        onClicked: {
            if (!root.tray) return
            if (trayButton.selected) {
                root.closeMenuRequested()
                return
            }
            if (trayButton.itemIsMenu && trayButton.hasMenu) {
                root.menuRequested(trayButton.itemKey)
                return
            }
            root.closeOtherPopupsRequested()
            const pt = root.globalPoint(trayButton, trayButton.width / 2, trayButton.height / 2)
            root.tray.activate(trayButton.itemKey, pt.x, pt.y)
        }
    }
}
