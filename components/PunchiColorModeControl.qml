// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Reusable color selector pairing a clickable circular swatch (opening the
// native ColorDialog directly) with an optional clear-to-default action when
// the setting supports an untinted "normal" state.
RowLayout {
    id: root
    property string colorValue: "normal"
    property string label: ""
    property string buttonObjectName: ""
    property string clearObjectName: ""
    property string dialogObjectName: ""
    property color swatchColor: Kirigami.Theme.textColor
    property bool tinted: false
    property bool allowClear: false
    property string clearValue: "normal"
    property bool showHexCode: false

    signal colorSelected(string value)

    readonly property bool customSelected: /^#[0-9a-fA-F]{6}$/.test(root.colorValue)
    readonly property string swatchAccessibleName: root.label.length > 0
        ? qsTr("Choose color for %1").arg(root.label) : qsTr("Choose color")
    readonly property string clearAccessibleName: root.label.length > 0
        ? qsTr("Clear color for %1").arg(root.label) : qsTr("Clear color")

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

    Label {
        visible: root.showHexCode && root.customSelected
        text: root.colorValue.toUpperCase()
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        textFormat: Text.PlainText
        Layout.alignment: Qt.AlignVCenter
    }

    ToolButton {
        id: clearButton
        objectName: root.clearObjectName
        visible: root.allowClear && root.tinted
        enabled: root.enabled
        Layout.alignment: Qt.AlignVCenter
        icon.name: "edit-clear-symbolic"
        icon.width: Kirigami.Units.iconSizes.small
        icon.height: Kirigami.Units.iconSizes.small
        PunchiPointerCursor {}
        Accessible.name: root.clearAccessibleName
        onClicked: root.colorSelected(root.clearValue)
        PunchiBalloonTooltip {
            objectName: root.clearObjectName.length > 0 ? root.clearObjectName + "Tooltip" : ""
            targetItem: clearButton
            text: root.clearAccessibleName
            textFormat: Text.PlainText
            visible: clearButton.hovered && !clearButton.pressed && clearButton.enabled
        }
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

    ColorDialog {
        id: colorDialog
        objectName: root.dialogObjectName.length > 0 ? root.dialogObjectName : ""
        title: root.label.length > 0 ? root.label : qsTr("Choose color")
        onAccepted: root.colorSelected(root.toHexRgb(colorDialog.selectedColor))
    }
}
