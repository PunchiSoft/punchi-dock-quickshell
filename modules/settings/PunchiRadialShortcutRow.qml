// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "PunchiRadialShortcutData.js" as ShortcutData

// One read-only window-switcher shortcut action. Bindings are validated as Qt
// sequences or JS arrays; each complete combination is enclosed in a passive
// theme capsule and multiple combinations are separated by a localized "or".
PunchiSettingsRow {
    id: sRow
    property var entries: null
    property string expectedId: ""
    property bool providerReady: false
    property string helpText: ""
    readonly property var resolvedBindings: ShortcutData.rowBindings(
        sRow.providerReady, sRow.entries, sRow.expectedId)
    readonly property bool assigned: sRow.resolvedBindings !== null
        && sRow.resolvedBindings.length > 0
    readonly property string statusText: sRow.resolvedBindings === null
        ? qsTr("Unavailable")
        : (sRow.assigned ? "" : qsTr("Not assigned"))
    readonly property string accessibleText: {
        const conjunction = " " + qsTr("or") + " "
        const value = sRow.assigned
            ? sRow.resolvedBindings.join(conjunction)
            : sRow.statusText
        return qsTr("%1: %2").arg(sRow.text).arg(value)
    }
    readonly property bool compact: sRow.width > 0
        && sRow.width < Kirigami.Units.gridUnit * 26

    Layout.fillWidth: true
    font: Kirigami.Theme.smallFont
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    Accessible.role: Accessible.StaticText
    Accessible.name: sRow.accessibleText
    Accessible.description: sRow.helpText

    component ShortcutGroup: RowLayout {
        id: bindingGroup
        property string bindingText: ""
        property int groupIndex: 0
        property string rowName: ""
        property font rowFont: Kirigami.Theme.smallFont
        spacing: 0
        Item {
            visible: bindingGroup.groupIndex > 0
            Layout.preferredWidth: 44
            Layout.preferredHeight: 1
            Label {
                objectName: bindingGroup.rowName + "-or-" + bindingGroup.groupIndex
                anchors.centerIn: parent
                text: qsTr("or")
                textFormat: Text.PlainText
                font: bindingGroup.rowFont
                color: Qt.alpha(Kirigami.Theme.textColor, 0.82)
                Accessible.ignored: true
            }
        }
        Rectangle {
            objectName: bindingGroup.rowName + "-capsule-" + bindingGroup.groupIndex
            implicitWidth: keycaps.implicitWidth + Kirigami.Units.smallSpacing * 2
            implicitHeight: keycaps.implicitHeight + Kirigami.Units.smallSpacing * 1.5
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.045)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
            Accessible.ignored: true
            PunchiShortcutKeycaps {
                id: keycaps
                anchors.centerIn: parent
                shortcutObjectName: bindingGroup.rowName + "-binding-" + bindingGroup.groupIndex
                shortcutText: bindingGroup.bindingText
            }
        }
    }

    contentItem: Item {
        implicitWidth: rowLayout.implicitWidth
        implicitHeight: rowLayout.implicitHeight
        GridLayout {
            id: rowLayout
            width: parent.width
            columns: sRow.compact ? 1 : 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            Label {
                objectName: sRow.objectName + "-label"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: sRow.compact ? Qt.AlignLeft : Qt.AlignVCenter
                text: sRow.text
                textFormat: Text.PlainText
                elide: sRow.compact ? Text.ElideNone : Text.ElideRight
                wrapMode: sRow.compact ? Text.WordWrap : Text.NoWrap
                font: sRow.font
                color: sRow.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
            Row {
                id: wideBindings
                objectName: sRow.compact ? "" : sRow.objectName + "-bindings"
                visible: !sRow.compact && sRow.assigned
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: !sRow.compact && sRow.assigned && sRow.resolvedBindings !== null
                        ? sRow.resolvedBindings : []
                    delegate: ShortcutGroup {
                        required property string modelData
                        required property int index
                        bindingText: modelData
                        groupIndex: index
                        rowName: sRow.objectName
                        rowFont: sRow.font
                    }
                }
            }
            Flow {
                id: compactBindings
                objectName: sRow.compact ? sRow.objectName + "-bindings" : ""
                visible: sRow.compact && sRow.assigned
                Layout.fillWidth: true
                Layout.preferredHeight: childrenRect.height
                Layout.alignment: Qt.AlignLeft
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: sRow.compact && sRow.assigned && sRow.resolvedBindings !== null
                        ? sRow.resolvedBindings : []
                    delegate: ShortcutGroup {
                        required property string modelData
                        required property int index
                        bindingText: modelData
                        groupIndex: index
                        rowName: sRow.objectName
                        rowFont: sRow.font
                    }
                }
            }
            Label {
                objectName: sRow.objectName + "-status"
                visible: !sRow.assigned
                Layout.fillWidth: sRow.compact
                Layout.alignment: sRow.compact ? Qt.AlignLeft : Qt.AlignRight | Qt.AlignVCenter
                text: sRow.statusText
                textFormat: Text.PlainText
                font: sRow.font
                color: Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }
        }
        PunchiBalloonTooltip {
            objectName: sRow.objectName + "-tooltip"
            targetItem: sRow
            preferredEdge: "top"
            text: sRow.helpText
            visible: sRow.hovered && sRow.helpText.length > 0
        }
    }
}
