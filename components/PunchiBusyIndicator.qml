// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// Passive centered loading primitive wrapping Qt Quick Controls BusyIndicator
// with a static themed fallback for reduced motion or zero theme durations.
// Callers supply waiting state, host activity, motion policy and accessible text.
Item {
    id: root
    property bool waiting: false
    property bool hostActive: true
    property bool reducedMotion: false
    property string statusText: qsTr("Loading")
    property real preferredSize: Kirigami.Units.iconSizes.medium
    property bool highContrastBackplate: false

    // Expose explicit read-only states without creating circular visibility
    // bindings between the wrapper and inner indicator children.
    readonly property bool eligible: root.waiting && root.hostActive
    readonly property bool motionAllowed: !root.reducedMotion && Kirigami.Units.longDuration > 1
    readonly property bool spinning: root.visible && root.motionAllowed
    readonly property bool staticFallbackVisible: root.visible && !root.motionAllowed
    readonly property real availableExtent: {
        const w = root.width > 0 ? root.width : root.preferredSize
        const h = root.height > 0 ? root.height : root.preferredSize
        return Math.min(w, h)
    }
    readonly property real indicatorSize: Math.max(0,
        Math.min(root.preferredSize, root.availableExtent))

    visible: root.eligible
    enabled: false
    implicitWidth: root.preferredSize
    implicitHeight: root.preferredSize
    focus: false
    activeFocusOnTab: false
    Accessible.role: Accessible.Indicator
    Accessible.name: root.statusText
    Accessible.ignored: !root.visible

    Rectangle {
        objectName: "busyBackplate"
        anchors.centerIn: parent
        visible: root.visible && root.highContrastBackplate && root.indicatorSize > 0
        width: root.indicatorSize + Kirigami.Units.smallSpacing * 2
        height: width
        radius: width / 2
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.86)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        Accessible.ignored: true
    }

    BusyIndicator {
        id: spinner
        objectName: "busySpinner"
        anchors.centerIn: parent
        width: root.indicatorSize
        height: root.indicatorSize
        padding: 0
        visible: root.spinning && root.indicatorSize > 0
        running: root.spinning
        enabled: false
        focusPolicy: Qt.NoFocus
        Accessible.ignored: true
    }

    Kirigami.Icon {
        id: staticFallback
        objectName: "busyStaticFallback"
        anchors.centerIn: parent
        width: root.indicatorSize
        height: root.indicatorSize
        visible: root.staticFallbackVisible && root.indicatorSize > 0
        source: "view-refresh-symbolic"
        fallback: "view-refresh"
        isMask: true
        color: Kirigami.Theme.disabledTextColor
        Accessible.ignored: true
    }
}
