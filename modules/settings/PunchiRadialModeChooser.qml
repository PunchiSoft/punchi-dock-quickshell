// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Ring-behavior choices for the window switcher. Selecting a tile edits the
// draft only. Hover, focus and Replay never write a preference. The third cell
// is reserved: it is not a control, takes no focus and stores no value.
ColumnLayout {
    id: root
    property string ringMode: "fixed"
    property int capacity: 8
    property string sizeMode: "normal"
    property string hoverAnimation: "radialHop"
    property bool showTitle: true
    property bool showDots: true
    property bool motionEnabled: true
    signal ringModeRequested(string mode)

    readonly property string fixedHelp: qsTr("Windows stay in place while the selection changes.")
    readonly property string orbitHelp: qsTr("The ring rotates with the keyboard or the mouse wheel. The pointer holds the ring still.")
    readonly property bool animate: motionEnabled && Kirigami.Units.shortDuration > 0
    readonly property real contentWidth: Math.max(0, width - Kirigami.Units.largeSpacing * 2)
    readonly property int columnCount: columnsFor(contentWidth)
    readonly property real cellWidth: columnCount <= 1
        ? contentWidth
        : Math.max(1, Math.floor((contentWidth - Kirigami.Units.smallSpacing * (columnCount - 1)) / columnCount))

    width: parent ? parent.width : implicitWidth
    spacing: Kirigami.Units.smallSpacing

    function play(): void {
        fixedTile.play()
        orbitTile.play()
    }
    function columnsFor(available: real): int {
        // 766 fits three previews, 550 keeps two with the reservation below,
        // and 418 stacks every choice. The cuts sit between those widths.
        return available >= 640 ? 3 : available >= 460 ? 2 : 1
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Label {
            text: qsTr("Ring behavior")
            font.bold: true
            Layout.fillWidth: true
            elide: Text.ElideRight
            Accessible.ignored: true
        }
        Button {
            objectName: "radialModeReplay"
            text: qsTr("Replay")
            icon.name: "view-refresh"
            display: AbstractButton.TextBesideIcon
            enabled: root.animate
            Accessible.name: qsTr("Replay")
            onClicked: root.play()
        }
    }

    GridLayout {
        id: grid
        objectName: "radialModeGrid"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        columns: root.columnCount
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        PunchiRadialModeTile {
            id: fixedTile
            objectName: "radialModeFixed"
            orbit: false
            selected: root.ringMode !== "rotating"
            helpText: root.fixedHelp
            capacity: root.capacity
            sizeMode: root.sizeMode
            hoverAnimation: root.hoverAnimation
            showTitle: root.showTitle
            showDots: root.showDots
            motionEnabled: root.motionEnabled
            Layout.fillWidth: true
            Layout.preferredWidth: root.cellWidth
            Layout.maximumWidth: root.cellWidth
            KeyNavigation.right: orbitTile
            KeyNavigation.down: orbitTile
            KeyNavigation.tab: orbitTile
            onClicked: if (root.ringMode !== "fixed") root.ringModeRequested("fixed")
        }
        PunchiRadialModeTile {
            id: orbitTile
            objectName: "radialModeOrbit"
            orbit: true
            selected: root.ringMode === "rotating"
            helpText: root.orbitHelp
            capacity: root.capacity
            sizeMode: root.sizeMode
            hoverAnimation: root.hoverAnimation
            showTitle: root.showTitle
            showDots: root.showDots
            motionEnabled: root.motionEnabled
            Layout.fillWidth: true
            Layout.preferredWidth: root.cellWidth
            Layout.maximumWidth: root.cellWidth
            KeyNavigation.left: fixedTile
            KeyNavigation.up: fixedTile
            KeyNavigation.backtab: fixedTile
            onClicked: if (root.ringMode !== "rotating") root.ringModeRequested("rotating")
        }
        Item {
            id: reserved
            objectName: "radialModeReserved"
            Layout.columnSpan: root.columnCount === 2 ? 2 : 1
            Layout.fillWidth: true
            Layout.preferredWidth: root.columnCount === 2 ? root.contentWidth : root.cellWidth
            Layout.maximumWidth: root.columnCount === 2 ? root.contentWidth : root.cellWidth
            Layout.minimumHeight: root.columnCount === 3
                ? fixedTile.implicitHeight : Kirigami.Units.gridUnit * 4
            activeFocusOnTab: false
            Accessible.role: Accessible.StaticText
            Accessible.name: reservedTitle.text + ". " + reservedNote.text
            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.4)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                Accessible.ignored: true
            }
            Item {
                anchors.centerIn: parent
                width: Math.min(parent.width * 0.72, Kirigami.Units.gridUnit * 8)
                height: width
                visible: root.columnCount === 3
                Repeater {
                    model: 24
                    delegate: Rectangle {
                        required property int index
                        readonly property real theta: index * Math.PI / 12
                        readonly property real ring: (parent ? parent.width : 0) * 0.38
                        width: 3
                        height: 3
                        radius: 1.5
                        x: (parent ? parent.width : 0) / 2 + ring * Math.cos(theta) - width / 2
                        y: (parent ? parent.height : 0) / 2 + ring * Math.sin(theta) - height / 2
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.33)
                        Accessible.ignored: true
                    }
                }
                Label {
                    anchors.centerIn: parent
                    text: "···"
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.8
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.55)
                    Accessible.ignored: true
                }
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Kirigami.Units.smallSpacing
                width: parent.width - Kirigami.Units.largeSpacing
                spacing: 2
                Label {
                    id: reservedTitle
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: qsTr("Next design")
                    font.bold: true
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.72)
                    Accessible.ignored: true
                }
                Label {
                    id: reservedNote
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: qsTr("Reserved space")
                    font: Kirigami.Theme.smallFont
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.62)
                    Accessible.ignored: true
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            source: "dialog-information"
            fallback: "help-about"
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Layout.alignment: Qt.AlignTop
            Accessible.ignored: true
        }
        Label {
            objectName: "radialModeDescription"
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: root.ringMode === "rotating" ? root.orbitHelp : root.fixedHelp
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
        }
    }
}
