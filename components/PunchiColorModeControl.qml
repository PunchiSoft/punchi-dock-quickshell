// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Reusable color selector pairing a clickable circular swatch (opening the
// native ColorDialog directly) with a ComboBox of preset tokens plus Custom.
RowLayout {
    id: root
    property string colorValue: "normal"
    property string label: ""
    property var presetOptions: []
    property string buttonObjectName: ""
    property string comboObjectName: ""
    property color swatchColor: Kirigami.Theme.textColor
    property bool tinted: false

    signal colorSelected(string value)

    readonly property bool customSelected: /^#[0-9a-fA-F]{6}$/.test(root.colorValue)
    readonly property int selectedComboIndex: {
        for (let i = 0; i < root.presetOptions.length; ++i) {
            if (root.presetOptions[i].value === root.colorValue) return i
        }
        return root.customSelected ? root.presetOptions.length : 0
    }
    readonly property var comboModel: root.presetOptions.map(option => option.text)
        .concat([qsTr("Custom")])
    readonly property string swatchAccessibleName: root.label.length > 0
        ? qsTr("Choose color for %1").arg(root.label) : qsTr("Choose color")

    spacing: Kirigami.Units.smallSpacing

    function toHexRgb(c): string {
        const byteHex = value => Math.max(0, Math.min(255, Math.round(value * 255)))
            .toString(16).padStart(2, "0")
        return "#" + byteHex(c.r) + byteHex(c.g) + byteHex(c.b)
    }

    function openDialog(): void {
        if (!root.enabled) return
        colorDialog.selectedColor = root.tinted ? root.swatchColor : Kirigami.Theme.highlightColor
        colorDialog.open()
    }

    RoundButton {
        id: swatchButton
        objectName: root.buttonObjectName
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: Math.max(Kirigami.Units.iconSizes.medium, Math.round(Kirigami.Units.gridUnit * 1.35))
        implicitHeight: implicitWidth
        padding: 0
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        hoverEnabled: true
        enabled: root.enabled
        PunchiPointerCursor {}
        Accessible.name: root.swatchAccessibleName
        Accessible.role: Accessible.Button
        onClicked: root.openDialog()
        background: Rectangle {
            radius: width / 2
            color: root.tinted
                ? root.swatchColor
                : Qt.alpha(Kirigami.Theme.textColor, swatchButton.hovered ? 0.24 : 0.16)
            border.width: swatchButton.visualFocus ? 2 : (swatchButton.hovered ? 2 : 1)
            border.color: swatchButton.visualFocus
                ? Kirigami.Theme.focusColor
                : (swatchButton.hovered
                    ? Kirigami.Theme.highlightColor
                    : (root.tinted
                        ? Kirigami.ColorUtils.linearInterpolation(
                            root.swatchColor, Kirigami.Theme.textColor, 0.28)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.35)))
            opacity: root.enabled ? 1.0 : 0.45
        }
        contentItem: Item {}
        PunchiBalloonTooltip {
            objectName: root.buttonObjectName.length > 0 ? root.buttonObjectName + "Tooltip" : ""
            targetItem: swatchButton
            text: root.swatchAccessibleName
            textFormat: Text.PlainText
            visible: swatchButton.hovered && !swatchButton.pressed && root.enabled
        }
    }

    ComboBox {
        id: modeCombo
        objectName: root.comboObjectName
        PunchiPointerCursor {}
        Accessible.name: root.label
        enabled: root.enabled
        model: root.comboModel
        currentIndex: root.selectedComboIndex
        onActivated: function(selectedIndex) {
            if (selectedIndex >= 0 && selectedIndex < root.presetOptions.length) {
                root.colorSelected(root.presetOptions[selectedIndex].value)
            } else {
                root.openDialog()
            }
        }
    }

    ColorDialog {
        id: colorDialog
        objectName: root.comboObjectName.length > 0 ? root.comboObjectName + "Dialog" : ""
        title: root.label.length > 0 ? root.label : qsTr("Choose color")
        onAccepted: root.colorSelected(root.toHexRgb(colorDialog.selectedColor))
        onRejected: modeCombo.currentIndex = root.selectedComboIndex
    }

    onSelectedComboIndexChanged: modeCombo.currentIndex = root.selectedComboIndex
}
