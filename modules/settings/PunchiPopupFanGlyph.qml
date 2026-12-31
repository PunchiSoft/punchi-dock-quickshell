// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami

// Minimal symbolic glyph echoing the real folder-fan geometry: three curved
// pill-and-icon rows radiating gently upward without needing a custom SVG asset.
Item {
    id: root
    property color color: Kirigami.Theme.textColor
    implicitWidth: Kirigami.Units.iconSizes.small
    implicitHeight: Kirigami.Units.iconSizes.small

    Repeater {
        model: [
            { yFrac: 0.72, xShift: 0.0, angle: 0, barW: 0.54 },
            { yFrac: 0.46, xShift: 0.08, angle: 6, barW: 0.56 },
            { yFrac: 0.19, xShift: 0.20, angle: 13, barW: 0.50 }
        ]
        Item {
            id: row
            required property var modelData
            x: root.width * (0.08 + modelData.xShift)
            y: root.height * modelData.yFrac
            width: root.width * 0.78
            height: Math.max(2, Math.round(root.height * 0.14))
            transform: Rotation {
                origin.x: row.width
                origin.y: row.height / 2
                angle: row.modelData.angle
            }
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(3, Math.round(row.width * row.modelData.barW))
                height: Math.max(1.5, row.height * 0.72)
                radius: height / 2
                color: root.color
                antialiasing: true
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(2.5, Math.round(root.height * 0.16))
                height: width
                radius: width / 2
                color: root.color
                antialiasing: true
            }
        }
    }
}
