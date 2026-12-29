// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Read-only shortcut bindings (all active bindings, genuine unassigned state,
// and unavailable provider reported distinctly) plus collapsible advanced
// details for alternative shortcuts and observable KWin [TabBox] behavior.
ColumnLayout {
    id: root
    property var shortcutHints: null
    property var tabBoxBehavior: ({})
    property bool advancedExpanded: false
    spacing: 0

    function entryFor(list: var, id: string): var {
        if (!Array.isArray(list))
            return null
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].id === id)
                return list[i]
        }
        return null
    }

    function modeLabel(kind: string, value: int): string {
        switch (kind) {
        case "switching":
            return value === 1 ? qsTr("Stacking order") : qsTr("Recently used")
        case "applications":
            return value === 1 ? qsTr("One window per application") : qsTr("All windows")
        case "desktop":
            return value === 0 ? qsTr("All desktops") : qsTr("Current desktop")
        case "activities":
            return value === 0 ? qsTr("All activities") : qsTr("Current activity")
        case "minimized":
            return value === 1 ? qsTr("Excluded") : qsTr("Included")
        case "multiScreen":
            return value === 1 ? qsTr("Active screen") : qsTr("All screens")
        case "orderMinimized":
            return value === 1 ? qsTr("After visible windows") : qsTr("Mixed with visible windows")
        }
        return ""
    }

    readonly property var mainRows: [
        {id: "forward", label: qsTr("Next window")},
        {id: "reverse", label: qsTr("Previous window")},
        {id: "currentAppForward", label: qsTr("Next window of current app")},
        {id: "currentAppReverse", label: qsTr("Previous window of current app")}
    ]
    readonly property var altRows: [
        {id: "altForward", label: qsTr("Next window (alternative)")},
        {id: "altReverse", label: qsTr("Previous window (alternative)")},
        {id: "altCurrentAppForward", label: qsTr("Next window of current app (alternative)")},
        {id: "altCurrentAppReverse", label: qsTr("Previous window of current app (alternative)")}
    ]
    readonly property var mainList: root.shortcutHints !== null
        ? root.shortcutHints.windowSwitcherMainShortcuts : []
    readonly property var altList: root.shortcutHints !== null
        ? root.shortcutHints.windowSwitcherAlternativeShortcuts : []

    component ShortcutRow: PunchiSettingsRow {
        id: sRow
        property var entry: null
        readonly property bool isAvailable: root.shortcutHints !== null
            && root.shortcutHints.providerAvailable === true
            && sRow.entry !== null && sRow.entry.available === true
        readonly property var bindings: sRow.isAvailable && Array.isArray(sRow.entry.bindings)
            ? sRow.entry.bindings : []
        readonly property bool isAssigned: sRow.isAvailable && sRow.bindings.length > 0

        Layout.fillWidth: true
        font: Kirigami.Theme.smallFont

        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: sRow.bindings
                delegate: PunchiShortcutKeycaps {
                    required property string modelData
                    shortcutText: modelData
                }
            }
            Label {
                visible: !sRow.isAssigned
                text: sRow.isAvailable ? qsTr("Not assigned") : qsTr("Unavailable")
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
        }
    }

    Repeater {
        model: root.mainRows
        delegate: ShortcutRow {
            required property var modelData
            required property int index
            objectName: "radialMainShortcut-" + modelData.id
            text: modelData.label
            entry: root.entryFor(root.mainList, modelData.id)
            showSeparator: index < root.mainRows.length - 1 || root.advancedExpanded
        }
    }

    ItemDelegate {
        id: advancedToggle
        objectName: "windowsRadialAdvancedToggle"
        Layout.fillWidth: true
        checkable: true
        checked: root.advancedExpanded
        onToggled: root.advancedExpanded = checked
        leftPadding: Kirigami.Units.largeSpacing
        rightPadding: Kirigami.Units.largeSpacing
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        Accessible.name: qsTr("Advanced details")
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: root.advancedExpanded ? "arrow-down" : "arrow-right"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Accessible.ignored: true
            }
            Label {
                text: qsTr("Advanced details")
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                Layout.fillWidth: true
            }
        }
    }

    ColumnLayout {
        id: advancedSection
        objectName: "windowsRadialAdvancedSection"
        visible: root.advancedExpanded
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            model: root.altRows
            delegate: ShortcutRow {
                required property var modelData
                required property int index
                objectName: "radialAltShortcut-" + modelData.id
                text: modelData.label
                entry: root.entryFor(root.altList, modelData.id)
                showSeparator: true
            }
        }

        ColumnLayout {
            id: behaviorSummary
            objectName: "windowsRadialBehaviorSummary"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: qsTr("KDE window switcher behavior")
                textFormat: Text.PlainText
                font.weight: Font.Medium
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
            Label {
                Layout.fillWidth: true
                visible: root.tabBoxBehavior && Object.keys(root.tabBoxBehavior).length > 0
                text: {
                    const b = root.tabBoxBehavior || {}
                    const parts = []
                    if (b.switchingMode !== undefined)
                        parts.push(qsTr("Order: %1").arg(root.modeLabel("switching", Number(b.switchingMode))))
                    if (b.desktopMode !== undefined)
                        parts.push(qsTr("Desktops: %1").arg(root.modeLabel("desktop", Number(b.desktopMode))))
                    if (b.activitiesMode !== undefined)
                        parts.push(qsTr("Activities: %1").arg(root.modeLabel("activities", Number(b.activitiesMode))))
                    if (b.multiScreenMode !== undefined)
                        parts.push(qsTr("Screens: %1").arg(root.modeLabel("multiScreen", Number(b.multiScreenMode))))
                    if (b.minimizedMode !== undefined)
                        parts.push(qsTr("Minimized: %1").arg(root.modeLabel("minimized", Number(b.minimizedMode))))
                    if (b.applicationsMode !== undefined)
                        parts.push(qsTr("Grouping: %1").arg(root.modeLabel("applications", Number(b.applicationsMode))))
                    if (b.highlightWindows !== undefined)
                        parts.push(b.highlightWindows ? qsTr("Highlight: On") : qsTr("Highlight: Off"))
                    if (b.showTabBox !== undefined)
                        parts.push(b.showTabBox ? qsTr("Display: On") : qsTr("Display: Off"))
                    if (b.delayTime !== undefined)
                        parts.push(qsTr("Delay: %1 ms").arg(Number(b.delayTime)))
                    return parts.join(" · ")
                }
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
        }
    }
}
