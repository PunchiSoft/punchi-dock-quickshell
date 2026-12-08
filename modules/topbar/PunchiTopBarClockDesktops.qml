// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Desktops tab inside the Clock Balloon exposing interactive KWin virtual
// desktop switching, creation, and removal without displacing KWin ownership.
ColumnLayout {
    id: root
    property var desktops: null
    property var previewWindows: []
    property rect previewScreen: Qt.rect(0, 0, 0, 0)

    readonly property var windowsByDesktop: {
        const grouped = Object.create(null)
        const screen = root.previewScreen
        if (screen.width <= 0 || screen.height <= 0) return grouped
        const ids = root.desktopList.map(desktop => String(desktop.id))
        for (const window of root.previewWindows) {
            const x = Math.max(window.x, screen.x)
            const y = Math.max(window.y, screen.y)
            const right = Math.min(window.x + window.width, screen.x + screen.width)
            const bottom = Math.min(window.y + window.height, screen.y + screen.height)
            if (!(right > x && bottom > y)) continue
            const rectangle = Qt.rect(x - screen.x, y - screen.y, right - x, bottom - y)
            for (const id of window.pinned ? ids : window.desktops) {
                if (!grouped[id]) grouped[id] = []
                if (grouped[id].length < 24) grouped[id].push(rectangle)
            }
        }
        return grouped
    }

    objectName: "clockDesktopsTab"
    spacing: Kirigami.Units.smallSpacing * 1.5

    readonly property bool isAvailable: !!(root.desktops && root.desktops.available)
    readonly property var desktopList: root.isAvailable && root.desktops.desktops
        ? root.desktops.desktops : []
    readonly property int desktopCount: root.desktopList.length
    readonly property real screenAspectRatio: root.Screen.width > 0 && root.Screen.height > 0
        ? Math.max(4 / 3, Math.min(21 / 9, root.Screen.width / root.Screen.height))
        : (16 / 9)

    PunchiTopBarSection {
        Layout.fillWidth: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                objectName: "clockDesktopsHeading"
                text: root.isAvailable
                    ? qsTr("Virtual desktops (%1)").arg(root.desktopCount)
                    : qsTr("Virtual desktops")
                font.bold: true
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            Button {
                objectName: "clockDesktopsAddButton"
                PunchiPointerCursor {}
                icon.name: "list-add"
                text: qsTr("New desktop")
                enabled: root.isAvailable && root.desktopCount < 20
                    && !(root.desktops && root.desktops.busy)
                Accessible.name: text
                onClicked: {
                    if (root.desktops && typeof root.desktops.createDesktop === "function")
                        root.desktops.createDesktop("")
                }
            }
        }

        GridLayout {
            visible: root.isAvailable && root.desktopCount > 0
            Layout.fillWidth: true
            columns: Math.max(2, Math.min(3, Math.ceil(root.desktopCount / 2)))
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            Repeater {
                model: root.desktopList
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool isCurrent: !!(root.desktops
                        && root.desktops.currentDesktopId === card.modelData.id)
                    readonly property real targetHeight: Math.max(
                        Math.round(Kirigami.Units.gridUnit * 4.5),
                        Math.round((width > 0 ? width : Kirigami.Units.gridUnit * 10) / root.screenAspectRatio))
                    objectName: "clockDesktopsTile-" + card.modelData.id
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: targetHeight
                    Layout.preferredHeight: targetHeight
                    implicitHeight: targetHeight
                    clip: true
                    radius: Kirigami.Units.cornerRadius * 1.5
                    color: isCurrent
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                        : Qt.alpha(Kirigami.Theme.backgroundColor, 0.55)
                    border.width: isCurrent ? 2 : 1
                    border.color: isCurrent
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.16)

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.desktops && typeof root.desktops.switchDesktop === "function")
                                root.desktops.switchDesktop(card.modelData.id)
                        }
                    }

                    // Miniature top-panel & bottom-dock chrome inside each 16:9 screen card.
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 3
                        color: card.isCurrent
                            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.65)
                            : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.smallSpacing
                        anchors.topMargin: Kirigami.Units.smallSpacing + 2
                        spacing: Kirigami.Units.smallSpacing * 0.5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing * 0.75

                            Rectangle {
                                implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.25)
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
                                text: card.modelData.name
                                    ? String(card.modelData.name)
                                    : qsTr("Desktop %1").arg((card.modelData.position || 0) + 1)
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
                            Repeater {
                                model: root.windowsByDesktop[String(card.modelData.id)] || []
                                delegate: Rectangle {
                                    required property rect modelData
                                    objectName: "clockDesktopPreviewWindow"
                                    x: preview.offsetX + modelData.x * preview.sceneScale
                                    y: preview.offsetY + modelData.y * preview.sceneScale
                                    width: modelData.width * preview.sceneScale
                                    height: modelData.height * preview.sceneScale
                                    visible: width >= 1 && height >= 1
                                    color: Kirigami.Theme.alternateBackgroundColor
                                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.28)
                                    border.width: 1
                                    radius: Math.min(Kirigami.Units.cornerRadius, height / 4)
                                    Accessible.ignored: true
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            Label {
                                visible: card.isCurrent
                                text: qsTr("Current")
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.highlightColor
                                textFormat: Text.PlainText
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                implicitWidth: Math.round(card.width * 0.34)
                                implicitHeight: 4
                                radius: 2
                                color: card.isCurrent
                                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
                                    : Qt.alpha(Kirigami.Theme.textColor, 0.16)
                            }

                            Item { Layout.fillWidth: true }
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
