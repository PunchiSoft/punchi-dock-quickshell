// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "PunchiRadialShortcutData.js" as ShortcutData

// Compact, read-only shortcut disclosures: a single keyboard header with the
// forward summary and KDE gear, nested alternative switcher actions and an
// independent KDE behavior disclosure. All sections start collapsed.
ColumnLayout {
    id: root
    property var shortcutHints: null
    property var tabBoxBehavior: ({})
    property bool shortcutsExpanded: false
    property bool alternativesExpanded: false
    property bool behaviorExpanded: false
    property bool configureAvailable: false
    signal configureRequested()
    spacing: 0

    readonly property bool providerReady: root.shortcutHints !== null
        && root.shortcutHints.providerAvailable === true
    readonly property string generalShortcutHelp: qsTr("Switch between open windows.")
    readonly property string currentAppShortcutHelp: qsTr("Switch between windows of the same application.")
    readonly property string advancedHelp: qsTr("KDE lets you configure a second window switcher with its own shortcuts.")
    readonly property string readErrorText: qsTr("Could not read the KDE keyboard shortcuts. Try again later.")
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
        ? root.shortcutHints.windowSwitcherMainShortcuts : null
    readonly property var altList: root.shortcutHints !== null
        ? root.shortcutHints.windowSwitcherAlternativeShortcuts : null
    readonly property var forwardBindings: ShortcutData.rowBindings(
        root.providerReady, root.mainList, "forward")
    readonly property string forwardSummaryBinding: root.forwardBindings !== null
        && root.forwardBindings.length > 0 ? root.forwardBindings[0] : ""
    readonly property string forwardSummaryFallback: root.forwardBindings === null
        ? qsTr("Unavailable") : qsTr("Not assigned")
    readonly property bool hasMultipleVisibleBindings: {
        if (!root.shortcutsExpanded)
            return false
        for (let i = 0; i < root.mainRows.length; ++i) {
            const bindings = ShortcutData.rowBindings(root.providerReady, root.mainList,
                root.mainRows[i].id)
            if (bindings !== null && bindings.length > 1)
                return true
        }
        if (root.alternativesExpanded) {
            for (let i = 0; i < root.altRows.length; ++i) {
                const bindings = ShortcutData.rowBindings(root.providerReady, root.altList,
                    root.altRows[i].id)
                if (bindings !== null && bindings.length > 1)
                    return true
            }
        }
        return false
    }
    readonly property var behaviorRows: {
        const b = root.tabBoxBehavior || {}
        const rows = []
        if (b.switchingMode !== undefined)
            rows.push({key: "order", label: qsTr("Order"), value: root.modeLabel("switching", Number(b.switchingMode))})
        if (b.desktopMode !== undefined)
            rows.push({key: "desktops", label: qsTr("Desktops"), value: root.modeLabel("desktop", Number(b.desktopMode))})
        if (b.activitiesMode !== undefined)
            rows.push({key: "activities", label: qsTr("Activities"), value: root.modeLabel("activities", Number(b.activitiesMode))})
        if (b.multiScreenMode !== undefined)
            rows.push({key: "screens", label: qsTr("Screens"), value: root.modeLabel("multiScreen", Number(b.multiScreenMode))})
        if (b.minimizedMode !== undefined)
            rows.push({key: "minimized", label: qsTr("Minimized windows"), value: root.modeLabel("minimized", Number(b.minimizedMode))})
        if (b.applicationsMode !== undefined)
            rows.push({key: "grouping", label: qsTr("Grouping"), value: root.modeLabel("applications", Number(b.applicationsMode))})
        if (b.highlightWindows !== undefined)
            rows.push({key: "highlight", label: qsTr("Highlight"), value: b.highlightWindows ? qsTr("On") : qsTr("Off")})
        if (b.showTabBox !== undefined)
            rows.push({key: "display", label: qsTr("Display"), value: b.showTabBox ? qsTr("On") : qsTr("Off")})
        if (b.delayTime !== undefined)
            rows.push({key: "delay", label: qsTr("Delay"), value: qsTr("%1 ms").arg(Number(b.delayTime))})
        return rows
    }

    onShortcutsExpandedChanged: shortcutsHeader.checked = shortcutsExpanded
    onAlternativesExpandedChanged: alternativesHeader.checked = alternativesExpanded
    onBehaviorExpandedChanged: behaviorHeader.checked = behaviorExpanded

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

    PunchiRadialShortcutHeader {
        id: shortcutsHeader
        objectName: "windowsRadialShortcutsToggle"
        text: qsTr("Keyboard shortcuts")
        glyph: "input-keyboard"
        fallbackGlyph: "preferences-desktop-keyboard"
        showSummary: true
        summaryBinding: root.forwardSummaryBinding
        summaryFallback: root.forwardSummaryFallback
        summaryObjectName: "radialShortcutsSummary"
        configureButton: true
        configureAvailable: root.configureAvailable
        summaryLabel: root.mainRows[0].label
        checked: root.shortcutsExpanded
        onConfigureRequested: root.configureRequested()
        onToggled: {
            root.shortcutsExpanded = checked
            if (!checked && alternativesHeader.activeFocus)
                shortcutsHeader.forceActiveFocus(Qt.TabFocusReason)
        }
    }

    Label {
        objectName: "radialShortcutReadError"
        visible: !root.providerReady
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: root.readErrorText
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.neutralTextColor
    }

    ColumnLayout {
        id: shortcutsContent
        objectName: "windowsRadialShortcutsContent"
        Layout.fillWidth: true
        visible: root.shortcutsExpanded
        spacing: 0

        Label {
            objectName: "radialShortcutHelper"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            visible: root.hasMultipleVisibleBindings
            text: qsTr("You can use any of the combinations in each row.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }

        Repeater {
            model: root.mainRows
            delegate: PunchiRadialShortcutRow {
                required property var modelData
                required property int index
                objectName: "radialMainShortcut-" + modelData.id
                entries: root.mainList
                expectedId: modelData.id
                providerReady: root.providerReady
                leftPadding: Math.round(Kirigami.Units.gridUnit * 1.8)
                helpText: modelData.id === "currentAppForward" || modelData.id === "currentAppReverse"
                    ? root.currentAppShortcutHelp : root.generalShortcutHelp
                text: modelData.label
                showSeparator: true
            }
        }

        PunchiRadialShortcutHeader {
            id: alternativesHeader
            objectName: "windowsRadialAdvancedToggle"
            text: qsTr("Alternative switcher shortcuts")
            glyph: "view-restore"
            fallbackGlyph: "view-refresh"
            helpText: root.advancedHelp
            tooltipObjectName: "windowsRadialAdvancedTooltip"
            leftPadding: Math.round(Kirigami.Units.gridUnit * 1.4)
            checked: root.alternativesExpanded
            onToggled: root.alternativesExpanded = checked
        }

        ColumnLayout {
            id: alternativesSection
            objectName: "windowsRadialAdvancedSection"
            Layout.fillWidth: true
            visible: root.alternativesExpanded
            spacing: 0

            Repeater {
                model: root.altRows
                delegate: PunchiRadialShortcutRow {
                    required property var modelData
                    required property int index
                    objectName: "radialAltShortcut-" + modelData.id
                    entries: root.altList
                    expectedId: modelData.id
                    providerReady: root.providerReady
                    leftPadding: Math.round(Kirigami.Units.gridUnit * 2.15)
                    helpText: modelData.id === "altCurrentAppForward" || modelData.id === "altCurrentAppReverse"
                        ? root.currentAppShortcutHelp : root.generalShortcutHelp
                    text: modelData.label
                    showSeparator: true
                }
            }
        }
    }

    PunchiRadialShortcutHeader {
        id: behaviorHeader
        objectName: "windowsRadialBehaviorToggle"
        text: qsTr("KDE switcher behavior")
        glyph: "preferences-system-windows"
        fallbackGlyph: "preferences-system"
        checked: root.behaviorExpanded
        onToggled: root.behaviorExpanded = checked
    }

    ColumnLayout {
        id: behaviorSection
        objectName: "windowsRadialBehaviorSection"
        Layout.fillWidth: true
        visible: root.behaviorExpanded
        spacing: 0

        Repeater {
            model: root.behaviorRows
            delegate: PunchiSettingsRow {
                id: behaviorRow
                required property var modelData
                objectName: "windowsRadialBehavior-" + modelData.key
                Layout.fillWidth: true
                font: Kirigami.Theme.smallFont
                leftPadding: Math.round(Kirigami.Units.gridUnit * 1.8)
                focusPolicy: Qt.NoFocus
                text: modelData.label
                showSeparator: true
                Accessible.role: Accessible.StaticText
                Accessible.name: qsTr("%1: %2").arg(modelData.label).arg(modelData.value)
                Label {
                    text: behaviorRow.modelData.value
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignRight
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 14
                }
            }
        }
    }
}
