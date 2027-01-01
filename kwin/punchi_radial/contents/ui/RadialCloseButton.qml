// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PlasmaComponents3

// Standalone close button matching PunchiDecorationButton.qml: renders the
// active Aurorae decoration's close.svg when available and falls back to a
// crisp theme-aware circular window-close button otherwise.
ToolButton {
    id: root

    property string decorationImagePath: ""
    property size decorationButtonSize: Qt.size(16, 16)
    property string tooltipText: ""
    // Counter-rotation so the glyph stays upright while the sector moves.
    property real contentAngle: 0

    readonly property bool usingDecoration: themedGlyph.imagePath.length > 0
        && themedGlyph.hasElementPrefix("active")

    padding: 0
    display: AbstractButton.IconOnly
    hoverEnabled: true
    HoverHandler { cursorShape: Qt.PointingHandCursor; blocking: false }
    activeFocusOnTab: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: root.tooltipText
    PlasmaComponents3.ToolTip.visible: root.hovered || root.activeFocus
    PlasmaComponents3.ToolTip.text: root.tooltipText

    // Fallback circular backdrop: only painted when no compatible Aurorae
    // decoration button is detected so the icon stays legible on any surface.
    background: Rectangle {
        id: fallbackBackdrop
        objectName: "radialCloseFallbackBackdrop"
        radius: width / 2
        visible: !root.usingDecoration
        color: root.down
            ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.24)
            : (root.hovered
                ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.14)
                : Qt.alpha(Kirigami.Theme.backgroundColor, 0.90))
        border.width: 1
        border.color: (root.hovered || root.down)
            ? Kirigami.Theme.negativeTextColor
            : Qt.alpha(Kirigami.Theme.textColor, 0.30)
        Accessible.ignored: true
    }

    contentItem: Item {
        id: closeContent
        transform: Rotation {
            origin.x: closeContent.width / 2
            origin.y: closeContent.height / 2
            angle: root.contentAngle
        }

        KSvg.FrameSvgItem {
            id: themedGlyph
            objectName: "radialCloseDecorationGlyph"
            anchors.centerIn: parent
            width: Math.min(parent.width, Math.max(12, root.decorationButtonSize.width))
            height: Math.min(parent.height, Math.max(12, root.decorationButtonSize.height))
            imagePath: root.decorationImagePath
            enabledBorders: KSvg.FrameSvg.NoBorder
            visible: root.usingDecoration
            prefix: {
                if (!root.enabled)
                    return ["deactivated", "inactive", "active"]
                if (root.down)
                    return ["pressed", "pressed-inactive", "active"]
                if (root.hovered)
                    return ["hover", "hover-inactive", "active"]
                return ["active"]
            }
            Accessible.ignored: true
        }

        Kirigami.Icon {
            id: fallbackGlyph
            objectName: "radialCloseFallbackGlyph"
            anchors.centerIn: parent
            width: Math.max(12, Math.round(parent.width * 0.6))
            height: width
            source: "window-close"
            fallback: "window-close-symbolic"
            color: (root.hovered || root.down)
                ? Kirigami.Theme.negativeTextColor
                : Kirigami.Theme.textColor
            visible: !root.usingDecoration
            Accessible.ignored: true
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: width / 2
        border.width: 2
        border.color: Kirigami.Theme.highlightColor
        visible: root.visualFocus
        Accessible.ignored: true
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
}
