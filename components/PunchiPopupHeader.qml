// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// Title row of a container popup: optional back button, symmetrically centred
// title, and the user's Plasma/Aurorae close control (falling back to a
// monochrome window-close-symbolic glyph when no decoration is available).
// The arc has no card to carry this chrome, so containers hide it in fan mode.
Item {
    id: root
    property string title: ""
    property bool canGoBack: false
    property bool textShadow: false
    // Resolved by the caller in modules/ (components/ cannot import adapters/kde).
    property string decorationImagePath: ""
    property size decorationButtonSize: Qt.size(16, 16)
    signal backRequested()
    signal closeRequested()
    readonly property real sideReserve: Math.max(
        back.visible ? back.width : 0, closeButton.width)
    implicitHeight: Math.max(back.implicitHeight, closeButton.implicitHeight)
    function focusFirst(): void {
        if (back.visible) back.forceActiveFocus(Qt.PopupFocusReason)
        else closeButton.forceActiveFocus(Qt.PopupFocusReason)
    }
    ToolButton {
        id: back
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        objectName: "folderBack"
        text: qsTr("Back"); icon.name: "go-previous"
        display: AbstractButton.IconOnly
        visible: root.canGoBack
        enabled: visible
        Accessible.name: text
        HoverHandler {
            objectName: "folderBackCursor"
            enabled: back.enabled
            cursorShape: Qt.PointingHandCursor
        }
        onClicked: root.backRequested()
    }
    PunchiPopupShadowLabel {
        anchors.centerIn: parent
        objectName: "folderPopupTitle"
        shadowEnabled: root.textShadow
        width: Math.max(0, root.width - root.sideReserve * 2
            - Kirigami.Units.largeSpacing)
        text: root.title
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        font.weight: Font.DemiBold
        font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
    }
    PunchiDecorationButton {
        id: closeButton
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        objectName: "folderClose"
        role: "close"
        decorationImagePath: root.decorationImagePath
        decorationButtonSize: root.decorationButtonSize
        activePointerStates: true
        fallbackIconName: "window-close-symbolic"
        text: qsTr("Close")
        Accessible.name: text
        HoverHandler {
            objectName: "folderCloseCursor"
            cursorShape: Qt.PointingHandCursor
        }
        onClicked: root.closeRequested()
    }
}
