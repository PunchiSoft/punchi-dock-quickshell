// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// In-memory notification history content rendered inside PunchiTopBarPopup
// under the existing top-panel bell. Kept free of Quickshell imports so Qt
// Quick Test can exercise layout clamping, dismissal, icons, and the single
// 60-second relative timestamp timer offscreen.
ColumnLayout {
    id: root
    property var entries: []
    property real maxListHeight: Kirigami.Units.gridUnit * 18
    property bool active: false
    property bool reducedMotion: false
    property bool showSettingsButton: false
    property bool fallbackEnabled: true
    property bool fallbackRequested: false
    property int unreadCount: 0
    property double nowMs: Date.now()
    readonly property alias timerRunning: relativeTimeTimer.running
    readonly property alias itemCount: historyList.count
    readonly property alias listHeight: historyList.height
    readonly property real chromeHeight: headerRow.implicitHeight
        + divider.Layout.preferredHeight + footerLabel.implicitHeight + root.spacing * 3

    signal removeRequested(int id)
    signal clearAllRequested()
    signal settingsRequested()
    signal enableFallbackRequested()
    signal activateRequested(
        int id, string desktopEntry, bool invokeDefault, bool isLive,
        string appName, string appIcon, bool appIconIsFile)

    objectName: "notificationHistoryContent"
    spacing: Kirigami.Units.smallSpacing
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    function formatRelativeTime(createdMs: real, currentNowMs: real): string {
        if (!createdMs || createdMs <= 0) return qsTr("Just now")
        const diffSec = Math.max(0, Math.floor((currentNowMs - createdMs) / 1000))
        if (diffSec < 60) return qsTr("Just now")
        const diffMin = Math.floor(diffSec / 60)
        if (diffMin < 60) return qsTr("%n min ago", "", diffMin)
        const diffHours = Math.floor(diffMin / 60)
        return qsTr("%n h ago", "", diffHours)
    }

    function focusFirst(): void {
        if (clearAllButton.visible && clearAllButton.enabled) {
            clearAllButton.forceActiveFocus(Qt.PopupFocusReason)
        }
    }

    ListModel {
        id: historyModel
    }

    function normalizedEntries(raw: var): var {
        if (!raw || typeof raw.length !== "number") return []
        const out = []
        const seen = {}
        for (let i = 0; i < raw.length; ++i) {
            const entry = raw[i]
            if (!entry) continue
            const nid = Number(entry.id || 0)
            if (seen[nid]) continue
            seen[nid] = true
            out.push({
                notificationId: nid,
                appName: String(entry.appName || ""),
                appIcon: entry.appIcon ? String(entry.appIcon) : "",
                appIconIsFile: entry.appIconIsFile === true,
                desktopEntry: entry.desktopEntry ? String(entry.desktopEntry) : "",
                hasDefaultAction: entry.hasDefaultAction === true,
                isLive: entry.isLive === true,
                canActivate: entry.canActivate === true
                    || (entry.isLive === true && entry.hasDefaultAction === true)
                    || (!!entry.desktopEntry && String(entry.desktopEntry).length > 0),
                summary: String(entry.summary || ""),
                body: String(entry.body || ""),
                urgency: Math.max(0, Math.min(2, Number(
                    entry.urgency !== undefined ? entry.urgency : 1))),
                createdMs: Number(entry.createdMs || 0)
            })
        }
        return out
    }

    function firstVisibleAnchorIndex(): int {
        if (historyList.count === 0) return -1
        const probeX = Math.max(1, historyList.width * 0.5)
        const probeY = Math.max(0, historyList.contentY)
        let idx = historyList.indexAt(probeX, probeY)
        if (idx < 0 && historyList.spacing > 0) {
            idx = historyList.indexAt(probeX, probeY + historyList.spacing + 1)
        }
        return idx
    }

    function findModelIndexById(targetId: int): int {
        for (let i = 0; i < historyModel.count; ++i) {
            if (historyModel.get(i).notificationId === targetId) return i
        }
        return -1
    }

    function syncRowAt(index: int, nextRow: var): void {
        const current = historyModel.get(index)
        if (current.appName !== nextRow.appName)
            historyModel.setProperty(index, "appName", nextRow.appName)
        if (current.appIcon !== nextRow.appIcon)
            historyModel.setProperty(index, "appIcon", nextRow.appIcon)
        if (current.appIconIsFile !== nextRow.appIconIsFile)
            historyModel.setProperty(index, "appIconIsFile", nextRow.appIconIsFile)
        if (current.desktopEntry !== nextRow.desktopEntry)
            historyModel.setProperty(index, "desktopEntry", nextRow.desktopEntry)
        if (current.hasDefaultAction !== nextRow.hasDefaultAction)
            historyModel.setProperty(index, "hasDefaultAction", nextRow.hasDefaultAction)
        if (current.isLive !== nextRow.isLive)
            historyModel.setProperty(index, "isLive", nextRow.isLive)
        if (current.canActivate !== nextRow.canActivate)
            historyModel.setProperty(index, "canActivate", nextRow.canActivate)
        if (current.summary !== nextRow.summary)
            historyModel.setProperty(index, "summary", nextRow.summary)
        if (current.body !== nextRow.body)
            historyModel.setProperty(index, "body", nextRow.body)
        if (current.urgency !== nextRow.urgency)
            historyModel.setProperty(index, "urgency", nextRow.urgency)
        if (current.createdMs !== nextRow.createdMs)
            historyModel.setProperty(index, "createdMs", nextRow.createdMs)
    }

    function syncHistoryModel(): void {
        const nextRows = root.normalizedEntries(root.entries)
        const nextIdSet = {}
        for (let i = 0; i < nextRows.length; ++i) {
            nextIdSet[nextRows[i].notificationId] = true
        }

        // Preserve the reader's visible anchor only when scrolled down.
        const preserveScroll = historyList.count > 0 && historyList.contentY > 1
        let anchorId = -1
        let anchorOffset = 0
        const fallbackCandidates = []
        if (preserveScroll) {
            const anchorIndex = root.firstVisibleAnchorIndex()
            if (anchorIndex >= 0 && anchorIndex < historyModel.count) {
                anchorId = historyModel.get(anchorIndex).notificationId
                const anchorItem = historyList.itemAtIndex(anchorIndex)
                anchorOffset = anchorItem ? (anchorItem.y - historyList.contentY) : 0
                for (let k = anchorIndex + 1; k < historyModel.count; ++k) {
                    fallbackCandidates.push(historyModel.get(k).notificationId)
                }
                for (let k = anchorIndex - 1; k >= 0; --k) {
                    fallbackCandidates.push(historyModel.get(k).notificationId)
                }
            }
        }

        let structuralChange = false
        for (let i = historyModel.count - 1; i >= 0; --i) {
            const rowId = historyModel.get(i).notificationId
            if (!nextIdSet[rowId]) {
                historyModel.remove(i)
                structuralChange = true
            }
        }

        for (let i = 0; i < nextRows.length; ++i) {
            const nextRow = nextRows[i]
            if (i < historyModel.count
                && historyModel.get(i).notificationId === nextRow.notificationId) {
                root.syncRowAt(i, nextRow)
                continue
            }
            let found = -1
            for (let j = i + 1; j < historyModel.count; ++j) {
                if (historyModel.get(j).notificationId === nextRow.notificationId) {
                    found = j
                    break
                }
            }
            if (found >= 0) {
                historyModel.move(found, i, 1)
                root.syncRowAt(i, nextRow)
                structuralChange = true
            } else {
                historyModel.insert(i, nextRow)
                structuralChange = true
            }
        }

        if (!preserveScroll || !structuralChange || historyModel.count === 0) return

        let targetId = nextIdSet[anchorId] ? anchorId : -1
        let targetOffset = anchorOffset
        if (targetId < 0) {
            targetOffset = 0
            for (let c = 0; c < fallbackCandidates.length; ++c) {
                if (nextIdSet[fallbackCandidates[c]]) {
                    targetId = fallbackCandidates[c]
                    break
                }
            }
        }
        if (targetId < 0) return

        const targetIndex = root.findModelIndexById(targetId)
        if (targetIndex < 0) return
        historyList.forceLayout()
        let targetItem = historyList.itemAtIndex(targetIndex)
        if (!targetItem) {
            historyList.positionViewAtIndex(targetIndex, ListView.Beginning)
            historyList.forceLayout()
            targetItem = historyList.itemAtIndex(targetIndex)
        }
        if (!targetItem) return
        const maxContentY = Math.max(0, historyList.contentHeight - historyList.height)
        const desiredY = targetItem.y - targetOffset
        historyList.contentY = Math.max(0, Math.min(maxContentY, desiredY))
    }

    onEntriesChanged: root.syncHistoryModel()
    Component.onCompleted: root.syncHistoryModel()

    Timer {
        id: relativeTimeTimer
        interval: 60000
        repeat: true
        running: root.active && historyModel.count > 0
        onTriggered: root.nowMs = Date.now()
    }

    onActiveChanged: if (root.active) root.nowMs = Date.now()

    RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Label {
            objectName: "notificationHistoryTitle"
            Layout.fillWidth: true
            text: root.fallbackEnabled && root.unreadCount > 0
                ? qsTr("Notifications (%1)").arg(root.unreadCount)
                : qsTr("Notifications")
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Kirigami.Theme.defaultFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        ToolButton {
            id: clearAllButton
            objectName: "notificationHistoryClearAll"
            PunchiPointerCursor {}
            visible: root.fallbackEnabled && historyModel.count > 0
            enabled: root.fallbackEnabled && historyModel.count > 0
            display: AbstractButton.IconOnly
            flat: true
            focusPolicy: Qt.StrongFocus
            icon.name: "edit-clear-all-symbolic"
            icon.width: Kirigami.Units.iconSizes.small
            icon.height: Kirigami.Units.iconSizes.small
            Accessible.name: qsTr("Clear all")
            onClicked: root.clearAllRequested()
            PunchiBalloonTooltip {
                objectName: "notificationHistoryClearAllTooltip"
                targetItem: clearAllButton
                text: clearAllButton.Accessible.name
                textFormat: Text.PlainText
                visible: clearAllButton.hovered && !clearAllButton.pressed
            }
        }

        ToolButton {
            id: settingsButton
            objectName: "notificationHistorySettings"
            PunchiPointerCursor {}
            visible: root.showSettingsButton
            display: AbstractButton.IconOnly
            flat: true
            icon.name: "settings-configure"
            icon.width: Kirigami.Units.iconSizes.small
            icon.height: Kirigami.Units.iconSizes.small
            Accessible.name: qsTr("Notification settings")
            onClicked: root.settingsRequested()
            PunchiBalloonTooltip {
                objectName: "notificationHistorySettingsTooltip"
                targetItem: settingsButton
                text: qsTr("Notification settings")
                textFormat: Text.PlainText
                visible: settingsButton.hovered
            }
        }
    }

    Rectangle {
        id: divider
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Kirigami.ColorUtils.linearInterpolation(
            Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor,
            Math.max(0.08, Kirigami.Theme.frameContrast * 0.5))
    }

    ColumnLayout {
        id: disabledState
        objectName: "notificationHistoryDisabled"
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.mediumSpacing
        Layout.bottomMargin: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: !root.fallbackEnabled

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            source: "notifications-disabled-symbolic"
            isMask: true
            color: Kirigami.Theme.disabledTextColor
            Accessible.ignored: true
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.fallbackRequested
                ? qsTr("KDE Plasma is still showing notifications.")
                : qsTr("Notifications are handled by KDE Plasma.")
            font: root.fallbackRequested ? Kirigami.Theme.defaultFont : Kirigami.Theme.smallFont
            color: root.fallbackRequested ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        Label {
            objectName: "notificationHistoryPlasmaHint"
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            visible: root.fallbackRequested
            text: qsTr("Remove KDE's Notifications widget or turn it off in the system tray, then restart Plasma or log in again to see them here.")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        Button {
            id: enableFallbackButton
            objectName: "notificationHistoryEnableFallback"
            Layout.alignment: Qt.AlignHCenter
            visible: !root.fallbackRequested
            PunchiPointerCursor {}
            text: qsTr("Show notifications here")
            flat: false
            onClicked: root.enableFallbackRequested()
        }
    }

    ColumnLayout {
        id: emptyState
        objectName: "notificationHistoryEmpty"
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: root.fallbackEnabled && historyModel.count === 0

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            source: "notifications-symbolic"
            isMask: true
            color: Kirigami.Theme.disabledTextColor
            Accessible.ignored: true
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("No notifications")
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Kirigami.Theme.defaultFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("All caught up for this session.")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }
    }

    ListView {
        id: historyList
        objectName: "notificationHistoryList"
        Layout.fillWidth: true
        Layout.preferredHeight: !root.fallbackEnabled || historyModel.count === 0
            ? 0
            : Math.min(Math.max(0, historyList.contentHeight),
                Math.max(Kirigami.Units.gridUnit * 4, root.maxListHeight))
        visible: root.fallbackEnabled && historyModel.count > 0
        clip: true
        spacing: Kirigami.Units.smallSpacing
        cacheBuffer: Math.max(0, Math.round(root.maxListHeight))
        boundsBehavior: Flickable.StopAtBounds
        model: historyModel
        ScrollBar.vertical: PunchiVerticalScrollBar {
            id: historyScrollBar
            objectName: "notificationHistoryScrollBar"
        }

        delegate: Rectangle {
            id: rowCard
            required property int notificationId
            required property string appName
            required property string appIcon
            required property bool appIconIsFile
            required property string desktopEntry
            required property bool hasDefaultAction
            required property bool isLive
            required property bool canActivate
            required property string summary
            required property string body
            required property int urgency
            required property double createdMs
            required property int index
            readonly property bool isCritical: rowCard.urgency === 2
            readonly property bool keyboardFocusVisible: rowCard.activeFocus
            readonly property string rawIcon: rowCard.appIcon
            readonly property bool hasAppIcon: rowCard.rawIcon.length > 0
            readonly property string appNameText: rowCard.appName
            readonly property string summaryText: rowCard.summary
            readonly property string bodyText: rowCard.body
            readonly property string timeText: root.formatRelativeTime(
                rowCard.createdMs, root.nowMs)
            readonly property bool invokeDefaultOnActivate: rowCard.isLive && rowCard.hasDefaultAction
            readonly property bool pointerActive: cardClickArea.enabled && cardClickArea.containsMouse
            readonly property bool dismissRevealed: rowHover.hovered
                || rowCard.keyboardFocusVisible
                || dismissButton.hovered
                || dismissButton.activeFocus

            function triggerActivate(): void {
                if (!rowCard.canActivate) return
                root.activateRequested(
                    rowCard.notificationId,
                    rowCard.desktopEntry,
                    rowCard.invokeDefaultOnActivate,
                    rowCard.isLive,
                    rowCard.appNameText,
                    rowCard.rawIcon,
                    rowCard.appIconIsFile)
            }

            objectName: "notificationHistoryRow-" + rowCard.notificationId
            width: Math.max(0, historyList.width - historyScrollBar.clearance)
            implicitHeight: Math.ceil(rowLayout.implicitHeight) + Kirigami.Units.mediumSpacing * 2
            radius: Math.round(Kirigami.Units.cornerRadius * 1.5)
            activeFocusOnTab: rowCard.canActivate
            Keys.onReturnPressed: function(event) {
                if (!rowCard.canActivate) {
                    event.accepted = false
                    return
                }
                rowCard.triggerActivate()
                event.accepted = true
            }
            Keys.onEnterPressed: function(event) {
                if (!rowCard.canActivate) {
                    event.accepted = false
                    return
                }
                rowCard.triggerActivate()
                event.accepted = true
            }
            Keys.onSpacePressed: function(event) {
                if (!rowCard.canActivate) {
                    event.accepted = false
                    return
                }
                rowCard.triggerActivate()
                event.accepted = true
            }
            color: cardClickArea.pressed
                ? Kirigami.ColorUtils.linearInterpolation(
                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.12)
                : (rowCard.pointerActive
                    ? Kirigami.ColorUtils.linearInterpolation(
                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.08)
                    : Kirigami.ColorUtils.linearInterpolation(
                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.04))
            Behavior on color {
                enabled: !root.reducedMotion
                ColorAnimation {
                    duration: Kirigami.Units.shortDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: PunchiMotion.ease
                }
            }
            border.width: rowCard.keyboardFocusVisible ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            Accessible.role: Accessible.ListItem
            Accessible.name: [rowCard.isCritical ? qsTr("Critical") : "",
                rowCard.appNameText, rowCard.summaryText, rowCard.timeText]
                .filter(part => part.length > 0).join(", ")
            Accessible.description: rowCard.canActivate ? qsTr("Open notification") : ""
            Accessible.onPressAction: if (rowCard.canActivate) rowCard.triggerActivate()

            // Tracks hover even on inert rows so macOS-style close X stays reachable.
            HoverHandler {
                id: rowHover
            }

            MouseArea {
                id: cardClickArea
                objectName: "notificationHistoryClick-" + rowCard.notificationId
                anchors.fill: parent
                enabled: rowCard.canActivate
                hoverEnabled: rowCard.canActivate
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: rowCard.triggerActivate()
            }

            // Inset 4 px critical urgency bar on the leading edge (mirrors in RTL).
            Rectangle {
                id: criticalBar
                objectName: "notificationHistoryCriticalBar-" + rowCard.notificationId
                visible: rowCard.isCritical
                width: 4
                radius: 2
                color: Kirigami.Theme.negativeTextColor
                anchors.left: parent.left
                anchors.leftMargin: 2
                anchors.top: parent.top
                anchors.topMargin: rowCard.radius
                anchors.bottom: parent.bottom
                anchors.bottomMargin: rowCard.radius
                z: 1
                Accessible.ignored: true
            }

            ColumnLayout {
                id: rowLayout
                anchors.fill: parent
                anchors.topMargin: Kirigami.Units.mediumSpacing
                anchors.bottomMargin: Kirigami.Units.mediumSpacing
                anchors.rightMargin: Kirigami.Units.mediumSpacing
                anchors.leftMargin: Kirigami.Units.mediumSpacing + (rowCard.isCritical ? 6 : 0)
                spacing: Kirigami.Units.smallSpacing
                z: 1

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Label {
                        Layout.fillWidth: true
                        text: rowCard.appNameText
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Label {
                        objectName: "notificationHistoryTime-" + rowCard.notificationId
                        text: rowCard.timeText
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        textFormat: Text.PlainText
                    }

                    ToolButton {
                        id: dismissButton
                        objectName: "notificationHistoryDismiss-" + rowCard.notificationId
                        Layout.preferredWidth: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
                        Layout.preferredHeight: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
                        display: AbstractButton.IconOnly
                        flat: true
                        focusPolicy: Qt.ClickFocus
                        enabled: rowCard.dismissRevealed
                        opacity: rowCard.dismissRevealed ? 1 : 0
                        Behavior on opacity {
                            enabled: !root.reducedMotion
                            NumberAnimation { duration: 120; easing.type: PunchiMotion.referenceOutCubic }
                        }
                        PunchiPointerCursor {}
                        Accessible.name: qsTr("Dismiss")
                        onClicked: root.removeRequested(rowCard.notificationId)

                        background: Rectangle {
                            radius: width / 2
                            color: dismissButton.down
                                ? Kirigami.ColorUtils.linearInterpolation(
                                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.16)
                                : (dismissButton.hovered
                                    ? Kirigami.ColorUtils.linearInterpolation(
                                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.10)
                                    : "transparent")
                        }

                        contentItem: Kirigami.Icon {
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            source: "window-close-symbolic"
                            isMask: true
                            color: Kirigami.Theme.textColor
                            Accessible.ignored: true
                        }
                    }
                }

                // Two-column body matching the floating notification balloon:
                // 32 px app icon/monogram left, title + softened body right.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.mediumSpacing

                    PunchiNotificationIcon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        Layout.alignment: Qt.AlignTop
                        iconObjectName: "notificationHistoryIcon-" + rowCard.notificationId
                        iconSize: Kirigami.Units.iconSizes.medium
                        appIcon: rowCard.rawIcon
                        appIconIsFile: rowCard.appIconIsFile
                        appName: rowCard.appNameText
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: rowCard.bodyText.trim().length > 0 ? Qt.AlignTop : Qt.AlignVCenter
                        spacing: Kirigami.Units.smallSpacing / 2

                        Label {
                            objectName: "notificationHistorySummary-" + rowCard.notificationId
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: rowCard.summaryText
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize
                            font.weight: Font.DemiBold
                            color: Kirigami.Theme.textColor
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        Label {
                            objectName: "notificationHistoryBody-" + rowCard.notificationId
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: rowCard.bodyText
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.ColorUtils.linearInterpolation(
                                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.80)
                            wrapMode: Text.WordWrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }

    Label {
        id: footerLabel
        objectName: "notificationHistoryFooter"
        Layout.fillWidth: true
        text: qsTr("Session memory (max 50)")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        horizontalAlignment: Text.AlignLeft
        textFormat: Text.PlainText
    }
}
