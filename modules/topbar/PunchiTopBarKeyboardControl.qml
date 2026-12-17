// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Keyboard layout selector balloon: lists configured KWin layouts with one-click
// activation and keeps KDE's Keyboard settings module (kcm_keyboard) one click away.
ColumnLayout {
    id: root
    property var control: null
    property bool reducedMotion: false
    objectName: "topBarKeyboardControl"
    spacing: Kirigami.Units.smallSpacing
    signal settingsRequested()
    signal layoutSelected()

    readonly property var layouts: root.control && Array.isArray(root.control.layouts)
        ? root.control.layouts : []

    function focusFirst(): void {
        for (let i = 0; i < layoutRepeater.count; ++i) {
            const row = layoutRepeater.itemAt(i) as PunchiKeyboardLayoutRow
            if (row && row.enabled && row.isCurrent) {
                row.forceActiveFocus(Qt.PopupFocusReason)
                return
            }
        }
        if (layoutRepeater.count > 0) {
            const first = layoutRepeater.itemAt(0) as PunchiKeyboardLayoutRow
            if (first) {
                first.forceActiveFocus(Qt.PopupFocusReason)
                return
            }
        }
        settingsButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "input-keyboard-symbolic"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            text: qsTr("Keyboard layout")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        ToolButton {
            id: settingsButton
            objectName: "topBarKeyboardSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            Accessible.name: qsTr("Configure keyboard layouts")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Configure Keyboard…")
            onClicked: root.settingsRequested()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Label {
        objectName: "topBarKeyboardUnavailable"
        visible: !(root.control && root.control.available && root.layouts.length > 0)
        Layout.fillWidth: true
        text: qsTr("Keyboard layout service unavailable")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
        visible: !!(root.control && root.control.available && root.layouts.length > 0)

        Repeater {
            id: layoutRepeater
            model: root.layouts
            delegate: PunchiKeyboardLayoutRow {}
        }
    }

    component PunchiKeyboardLayoutRow: AbstractButton {
        id: rowBtn
        required property var modelData
        required property int index
        readonly property int layoutIndex: modelData && modelData.index !== undefined
            ? Number(modelData.index) : index
        readonly property string badgeText: modelData && modelData.badge
            ? String(modelData.badge) : ""
        readonly property string longLabel: modelData && modelData.longName
            ? String(modelData.longName)
            : (modelData && modelData.shortName ? String(modelData.shortName) : "")
        readonly property bool isCurrent: !!(modelData && modelData.current)
        readonly property bool focusVisible: rowBtn.activeFocus && rowBtn.Window.active

        objectName: "topBarKeyboardLayoutRow-" + rowBtn.layoutIndex
        Layout.fillWidth: true
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        padding: Kirigami.Units.smallSpacing
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 2,
            contentRow.implicitHeight + padding * 2)
        Accessible.name: rowBtn.longLabel + (rowBtn.isCurrent ? " (" + qsTr("Active") + ")" : "")
        Accessible.role: Accessible.RadioButton
        Accessible.checked: rowBtn.isCurrent
        Accessible.onPressAction: rowBtn.clicked()

        PunchiPointerCursor {}

        background: Rectangle {
            radius: Kirigami.Units.cornerRadius * 1.5
            color: rowBtn.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                : rowBtn.isCurrent ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                : rowBtn.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.12)
                : "transparent"
            border.width: rowBtn.focusVisible ? 1 : 0
            border.color: Kirigami.Theme.highlightColor

            Behavior on color {
                enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }

        contentItem: RowLayout {
            id: contentRow
            spacing: Kirigami.Units.mediumSpacing

            Rectangle {
                visible: rowBtn.badgeText.length > 0
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Math.max(Kirigami.Units.gridUnit * 2.4,
                    badgeLabel.implicitWidth + Kirigami.Units.mediumSpacing)
                implicitHeight: badgeLabel.implicitHeight + Kirigami.Units.smallSpacing
                radius: Kirigami.Units.cornerRadius
                color: rowBtn.isCurrent
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.08)

                Label {
                    id: badgeLabel
                    anchors.centerIn: parent
                    text: rowBtn.badgeText
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    textFormat: Text.PlainText
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: rowBtn.longLabel
                color: Kirigami.Theme.textColor
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Kirigami.Icon {
                objectName: "topBarKeyboardLayoutActiveIcon"
                visible: rowBtn.isCurrent
                source: "checkmark-symbolic"
                fallback: "emblem-checked"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                isMask: true
                color: Kirigami.Theme.highlightColor
                Accessible.ignored: true
            }
        }

        onClicked: {
            if (root.control && !rowBtn.isCurrent)
                root.control.setLayout(rowBtn.layoutIndex)
            root.layoutSelected()
        }
    }
}
