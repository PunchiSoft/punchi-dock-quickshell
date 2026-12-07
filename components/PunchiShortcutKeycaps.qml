// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../config/PunchiShortcutTokens.js" as ShortcutTokens

// Passive keycap pills joined by '+' separators representing a KDE global
// shortcut sequence (such as Meta+B). Preserves per-cap object names when set.
RowLayout {
    id: root
    objectName: root.shortcutObjectName
    property string shortcutText: ""
    property string shortcutObjectName: ""
    property bool activeEnabled: true
    property bool highlightPulse: false

    readonly property string text: root.shortcutText
    readonly property var shortcutTokens: ShortcutTokens.tokenize(root.shortcutText)

    function triggerPulse(): void {
        if (Kirigami.Units.longDuration <= 0)
            return
        pulseSequence.restart()
    }

    visible: root.shortcutTokens.length > 0
    spacing: 2
    Accessible.ignored: true

    SequentialAnimation {
        id: pulseSequence
        PropertyAnimation {
            target: root
            property: "highlightPulse"
            to: true
            duration: 1
        }
        PauseAnimation {
            duration: Math.max(120, Kirigami.Units.shortDuration)
        }
        PropertyAnimation {
            target: root
            property: "highlightPulse"
            to: false
            duration: 1
        }
    }

    Repeater {
        model: root.shortcutTokens
        delegate: RowLayout {
            id: tokenGroup
            required property var modelData
            required property int index
            spacing: 2

            Label {
                objectName: root.shortcutObjectName
                    ? root.shortcutObjectName + "-plus-" + tokenGroup.index : ""
                visible: tokenGroup.index > 0
                text: "+"
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.alignment: Qt.AlignVCenter
            }

            Rectangle {
                objectName: root.shortcutObjectName
                    ? root.shortcutObjectName + "-cap-" + tokenGroup.index : ""
                implicitWidth: Math.max(Kirigami.Units.gridUnit * 1.25,
                    tokenContent.implicitWidth + Kirigami.Units.smallSpacing * 1.5)
                implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.1,
                    tokenContent.implicitHeight + 2)
                radius: Kirigami.Units.cornerRadius
                color: root.highlightPulse
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                border.width: 1
                border.color: root.highlightPulse
                    ? Kirigami.Theme.highlightColor
                    : Qt.alpha(Kirigami.Theme.textColor, 0.22)
                Layout.alignment: Qt.AlignVCenter

                Item {
                    id: tokenContent
                    anchors.centerIn: parent
                    implicitWidth: tokenGroup.modelData.kind === "icon"
                        ? capIcon.implicitWidth : capLabel.implicitWidth
                    implicitHeight: tokenGroup.modelData.kind === "icon"
                        ? capIcon.implicitHeight : capLabel.implicitHeight
                    width: implicitWidth
                    height: implicitHeight

                    Kirigami.Icon {
                        id: capIcon
                        visible: tokenGroup.modelData.kind === "icon"
                        source: tokenGroup.modelData.iconName || ""
                        implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 0.85)
                        implicitHeight: implicitWidth
                        width: implicitWidth
                        height: implicitHeight
                        color: root.highlightPulse
                            ? Kirigami.Theme.highlightColor
                            : (root.activeEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
                    }

                    Label {
                        id: capLabel
                        visible: tokenGroup.modelData.kind !== "icon"
                        text: tokenGroup.modelData.label || ""
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: root.highlightPulse
                            ? Kirigami.Theme.highlightColor
                            : (root.activeEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
                    }
                }
            }
        }
    }
}
