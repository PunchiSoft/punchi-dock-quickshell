// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion

// Search entry of the menu header. It owns its frame, its clear affordance and
// its accessible name, so the header only positions it.
Controls.TextField {
    id: root

    objectName: "menuSearchField"
    property bool motionEnabled: true
    // The compact menu header draws the island frame around this entry, so the
    // field keeps only its contents. The inset leaves room for the split control
    // the compact header overlays on the right edge.
    property bool frameless: false
    property real trailingInset: 0
    // The compact island draws one search glyph for both states, so the entry
    // must not paint a second one that could differ in size or position.
    property bool showIcon: true

    readonly property bool frameActive: root.activeFocus || root.hovered
    readonly property color restingSurfaceColor: Qt.alpha(
        Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.textColor, 0.14)), 0.88)
    readonly property color frameColor: root.frameActive
        ? Qt.alpha(Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.24)), 0.92)
        : root.restingSurfaceColor

    signal cleared()

    placeholderText: qsTr("Search applications…")
    Accessible.name: qsTr("Search applications")
    selectByMouse: true
    leftPadding: Kirigami.Units.gridUnit * 2
    rightPadding: Kirigami.Units.gridUnit * 2.4 + root.trailingInset
    verticalAlignment: TextInput.AlignVCenter
    font: Kirigami.Theme.defaultFont
    color: Kirigami.Theme.textColor
    placeholderTextColor: Qt.alpha(Kirigami.Theme.textColor, 0.65)
    background: Rectangle {
        objectName: "menuSearchFieldBackground"
        radius: root.frameless ? 0 : height / 2
        color: root.frameless ? "transparent" : root.frameColor
        border.width: root.frameless ? 0 : 1
        border.color: root.activeFocus
            ? Kirigami.Theme.focusColor
            : Qt.alpha(Kirigami.Theme.textColor, 0.20)
        Behavior on color {
            enabled: root.motionEnabled && !root.frameless
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.ease
            }
        }
    }
    Kirigami.Icon {
        objectName: "menuSearchGlyph"
        anchors.left: parent.left
        anchors.leftMargin: Kirigami.Units.smallSpacing
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showIcon
        width: Kirigami.Units.iconSizes.small
        height: Kirigami.Units.iconSizes.small
        roundToIconSize: true
        source: "system-search-symbolic"
        isMask: true
        color: Kirigami.Theme.textColor
        Accessible.ignored: true
    }
    Controls.ToolButton {
        objectName: "menuSearchClear"
        anchors.right: parent.right
        anchors.rightMargin: Kirigami.Units.smallSpacing / 2 + root.trailingInset
        anchors.verticalCenter: parent.verticalCenter
        width: Kirigami.Units.gridUnit * 1.6
        height: width
        // Icon-only by contract: at 1.6 gridUnit wide the control cannot hold a
        // "Clear search" label, and the KDE desktop style paints a
        // text-beside-icon button outside its own bounds, which leaked the tail
        // of that label into the search pill. The text stays as the accessible
        // name; the glyph carries the affordance.
        padding: 0
        display: Controls.AbstractButton.IconOnly
        contentItem: Kirigami.Icon {
            objectName: "menuSearchClearGlyph"
            anchors.centerIn: parent
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            source: "edit-clear-symbolic"
            isMask: true
            color: Kirigami.Theme.textColor
            Accessible.ignored: true
        }
        visible: root.text.length > 0
        text: qsTr("Clear search")
        Accessible.name: qsTr("Clear search")
        onClicked: root.cleared()
    }
}
