// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    required property int percent
    property real minimumHeight: Kirigami.Units.gridUnit * 1.05
    property bool emphasized: false
    readonly property real labelHeight: label.implicitHeight
    readonly property string displayText: label.text

    implicitWidth: chipRow.implicitWidth + Kirigami.Units.smallSpacing * 2
    implicitHeight: Math.max(root.minimumHeight, root.labelHeight + 2)
    radius: height / 2
    color: Qt.alpha(Kirigami.Theme.highlightColor, root.emphasized ? 0.24 : 0.14)
    Accessible.ignored: true

    TextMetrics {
        id: fullLabel
        font: label.font
        text: qsTr("%1%").arg(100)
    }

    TextMetrics {
        id: digitWidth
        font: label.font
        text: "000%"
    }

    Row {
        id: chipRow
        anchors.centerIn: parent
        spacing: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))

        Rectangle {
            width: 6
            height: 6
            radius: 3
            anchors.verticalCenter: parent.verticalCenter
            color: Kirigami.Theme.highlightColor
            Accessible.ignored: true
        }

        Label {
            id: label
            text: root.percent >= 0 ? qsTr("%1%").arg(root.percent) : ""
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignRight
            width: Math.ceil(Math.max(implicitWidth, fullLabel.advanceWidth, digitWidth.advanceWidth))
            Accessible.ignored: true
        }
    }
}
