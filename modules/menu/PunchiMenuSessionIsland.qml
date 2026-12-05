// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion

// Session capsule of the compact menu header. It owns the four session intents
// and their capability-disabled states, and only emits a request: the menu window
// forwards it to the shared session service, which reaches the native KDE adapter
// and its own confirmation dialog. The view never calls the adapter.
Rectangle {
    id: root

    required property var sessionActions
    property int controlSize: Kirigami.Units.gridUnit * 2
    property bool motionEnabled: true
    // The compact header absorbs the capsule by scaling its buttons, not the
    // pill itself, as in the reference.
    property real contentScale: 1

    signal actionRequested(string action)

    // The capsule follows the same theme wash as the search island. Its frame is
    // the keyboard-focus affordance; a pointer hover answers with the configured
    // menu motion on the whole capsule instead of a frame.
    property int hoveredButtons: 0
    property int focusedButtons: 0
    readonly property bool pointerHovered: root.hoveredButtons > 0
    readonly property bool highlighted: root.focusedButtons > 0

    readonly property int capsulePadding: Kirigami.Units.smallSpacing
    readonly property int buttonSize: root.controlSize
    readonly property int capsuleWidth: content.implicitWidth + root.capsulePadding * 2
    // The compact header is the single owner of the split/merged state; while the
    // islands are merged the capsule is hidden and its buttons are not reachable.
    readonly property var actionModel: [
        {action: "suspend", icon: "system-suspend", label: qsTr("Suspend")},
        {action: "reboot", icon: "system-reboot", label: qsTr("Restart")},
        {action: "shutdown", icon: "system-shutdown", label: qsTr("Shut Down")},
        {action: "logout", icon: "system-log-out", label: qsTr("Log Out")}
    ]

    implicitWidth: root.capsuleWidth
    implicitHeight: root.controlSize
    radius: height / 2
    // Same elevated material and focus frame as the search island.
    color: Qt.alpha(Qt.tint(Kirigami.Theme.backgroundColor,
        Qt.alpha(Kirigami.Theme.textColor, 0.14)), 0.88)
    // The frame only marks keyboard focus, never a pointer hover.
    border.width: root.highlighted ? 1 : 0
    border.color: Kirigami.Theme.focusColor
    Rectangle {
        objectName: "menuSessionSurfaceOutline"
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.20)
        visible: root.border.width === 0
        Accessible.ignored: true
    }
    Behavior on color {
        enabled: root.motionEnabled
        ColorAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.ease
        }
    }
    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Session actions")

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing / 2
        scale: root.contentScale
        Behavior on scale {
            enabled: root.motionEnabled
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: PunchiMotion.referenceOutCubic
            }
        }

        Repeater {
            model: root.actionModel

            delegate: Controls.ToolButton {
                id: button
                required property var modelData

                objectName: "menuSession" + button.modelData.action
                width: root.buttonSize
                height: root.buttonSize
                // Pushed by its pass-through area: a delegate binding cannot read
                // a sibling that is created after it.
                property bool pointerHovered: false
                display: Controls.AbstractButton.IconOnly
                // The view draws the theme icon itself: the capsule surface is a
                // theme wash, and the disabled glyph must stay legible over it.
                // The painted hover/focus surface stays close to the glyph: a
                // circle the icon size plus one small spacing, centred inside the
                // larger click target. It never paints the style frame.
                background: Rectangle {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                        + Kirigami.Units.smallSpacing * 2
                    height: width
                    radius: width / 2
                    color: button.pointerHovered
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                        : "transparent"
                    border.width: button.activeFocus ? 1 : 0
                    border.color: Kirigami.Theme.focusColor
                }
                contentItem: Kirigami.Icon {
                    source: button.modelData.icon
                    // The session glyphs keep the same size as the search glyph
                    // and stay masked so icon themes with hardcoded fills follow
                    // the active palette in light and dark modes.
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                    isMask: true
                    color: Kirigami.Theme.textColor
                    opacity: button.enabled ? 1.0 : 0.6
                    Accessible.ignored: true
                }
                text: button.modelData.label
                Accessible.name: button.modelData.label
                // Pointer clicks must not leave the keyboard focus ring behind;
                // only Tab/Backtab focus paints it.
                focusPolicy: Qt.TabFocus
                enabled: root.sessionActions !== null
                    && root.sessionActions.canRequest(button.modelData.action) === true
                Controls.ToolTip.visible: button.pointerHovered
                Controls.ToolTip.text: button.text
                Controls.ToolTip.delay: Kirigami.Units.toolTipDelay
                onActiveFocusChanged: root.focusedButtons += button.activeFocus ? 1 : -1
                onClicked: root.actionRequested(button.modelData.action)

                // A pass-through area owns the hand and the hover state without
                // swallowing the button's click or its keyboard focus.
                MouseArea {
                    id: buttonCursor
                    objectName: "menuSessionCursor" + button.modelData.action
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    hoverEnabled: true
                    cursorShape: button.enabled
                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onContainsMouseChanged: {
                        button.pointerHovered = buttonCursor.containsMouse
                        root.hoveredButtons += buttonCursor.containsMouse ? 1 : -1
                    }
                }
            }
        }
    }
}
