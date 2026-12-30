// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "RadialStrings.js" as RadialStrings

// Minimal, zero-shape keyboard-usable fallback surface. Kept completely
// independent of radial geometry, QtQuick.Shapes, or animation modules so a
// broken radial view still lets the user switch windows safely.
FocusScope {
    id: root
    objectName: "punchiRadialFallback"

    property var model: null
    property int currentIndex: 0
    property rect screenGeometry: Qt.rect(0, 0, 1280, 720)
    property bool canClose: false

    signal indexRequested(int index)
    signal activationRequested(int index)
    signal closeRequested(int index)

    readonly property int rowCount: listView.count
    readonly property int preferredWidth: Math.min(
        Math.max(Kirigami.Units.gridUnit * 20, Math.round(root.screenGeometry.width * 0.28)),
        Math.max(Kirigami.Units.gridUnit * 16, Math.round(root.screenGeometry.width * 0.85)))
    readonly property int preferredHeight: Math.min(
        Math.max(Kirigami.Units.gridUnit * 8,
            Math.max(1, listView.count) * (Kirigami.Units.gridUnit * 2.4) + Kirigami.Units.largeSpacing * 2),
        Math.max(Kirigami.Units.gridUnit * 12, Math.round(root.screenGeometry.height * 0.70)))

    implicitWidth: preferredWidth
    implicitHeight: preferredHeight
    width: preferredWidth
    height: preferredHeight
    focus: true

    Accessible.role: Accessible.Pane
    Accessible.name: "Punchi Radial"

    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.cornerRadius * 2
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)

        ListView {
            id: listView
            objectName: "punchiRadialFallbackList"
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            clip: true
            focus: true
            model: root.model
            currentIndex: root.rowCount > 0 ? Math.max(0, Math.min(root.currentIndex, root.rowCount - 1)) : -1
            keyNavigationWraps: true
            highlightMoveDuration: 0
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: function(event) {
                if (listView.count <= 0)
                    return
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
                    root.indexRequested((root.currentIndex - 1 + listView.count) % listView.count)
                    event.accepted = true
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
                    root.indexRequested((root.currentIndex + 1) % listView.count)
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.activationRequested(root.currentIndex)
                    event.accepted = true
                }
            }

            delegate: Rectangle {
                id: rowItem
                required property int index
                required property var model
                readonly property bool selected: index === listView.currentIndex
                readonly property string safeCaption: (model && typeof model.caption === "string" && model.caption.length > 0)
                    ? model.caption : ""
                width: listView.width
                height: Math.round(Kirigami.Units.gridUnit * 2.2)
                radius: Kirigami.Units.cornerRadius
                color: selected ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28) : "transparent"
                border.width: selected ? 1 : 0
                border.color: Kirigami.Theme.highlightColor

                Accessible.role: Accessible.ListItem
                Accessible.name: safeCaption

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        source: (rowItem.model && rowItem.model.icon) ? rowItem.model.icon : "application-x-executable"
                        fallback: "application-x-executable"
                        opacity: (rowItem.model && rowItem.model.minimized && !rowItem.selected) ? 0.65 : 1.0
                        Accessible.ignored: true
                    }

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: rowItem.safeCaption
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Kirigami.Theme.textColor
                    }
                }

                MouseArea {
                    objectName: "punchiRadialFallbackPointer-" + rowItem.index
                    anchors.fill: parent
                    onClicked: {
                        if (rowItem.index === listView.currentIndex)
                            root.activationRequested(rowItem.index)
                        else
                            root.indexRequested(rowItem.index)
                    }
                }
            }
        }

        PlasmaComponents3.Label {
            objectName: "punchiRadialFallbackEmpty"
            anchors.centerIn: parent
            visible: listView.count === 0
            text: RadialStrings.text("noOpenWindows", Qt.locale().name)
            textFormat: Text.PlainText
            color: Kirigami.Theme.disabledTextColor
        }
    }

    Keys.onPressed: function(event) {
        if (listView.count <= 0)
            return
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
            const prev = (root.currentIndex - 1 + listView.count) % listView.count
            root.indexRequested(prev)
            event.accepted = true
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
            const next = (root.currentIndex + 1) % listView.count
            root.indexRequested(next)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.activationRequested(root.currentIndex)
            event.accepted = true
        }
    }
}
