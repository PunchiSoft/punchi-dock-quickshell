// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Vertical 0-100% PunchiSound mode intensity control aligned beside the 6 EQ
// bands and the system Volume column. Stays in place disabled with an em dash
// when Sound mode is Off so the Volume target never shifts horizontally.
ColumnLayout {
    id: root
    objectName: "clockMediaEqIntensitySection"

    property var equalizer: null
    property bool activeMode: false
    property bool controlsEnabled: false
    property int intensity: 50
    property int trackHeight: 84

    readonly property bool interactive: root.controlsEnabled && root.activeMode
    readonly property color accentColor: root.interactive
        ? Kirigami.Theme.positiveTextColor
        : Kirigami.Theme.disabledTextColor

    Layout.alignment: Qt.AlignTop
    spacing: 4

    Label {
        id: intensityValue
        objectName: "clockMediaEqIntensityValue"
        Layout.alignment: Qt.AlignHCenter
        text: root.activeMode ? (root.intensity + "%") : "\u2014"
        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
        color: root.accentColor
        textFormat: Text.PlainText
    }

    Slider {
        id: intensitySlider
        objectName: "clockMediaEqIntensitySlider"
        Layout.alignment: Qt.AlignHCenter
        orientation: Qt.Vertical
        implicitWidth: 28
        implicitHeight: root.trackHeight
        from: 0
        to: 100
        stepSize: 1
        enabled: root.interactive
        value: root.intensity
        Accessible.name: qsTr("Intensity")
        Accessible.description: root.activeMode ? (root.intensity + "%") : qsTr("No effect")

        PunchiPointerCursor {}

        PunchiBalloonTooltip {
            objectName: "clockMediaEqIntensityTooltip"
            targetItem: intensitySlider
            text: root.activeMode
                ? (qsTr("Intensity") + " · " + Math.round(intensitySlider.value) + "%")
                : qsTr("No effect")
            textFormat: Text.PlainText
            visible: (intensitySlider.hovered || intensitySlider.pressed) && root.controlsEnabled
        }

        onMoved: {
            if (root.equalizer && typeof root.equalizer.setIntensity === "function")
                root.equalizer.setIntensity(Math.round(value))
        }

        WheelHandler {
            enabled: root.interactive
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                if (!root.equalizer || typeof root.equalizer.setIntensity !== "function")
                    return
                const step = event.angleDelta.y > 0 ? 5 : -5
                root.equalizer.setIntensity(root.intensity + step)
            }
        }

        background: Item {
            implicitWidth: 28
            implicitHeight: root.trackHeight

            readonly property real fillRatio: root.activeMode
                ? Math.max(0.0, Math.min(1.0, intensitySlider.value / 100.0)) : 0.0

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 6
                height: parent.height
                radius: 3
                color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property real fillH: parent.height * parent.fillRatio
                y: parent.height - fillH
                width: 6
                height: Math.max(0, fillH)
                radius: 3
                opacity: root.interactive ? 1.0 : 0.30
                color: root.accentColor
            }
        }

        handle: Rectangle {
            x: Math.round((intensitySlider.width - width) / 2)
            y: Math.round(intensitySlider.topPadding
                + intensitySlider.visualPosition * (intensitySlider.availableHeight - height))
            implicitWidth: intensitySlider.hovered || intensitySlider.pressed ? 16 : 14
            implicitHeight: implicitWidth
            radius: width / 2
            opacity: root.interactive ? 1.0 : 0.45
            color: root.accentColor
            border.width: intensitySlider.activeFocus || intensitySlider.hovered || intensitySlider.pressed ? 2 : 1
            border.color: intensitySlider.activeFocus || intensitySlider.hovered || intensitySlider.pressed
                ? Kirigami.Theme.textColor : Kirigami.Theme.backgroundColor
        }
    }

    Label {
        objectName: "clockMediaEqEffectLabel"
        Layout.alignment: Qt.AlignHCenter
        text: qsTr("Effect")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        textFormat: Text.PlainText
    }

    Kirigami.Icon {
        Layout.alignment: Qt.AlignHCenter
        source: "preferences-desktop-effects-symbolic"
        fallback: "starred-symbolic"
        implicitWidth: Kirigami.Units.iconSizes.small
        implicitHeight: Kirigami.Units.iconSizes.small
        isMask: true
        color: root.accentColor
        HoverHandler { id: intensityIconHover }
        PunchiBalloonTooltip {
            targetItem: parent
            text: intensitySlider.Accessible.name + " · " + intensitySlider.Accessible.description
            visible: intensityIconHover.hovered
        }
        Accessible.ignored: true
    }
}
