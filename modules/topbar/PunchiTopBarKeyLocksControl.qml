// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Keyboard locks, input-method status, and accessibility/dwell-clicking balloon.
ColumnLayout {
    id: root
    property var control: null
    objectName: "topBarKeyLocksControl"
    spacing: Kirigami.Units.smallSpacing

    readonly property bool available: !!(root.control && root.control.available)
    readonly property bool capsLock: !!(root.control && root.control.capsLock)
    readonly property bool numLock: !!(root.control && root.control.numLock)
    readonly property string inputMethodName: root.control && root.control.inputMethodName
        ? String(root.control.inputMethodName) : ""

    function focusFirst(): void {
        if (a11yButton.visible && a11yButton.enabled)
            a11yButton.forceActiveFocus(Qt.PopupFocusReason)
        else if (keyboardButton.visible && keyboardButton.enabled)
            keyboardButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "input-keyboard-symbolic"
            fallback: "input-keyboard"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: (root.capsLock || root.numLock)
                ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            text: qsTr("Keyboard locks & input")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    RowLayout {
        objectName: "topBarKeyLocksRow"
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available

        Rectangle {
            objectName: "topBarCapsLockChip"
            Layout.fillWidth: true
            implicitHeight: capsLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: root.capsLock
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                : Qt.alpha(Kirigami.Theme.textColor, 0.05)
            border.width: 1
            border.color: root.capsLock
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.50)
                : Qt.alpha(Kirigami.Theme.textColor, 0.14)

            Label {
                id: capsLabel
                anchors.centerIn: parent
                text: root.capsLock ? qsTr("Caps Lock: On") : qsTr("Caps Lock: Off")
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: root.capsLock ? Font.DemiBold : Font.Normal
                color: root.capsLock ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            objectName: "topBarNumLockChip"
            Layout.fillWidth: true
            implicitHeight: numLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: root.numLock
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                : Qt.alpha(Kirigami.Theme.textColor, 0.05)
            border.width: 1
            border.color: root.numLock
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.50)
                : Qt.alpha(Kirigami.Theme.textColor, 0.14)

            Label {
                id: numLabel
                anchors.centerIn: parent
                text: root.numLock ? qsTr("Num Lock: On") : qsTr("Num Lock: Off")
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: root.numLock ? Font.DemiBold : Font.Normal
                color: root.numLock ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }
    }

    Label {
        objectName: "topBarKeyLocksUnavailable"
        visible: !root.available
        Layout.fillWidth: true
        text: qsTr("Keyboard lock LEDs are unavailable on this system.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    Label {
        objectName: "topBarInputMethodStatus"
        Layout.fillWidth: true
        text: root.inputMethodName.length > 0
            ? qsTr("Input method: %1 active").arg(root.inputMethodName)
            : qsTr("Input method: no active daemon")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    component ActionRow: ToolButton {
        id: actionRow
        required property string iconName
        required property string iconFallback
        required property string rowText

        Layout.fillWidth: true
        leftPadding: Kirigami.Units.smallSpacing
        rightPadding: Kirigami.Units.smallSpacing
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        Accessible.name: actionRow.rowText
        PunchiPointerCursor {}

        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Item {
                objectName: actionRow.objectName ? actionRow.objectName + "-icon" : ""
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true

                Kirigami.Icon {
                    anchors.fill: parent
                    source: actionRow.iconName
                    fallback: actionRow.iconFallback
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
            }

            Label {
                objectName: actionRow.objectName ? actionRow.objectName + "-label" : ""
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: actionRow.rowText
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                color: Kirigami.Theme.textColor
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        ActionRow {
            id: imButton
            objectName: "topBarInputMethodSettings"
            visible: !!(root.control && root.control.inputMethodConfigAvailable)
            iconName: "preferences-desktop-locale-symbolic"
            iconFallback: "input-keyboard-symbolic"
            rowText: qsTr("Input Method Settings")
            onClicked: if (root.control && typeof root.control.openInputMethodSettings === "function")
                root.control.openInputMethodSettings()
        }

        ActionRow {
            id: a11yButton
            objectName: "topBarDwellClickSettings"
            visible: !!(root.control && root.control.accessibilitySettingsAvailable)
            iconName: "preferences-desktop-accessibility-symbolic"
            iconFallback: "preferences-desktop-accessibility"
            rowText: qsTr("Accessibility & Dwell Clicking")
            onClicked: if (root.control && typeof root.control.openAccessibilitySettings === "function")
                root.control.openAccessibilitySettings()
        }

        ActionRow {
            id: keyboardButton
            objectName: "topBarKeyboardLocksSettings"
            visible: !!(root.control && root.control.keyboardSettingsAvailable)
            iconName: "input-keyboard-symbolic"
            iconFallback: "input-keyboard"
            rowText: qsTr("Keyboard Settings")
            onClicked: if (root.control && typeof root.control.openKeyboardSettings === "function")
                root.control.openKeyboardSettings()
        }
    }
}
