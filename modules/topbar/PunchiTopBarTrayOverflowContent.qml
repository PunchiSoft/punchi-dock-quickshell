// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiTrayItems.js" as PunchiTrayItems
import "../../config/PunchiTrayAutoHidePolicy.js" as Policy

// Popup listing hidden and passive SNI tray applications reached from the
// top-bar overflow chevron, preserving full activation, DBusMenu, middle-click,
// scroll, and quick-pin interactions.
ColumnLayout {
    id: root
    objectName: "topBarTrayOverflowContent"
    property var tray: null
    property var trayItemModes: ({})
    property bool autoHideEnabled: false
    property bool motionEnabled: true
    property string activeTrayKey: ""
    property rect screenGeometry: Qt.rect(0, 0, 0, 0)
    property Item barCoordinateItem: null
    property int hiddenCount: 0

    signal menuRequested(string key)
    signal itemModeRequested(string appKey, string mode)
    signal closeRequested()

    spacing: Kirigami.Units.smallSpacing
    implicitWidth: Kirigami.Units.gridUnit * 16

    function focusFirst(): void {
        for (let i = 0; i < hiddenRepeater.count; ++i) {
            const row = hiddenRepeater.itemAt(i) as PunchiHiddenTrayRow
            if (row && row.visible && row.mainButton) {
                row.mainButton.forceActiveFocus(Qt.TabFocusReason)
                return
            }
        }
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

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        Layout.rightMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        Label {
            Layout.fillWidth: true
            text: qsTr("Hidden tray icons")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Label {
            objectName: "topBarTrayOverflowCount"
            visible: root.hiddenCount > 0
            text: String(root.hiddenCount)
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            textFormat: Text.PlainText
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    ColumnLayout {
        id: listColumn
        Layout.fillWidth: true
        spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))

        Repeater {
            id: hiddenRepeater
            model: root.tray ? (root.tray.allItems || root.tray.items) : null
            delegate: PunchiHiddenTrayRow {}
        }
    }

    component PunchiHiddenTrayRow: RowLayout {
        id: rowItem
        required property var model
        required property string itemKey
        required property string itemId
        required property string title
        required property string toolTipTitle
        required property string toolTipText
        required property string iconSource
        required property string overlayIconSource
        required property bool hasMenu
        required property bool itemIsMenu

        readonly property string itemStatus: model && model.status !== undefined
            ? String(model.status) : "Active"
        readonly property bool itemNeedsAttention: !!(model && model.needsAttention === true)
        readonly property string appKey: PunchiTrayItems.normalizeKey(itemId, title, toolTipTitle)
        readonly property bool isHiddenItem: Policy.isTrayItemInOverflow(
            root.trayItemModes,
            {
                itemId: itemId,
                appKey: appKey,
                title: title,
                toolTipTitle: toolTipTitle,
                status: itemStatus,
                needsAttention: itemNeedsAttention
            },
            root.autoHideEnabled)
        readonly property bool isBitmapSource: iconSource.startsWith("data:")
            || iconSource.startsWith("file:")
            || iconSource.startsWith("/")
        readonly property bool isOverlayBitmap: overlayIconSource.startsWith("data:")
            || overlayIconSource.startsWith("file:")
            || overlayIconSource.startsWith("/")
        readonly property string accessibleLabel: toolTipTitle || title || itemId || qsTr("Tray application")
        readonly property alias mainButton: actionButton

        objectName: "topBarTrayHiddenRow-" + (rowItem.appKey || rowItem.itemKey)
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: isHiddenItem

        AbstractButton {
            id: actionButton
            objectName: "topBarTrayHiddenItem-" + (rowItem.itemId || rowItem.itemKey)
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            focusPolicy: Qt.StrongFocus
            hoverEnabled: true
            padding: Kirigami.Units.smallSpacing
            implicitHeight: Math.max(Kirigami.Units.gridUnit * 2,
                Kirigami.Units.iconSizes.smallMedium + padding * 2)
            Accessible.name: rowItem.accessibleLabel
            Accessible.role: Accessible.Button
            Accessible.onPressAction: actionButton.clicked()

            PunchiPointerCursor {}

            background: Rectangle {
                radius: Kirigami.Units.cornerRadius * 1.5
                color: actionButton.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                    : actionButton.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    : "transparent"
                border.width: actionButton.activeFocus && actionButton.Window.active ? 1 : 0
                border.color: Kirigami.Theme.highlightColor
            }

            contentItem: RowLayout {
                spacing: Kirigami.Units.mediumSpacing

                Item {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    Layout.alignment: Qt.AlignVCenter

                    Image {
                        id: rowPixmap
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        sourceSize: rowItem.iconSource.startsWith("data:")
                            ? Qt.size(-1, -1) : Qt.size(width * 2, height * 2)
                        cache: !rowItem.iconSource.startsWith("data:")
                        retainWhileLoading: true
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        source: rowItem.isBitmapSource ? rowItem.iconSource : ""
                        visible: rowItem.isBitmapSource
                            && (status === Image.Ready || status === Image.Loading)
                        Accessible.ignored: true
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        source: !rowItem.isBitmapSource && rowItem.iconSource.length > 0
                            ? rowItem.iconSource : "application-x-executable"
                        fallback: "application-x-executable"
                        isMask: false
                        visible: !rowItem.isBitmapSource
                            || rowPixmap.status === Image.Error
                            || rowPixmap.status === Image.Null
                        Accessible.ignored: true
                    }

                    Image {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.max(8, Math.round(parent.width * 0.5))
                        height: width
                        sourceSize: rowItem.overlayIconSource.startsWith("data:")
                            ? Qt.size(-1, -1) : Qt.size(width * 2, height * 2)
                        cache: !rowItem.overlayIconSource.startsWith("data:")
                        retainWhileLoading: true
                        fillMode: Image.PreserveAspectFit
                        source: rowItem.isOverlayBitmap ? rowItem.overlayIconSource : ""
                        visible: rowItem.isOverlayBitmap
                            && (status === Image.Ready || status === Image.Loading)
                        Accessible.ignored: true
                    }

                    Kirigami.Icon {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.max(8, Math.round(parent.width * 0.5))
                        height: width
                        source: !rowItem.isOverlayBitmap ? rowItem.overlayIconSource : ""
                        visible: !rowItem.isOverlayBitmap && rowItem.overlayIconSource.length > 0
                        isMask: false
                        Accessible.ignored: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    Label {
                        Layout.fillWidth: true
                        text: rowItem.accessibleLabel
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: rowItem.itemNeedsAttention || PunchiTrayItems.isPassiveStatus(rowItem.itemStatus)
                        text: rowItem.itemNeedsAttention ? qsTr("Needs attention") : qsTr("Background")
                        font: Kirigami.Theme.smallFont
                        color: rowItem.itemNeedsAttention
                            ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    objectName: "topBarTrayHiddenAttentionDot"
                    visible: rowItem.itemNeedsAttention
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    Layout.alignment: Qt.AlignVCenter
                    radius: width / 2
                    color: Kirigami.Theme.highlightColor
                }
            }

            TapHandler {
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onTapped: function(eventPoint, button) {
                    if (!root.tray) return
                    const pt = root.globalPoint(actionButton, eventPoint.position.x, eventPoint.position.y)
                    if (button === Qt.MiddleButton) {
                        root.tray.secondaryActivate(rowItem.itemKey, pt.x, pt.y)
                        root.closeRequested()
                        return
                    }
                    if (rowItem.hasMenu) {
                        root.menuRequested(rowItem.itemKey)
                    } else {
                        root.tray.contextMenu(rowItem.itemKey, pt.x, pt.y)
                        root.closeRequested()
                    }
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    if (!root.tray) return
                    if (event.angleDelta.y !== 0)
                        root.tray.scroll(rowItem.itemKey, event.angleDelta.y, false)
                    else if (event.angleDelta.x !== 0)
                        root.tray.scroll(rowItem.itemKey, event.angleDelta.x, true)
                }
            }

            onClicked: {
                if (!root.tray) return
                if (rowItem.itemIsMenu && rowItem.hasMenu) {
                    root.menuRequested(rowItem.itemKey)
                    return
                }
                const pt = root.globalPoint(actionButton, actionButton.width / 2, actionButton.height / 2)
                root.tray.activate(rowItem.itemKey, pt.x, pt.y)
                root.closeRequested()
            }
        }

        ToolButton {
            id: pinButton
            objectName: "topBarTrayHiddenPin-" + (rowItem.appKey || rowItem.itemKey)
            Layout.alignment: Qt.AlignVCenter
            enabled: rowItem.appKey.length > 0
            icon.name: "window-pin"
            display: AbstractButton.IconOnly
            Accessible.name: qsTr("Always show %1 in panel").arg(rowItem.accessibleLabel)
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Always show in panel")
            PunchiPointerCursor {}
            onClicked: {
                if (rowItem.appKey.length > 0)
                    root.itemModeRequested(rowItem.appKey, "shown")
            }
        }
    }
}
