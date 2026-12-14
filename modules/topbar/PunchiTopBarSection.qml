// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// A grouped surface with optional pointer coverage for the row's primary action.
// The original button owns keyboard focus and the accessible action.
Rectangle {
    id: root
    default property alias content: sectionColumn.data
    property real padding: Kirigami.Units.smallSpacing
    property real spacing: Kirigami.Units.smallSpacing
    // Wi-Fi and Bluetooth use the whole card, including its padding, as the
    // target that opens their detail. The trailing switch and gear keep their
    // own presses because they sit above this background target.
    property bool interactive: false
    property bool primaryFocused: false
    property bool primaryPressed: false
    property bool pointerEmphasis: true
    property Component backgroundOverlay: null
    signal detailsRequested()
    onPrimaryFocusedChanged: if (root.primaryFocused) root.pointerEmphasis = false
    implicitWidth: sectionColumn.implicitWidth + root.padding * 2
    implicitHeight: sectionColumn.implicitHeight + root.padding * 2
    radius: Kirigami.Units.cornerRadius
    color: Qt.alpha(Kirigami.Theme.alternateBackgroundColor, 0.55)
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
    HoverHandler {
        id: sectionHover
        enabled: root.interactive
        onPointChanged: if (hovered) root.pointerEmphasis = true
    }
    PunchiPopupRowHighlight {
        objectName: "topBarSectionHighlight"
        anchors.fill: parent
        visible: root.interactive
        hovered: sectionHover.hovered && root.pointerEmphasis
        focused: root.primaryFocused && !root.pointerEmphasis
        pressed: sectionPointer.pressed || root.primaryPressed
    }
    MouseArea {
        id: sectionPointer
        anchors.fill: parent
        enabled: root.interactive
        acceptedButtons: Qt.LeftButton
        hoverEnabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.ignored: true
        onClicked: root.detailsRequested()
    }
    Loader {
        anchors.fill: parent
        anchors.margins: 1
        active: root.backgroundOverlay !== null
        sourceComponent: root.backgroundOverlay
        z: 0
    }
    ColumnLayout {
        id: sectionColumn
        z: 1
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: root.spacing
    }
}
