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
    property var pendingAnchor: null
    property string pendingKey: ""

    objectName: "topBarThirdPartyTrayStrip"
    spacing: Kirigami.Units.smallSpacing
    visible: !!(root.tray && root.tray.items && root.tray.items.length > 0)

    Connections {
        target: root.tray
        function onMenuItemsChanged() {
            if (!root.tray || root.pendingKey.length === 0)
                return
            if (root.tray.menuItemId === root.pendingKey
                    && root.tray.menuItems && root.tray.menuItems.length > 0
                    && root.pendingAnchor) {
                trayMenu.openFor(root.pendingAnchor, root.tray.menuItemId)
            }
        }
    }

    Repeater {
        model: root.tray && root.tray.items ? root.tray.items : []
        delegate: ToolButton {
            id: trayButton
            required property var modelData
            readonly property string itemId: String(modelData.id || "")
            readonly property string iconSourceText: String(modelData.iconSource || "")
            readonly property bool isBitmapSource: iconSourceText.startsWith("data:")
                || iconSourceText.startsWith("file:")
                || iconSourceText.startsWith("/")
            objectName: "topBarTrayItem-" + String(modelData.itemId || trayButton.itemId)
            PunchiPointerCursor {}
            Layout.preferredWidth: Math.max(root.iconSize + Kirigami.Units.mediumSpacing, Kirigami.Units.gridUnit * 1.5)
            Layout.preferredHeight: Math.max(root.iconSize + Kirigami.Units.smallSpacing, Kirigami.Units.gridUnit * 1.6)
            Accessible.name: String(modelData.title || modelData.itemId || qsTr("Tray application"))
            Accessible.role: Accessible.Button
            ToolTip.visible: hovered && Accessible.name.length > 0
            ToolTip.delay: Kirigami.Units.toolTipDelay
            ToolTip.text: Accessible.name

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
            }

            background: Rectangle {
                radius: Kirigami.Units.cornerRadius * 2
                color: trayButton.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                    : (trayButton.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : "transparent")
                border.width: trayButton.activeFocus ? 1 : 0
                border.color: Kirigami.Theme.highlightColor
            }

            TapHandler {
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onTapped: function(eventPoint, button) {
                    if (!root.tray) return
                    const pt = trayButton.mapToGlobal(eventPoint.position.x, eventPoint.position.y)
                    if (button === Qt.MiddleButton) {
                        root.tray.secondaryActivate(trayButton.itemId, Math.round(pt.x), Math.round(pt.y))
                        return
                    }
                    if (trayButton.modelData.hasMenu) {
                        root.pendingAnchor = trayButton
                        root.pendingKey = trayButton.itemId
                        root.tray.requestMenu(trayButton.itemId)
                    }
                }
            }

            onClicked: {
                if (!root.tray) return
                if (trayButton.modelData.itemIsMenu && trayButton.modelData.hasMenu) {
                    root.pendingAnchor = trayButton
                    root.pendingKey = trayButton.itemId
                    root.tray.requestMenu(trayButton.itemId)
                    return
                }
                const pt = trayButton.mapToGlobal(trayButton.width / 2, trayButton.height / 2)
                root.tray.activate(trayButton.itemId, Math.round(pt.x), Math.round(pt.y))
            }
        }
    }

    Menu {
        id: trayMenu
        objectName: "topBarTrayContextMenu"
        property string targetItemId: ""

        function openFor(anchor: Item, key: string): void {
            targetItemId = key
            popup(anchor, 0, anchor.height + Kirigami.Units.smallSpacing)
        }

        Instantiator {
            model: root.tray && root.tray.menuItems ? root.tray.menuItems : []
            delegate: MenuItem {
                id: entry
                required property var modelData
                visible: !modelData.separator
                enabled: modelData.enabled !== false
                text: String(modelData.label || "")
                onTriggered: {
                    if (root.tray && trayMenu.targetItemId.length > 0)
                        root.tray.triggerMenuItem(trayMenu.targetItemId, Number(entry.modelData.id))
                }
            }
            onObjectAdded: (index, object) => trayMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => trayMenu.removeItem(object)
        }
    }
}
