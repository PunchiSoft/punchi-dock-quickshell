// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Compact disclosure header for the shortcut sections. It keeps passive
// summary keycaps, an isolated KDE gear button, keyboard operation and focus.
PunchiSettingsRow {
    id: h
    property string glyph: ""
    property string fallbackGlyph: ""
    property bool showSummary: false
    property string summaryBinding: ""
    property string summaryFallback: ""
    property string summaryLabel: ""
    property string summaryObjectName: ""
    property bool configureButton: false
    property bool configureAvailable: false
    property string helpText: ""
    property string tooltipObjectName: ""
    signal configureRequested()
    Layout.fillWidth: true
    checkable: true
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    showSeparator: true
    Accessible.role: Accessible.Button
    Accessible.checkable: true
    Accessible.checked: h.checked
    Accessible.name: h.text
    Accessible.description: h.helpText.length > 0
        ? h.helpText
        : (h.showSummary
            ? (h.summaryBinding.length > 0
                ? qsTr("%1: %2").arg(h.summaryLabel).arg(h.summaryBinding)
                : h.summaryFallback)
            : "")
    function toggleFromKey(): void {
        if (!h.enabled)
            return
        h.checked = !h.checked
        h.toggled()
    }
    Keys.onSpacePressed: function(event) {
        h.toggleFromKey()
        event.accepted = true
    }
    Keys.onReturnPressed: function(event) {
        h.toggleFromKey()
        event.accepted = true
    }
    Keys.onEnterPressed: function(event) {
        h.toggleFromKey()
        event.accepted = true
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: Item {
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: h.leftPadding
            height: 1
            visible: h.showSeparator
            color: h.hairlineColor
            Accessible.ignored: true
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: Kirigami.Units.cornerRadius
            color: "transparent"
            border.width: 1
            border.color: Kirigami.Theme.highlightColor
            visible: h.visualFocus
            Accessible.ignored: true
        }
    }
    contentItem: Item {
        implicitWidth: headerRow.implicitWidth
        implicitHeight: headerRow.implicitHeight
        RowLayout {
            id: headerRow
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: h.glyph
                fallback: h.fallbackGlyph
                isMask: true
                color: h.checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Accessible.ignored: true
            }
            Label {
                text: h.text
                textFormat: Text.PlainText
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.pixelSize: h.font.pixelSize
                font.bold: h.checked
                color: h.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
            PunchiShortcutKeycaps {
                objectName: h.summaryObjectName
                visible: h.showSummary && !h.checked && h.summaryBinding.length > 0
                shortcutText: h.summaryBinding
                Layout.alignment: Qt.AlignVCenter
            }
            Label {
                visible: h.showSummary && !h.checked && h.summaryBinding.length === 0
                text: h.summaryFallback
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
            ToolButton {
                objectName: h.configureButton ? "openKdeTaskSwitcher" : ""
                visible: h.configureButton
                flat: true
                padding: 0
                display: AbstractButton.IconOnly
                icon.name: "configure"
                icon.width: Kirigami.Units.iconSizes.small
                icon.height: Kirigami.Units.iconSizes.small
                implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
                implicitHeight: implicitWidth
                text: qsTr("Configure in KDE")
                Accessible.name: text
                enabled: h.configureAvailable
                focusPolicy: Qt.TabFocus
                ToolTip.visible: hovered || activeFocus
                ToolTip.text: qsTr("Configure window switcher keyboard shortcuts and behavior in KDE.")
                HoverHandler {
                    enabled: h.configureButton
                    cursorShape: Qt.PointingHandCursor
                }
                onClicked: h.configureRequested()
            }
            Kirigami.Icon {
                source: h.checked ? "arrow-down" : "arrow-right"
                fallback: h.checked ? "go-down" : "go-next"
                isMask: true
                color: Kirigami.Theme.textColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Accessible.ignored: true
            }
        }
        PunchiBalloonTooltip {
            objectName: h.tooltipObjectName
            targetItem: h
            preferredEdge: "top"
            text: h.helpText
            visible: h.helpText.length > 0 && (h.hovered || h.activeFocus)
        }
    }
}
