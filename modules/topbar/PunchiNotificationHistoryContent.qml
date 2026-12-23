// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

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
    property double nowMs: Date.now()
    readonly property alias timerRunning: relativeTimeTimer.running
    readonly property alias itemCount: historyList.count
    readonly property alias listHeight: historyList.height
    readonly property real chromeHeight: headerRow.implicitHeight
        + divider.Layout.preferredHeight + footerLabel.implicitHeight + root.spacing * 3

    signal removeRequested(int id)
    signal clearAllRequested()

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

    Timer {
        id: relativeTimeTimer
        interval: 60000
        repeat: true
        running: root.active && root.entries.length > 0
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
            text: qsTr("Notifications")
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Kirigami.Theme.defaultFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Button {
            id: clearAllButton
            objectName: "notificationHistoryClearAll"
            PunchiPointerCursor {}
            visible: root.entries.length > 0
            enabled: root.entries.length > 0
            text: qsTr("Clear all")
            flat: true
            focusPolicy: Qt.StrongFocus
            onClicked: root.clearAllRequested()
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
        id: emptyState
        objectName: "notificationHistoryEmpty"
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: root.entries.length === 0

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
        Layout.preferredHeight: root.entries.length === 0
            ? 0
            : Math.min(Math.max(0, historyList.contentHeight),
                Math.max(Kirigami.Units.gridUnit * 4, root.maxListHeight))
        visible: root.entries.length > 0
        clip: true
        spacing: Kirigami.Units.smallSpacing
        cacheBuffer: Math.max(0, Math.round(root.maxListHeight))
        boundsBehavior: Flickable.StopAtBounds
        model: root.entries
        ScrollBar.vertical: PunchiVerticalScrollBar {
            id: historyScrollBar
            objectName: "notificationHistoryScrollBar"
        }

        delegate: Rectangle {
            id: rowCard
            required property var modelData
            required property int index
            readonly property int notificationId: Number(rowCard.modelData.id || 0)
            readonly property string rawIcon: rowCard.modelData.appIcon
                ? String(rowCard.modelData.appIcon) : ""
            readonly property bool hasAppIcon: rowCard.rawIcon.length > 0
            readonly property bool appIconIsFile: rowCard.modelData.appIconIsFile === true
            readonly property string appNameText: String(rowCard.modelData.appName || "")
            readonly property string summaryText: String(rowCard.modelData.summary || "")
            readonly property string bodyText: String(rowCard.modelData.body || "")
            readonly property string timeText: root.formatRelativeTime(
                Number(rowCard.modelData.createdMs || 0), root.nowMs)

            objectName: "notificationHistoryRow-" + rowCard.notificationId
            width: Math.max(0, historyList.width - historyScrollBar.clearance)
            implicitHeight: Math.ceil(rowLayout.implicitHeight) + Kirigami.Units.mediumSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: Kirigami.ColorUtils.linearInterpolation(
                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.04)
            border.width: 1
            border.color: Kirigami.ColorUtils.linearInterpolation(
                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor,
                Math.max(0.06, Kirigami.Theme.frameContrast * 0.35))
            Accessible.role: Accessible.ListItem
            Accessible.name: [rowCard.appNameText, rowCard.summaryText, rowCard.timeText]
                .filter(part => part.length > 0).join(", ")

            ColumnLayout {
                id: rowLayout
                anchors.fill: parent
                anchors.margins: Kirigami.Units.mediumSpacing
                spacing: Kirigami.Units.smallSpacing / 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        objectName: "notificationHistoryIcon-" + rowCard.notificationId
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        source: rowCard.hasAppIcon ? rowCard.rawIcon : "notifications-symbolic"
                        fallback: "notifications-symbolic"
                        isMask: !rowCard.hasAppIcon
                            || (!rowCard.appIconIsFile && rowCard.rawIcon.endsWith("-symbolic"))
                        color: Kirigami.Theme.textColor
                        Accessible.ignored: true
                    }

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

                    PunchiDecorationButton {
                        objectName: "notificationHistoryDismiss-" + rowCard.notificationId
                        role: "close"
                        fallbackIconName: "window-close-symbolic"
                        fallbackIconSize: Kirigami.Units.iconSizes.small
                        Accessible.name: qsTr("Dismiss")
                        onClicked: root.removeRequested(rowCard.notificationId)
                    }
                }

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
                    color: Kirigami.Theme.textColor
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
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
