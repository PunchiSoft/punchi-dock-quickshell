// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"
import "../../config/PunchiMotion.js" as PunchiMotion

// Single notification popup balloon rendered inside PunchiNotificationPopupStack.
// Keeps the PunchiBalloonSurface shape (top speech tail on the leading card),
// shows a prominent app icon beside the text, reveals compact trailing-aligned
// actions on hover, draws an inset critical accent bar and linear timeout bar,
// and stays free of Quickshell imports for offscreen Qt Quick Test coverage.
Item {
    id: card
    property var entryData: ({})
    property bool hasTopTail: false
    property bool reducedMotion: false
    property PunchiTooltipStyle balloonMetrics: PunchiTooltipStyle {}
    property real maxActionsHeight: Kirigami.Units.gridUnit * 6
    // Exposed for deterministic offscreen testing of hover-reveal layout.
    property bool forceRevealActions: false

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey)
    signal hoverStateChanged(int id, bool hovered)
    signal activateApplicationRequested(
        int id, string desktopEntry, string appName, string appIcon, bool appIconIsFile, bool resident)

    readonly property int notificationId: Number(card.entryData.id || 0)
    readonly property int topTailHeight: card.hasTopTail ? card.balloonMetrics.tailHeight : 0
    readonly property bool isCritical: Number(card.entryData.urgency) === 2
    readonly property color strokeColor: Kirigami.ColorUtils.linearInterpolation(
        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
    // Qt 6 QML may surface nested QVariantList entries where Array.isArray is false.
    readonly property var actionList: (card.entryData.actions
        && typeof card.entryData.actions.length === "number")
        ? card.entryData.actions : []
    readonly property bool hasAppIcon: !!(card.entryData.appIcon
        && String(card.entryData.appIcon).trim().length > 0)
    readonly property bool appIconIsFile: card.entryData.appIconIsFile === true
    readonly property string appNameText: String(card.entryData.appName || "").trim()
    readonly property string desktopEntry: String(card.entryData.desktopEntry || "").trim()
    readonly property bool resident: card.entryData.resident === true
    readonly property bool hasDefaultAction: card.entryData.hasDefaultAction === true
    readonly property string defaultActionLabel: String(card.entryData.defaultActionLabel || "").trim()
    readonly property bool hasConfigureAction: card.entryData.hasConfigureAction === true
    readonly property string configureActionLabel: String(card.entryData.configureActionLabel || "").trim()
    readonly property bool canActivate: card.hasDefaultAction || card.desktopEntry.length > 0
    readonly property string summaryText: String(card.entryData.summary || "")
    readonly property string bodyText: String(card.entryData.body || "")
    readonly property bool hasSummary: card.summaryText.trim().length > 0
    readonly property bool hasBody: card.bodyText.trim().length > 0
    readonly property bool hasTextContent: card.hasSummary || card.hasBody

    // Never duplicate a labeled "default" action as a button when body click is
    // available; keep a single fallback button when both summary and body are empty.
    readonly property var displayActions: {
        if (card.actionList.length > 0)
            return card.actionList
        if (card.hasDefaultAction && !card.hasTextContent) {
            return [{
                key: "default",
                label: card.defaultActionLabel.length > 0
                    ? card.defaultActionLabel
                    : (card.appNameText.length > 0 ? card.appNameText : qsTr("Open"))
            }]
        }
        return []
    }
    readonly property bool actionsRevealed: card.displayActions.length > 0
        && (cardHover.hovered || card.forceRevealActions)

    // Timeout bar state driven by a single NumberAnimation (no polling Timer).
    readonly property real timeoutTotalMs: Number(card.entryData.timeoutTotalMs || 0)
    readonly property real updatedMs: Number(card.entryData.updatedMs || 0)
    readonly property real expiresAtMs: Number(card.entryData.expiresAtMs || 0)
    readonly property bool hoverPaused: card.entryData.hoverPaused === true
    readonly property real pausedRemainingMs: Number(card.entryData.pausedRemainingMs || 0)
    readonly property bool showTimeoutBar: card.timeoutTotalMs > 0
        && !card.isCritical && !card.reducedMotion
    property real timeoutProgress: 0

    function syncTimeoutBar(): void {
        timeoutAnim.stop()
        if (!card.showTimeoutBar) {
            card.timeoutProgress = 0
            return
        }
        if (card.hoverPaused) {
            card.timeoutProgress = Math.max(0, Math.min(1,
                card.pausedRemainingMs / card.timeoutTotalMs))
            return
        }
        if (card.expiresAtMs <= 0) {
            card.timeoutProgress = 0
            return
        }
        const remaining = Math.max(0, card.expiresAtMs - Date.now())
        if (remaining <= 0) {
            card.timeoutProgress = 0
            return
        }
        card.timeoutProgress = Math.max(0, Math.min(1, remaining / card.timeoutTotalMs))
        timeoutAnim.duration = Math.max(1, Math.round(remaining))
        timeoutAnim.from = card.timeoutProgress
        timeoutAnim.to = 0
        timeoutAnim.restart()
    }

    onEntryDataChanged: Qt.callLater(card.syncTimeoutBar)
    onShowTimeoutBarChanged: Qt.callLater(card.syncTimeoutBar)
    Component.onCompleted: card.syncTimeoutBar()

    NumberAnimation {
        id: timeoutAnim
        target: card
        property: "timeoutProgress"
        to: 0
        easing.type: PunchiMotion.referenceLinear
    }

    readonly property real actionsTargetHeight: card.displayActions.length === 0
        ? 0
        : Math.min(Math.ceil(actionsFlow.implicitHeight),
            Math.max(Kirigami.Units.gridUnit * 2, card.maxActionsHeight))

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    objectName: "fallbackPopupCard-" + card.notificationId
    implicitHeight: Math.ceil(cardLayout.implicitHeight)
        + card.topTailHeight + card.balloonMetrics.padding * 2

    HoverHandler {
        id: cardHover
        onHoveredChanged: {
            if (card.notificationId > 0)
                card.hoverStateChanged(card.notificationId, cardHover.hovered)
        }
    }

    Loader {
        id: cardSurface
        anchors.fill: parent
        sourceComponent: card.hasTopTail ? balloonBackground : plainCardBackground
    }

    Component {
        id: balloonBackground
        PunchiBalloonSurface {
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            fillColor: Kirigami.Theme.backgroundColor
            strokeColor: card.strokeColor
            borderWidth: card.balloonMetrics.borderWidth
            cornerRadius: card.balloonMetrics.cornerRadius
            tailHeight: card.balloonMetrics.tailHeight
            tailEdge: "top"
            pointerX: Math.max(card.balloonMetrics.cornerRadius + card.balloonMetrics.tailHeight,
                width - Kirigami.Units.gridUnit * 2)
        }
    }

    Component {
        id: plainCardBackground
        Rectangle {
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            radius: card.balloonMetrics.cornerRadius
            color: Kirigami.Theme.backgroundColor
            border.width: card.balloonMetrics.borderWidth
            border.color: card.strokeColor
        }
    }

    // Inset 4 px critical accent bar on the leading edge (never crosses corners or tail).
    Rectangle {
        id: criticalBar
        objectName: "fallbackPopupCriticalBar-" + card.notificationId
        visible: card.isCritical
        width: 4
        radius: 2
        color: Kirigami.Theme.negativeTextColor
        anchors.left: parent.left
        anchors.leftMargin: card.balloonMetrics.borderWidth + 2
        anchors.top: parent.top
        anchors.topMargin: card.topTailHeight + card.balloonMetrics.cornerRadius
        anchors.bottom: parent.bottom
        anchors.bottomMargin: card.balloonMetrics.cornerRadius
        z: 1
        Accessible.ignored: true
    }

    // Inset 2 px linear timeout bar along the flat top edge below the speech tail.
    Rectangle {
        id: timeoutTrack
        objectName: "fallbackPopupTimeoutBar-" + card.notificationId
        visible: card.showTimeoutBar && card.timeoutProgress > 0
        height: 2
        radius: 1
        color: Kirigami.Theme.highlightColor
        x: card.balloonMetrics.cornerRadius
        y: card.topTailHeight + card.balloonMetrics.borderWidth + 1
        width: Math.max(0, (card.width - card.balloonMetrics.cornerRadius * 2) * card.timeoutProgress)
        z: 1
        Accessible.ignored: true
    }

    // Full-card click target behind header controls and action buttons.
    MouseArea {
        objectName: "fallbackPopupBodyClick-" + card.notificationId
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: card.topTailHeight
        anchors.bottom: parent.bottom
        enabled: card.canActivate
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (card.hasDefaultAction) {
                card.actionRequested(card.notificationId, "default")
            } else if (card.desktopEntry.length > 0) {
                card.activateApplicationRequested(
                    card.notificationId,
                    card.desktopEntry,
                    card.appNameText,
                    card.hasAppIcon ? String(card.entryData.appIcon) : "",
                    card.appIconIsFile,
                    card.resident)
            }
        }
    }

    ColumnLayout {
        id: cardLayout
        anchors.fill: parent
        anchors.topMargin: card.topTailHeight + card.balloonMetrics.padding
        anchors.bottomMargin: card.balloonMetrics.padding
        anchors.leftMargin: card.balloonMetrics.padding + (card.isCritical ? 6 : 0)
        anchors.rightMargin: card.balloonMetrics.padding
        spacing: Kirigami.Units.smallSpacing
        z: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                Layout.fillWidth: true
                text: card.appNameText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            ToolButton {
                id: configureButton
                objectName: "fallbackPopupConfigure-" + card.notificationId
                visible: card.hasConfigureAction
                implicitWidth: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
                implicitHeight: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
                display: AbstractButton.IconOnly
                focusPolicy: Qt.NoFocus
                PunchiPointerCursor {}
                text: card.configureActionLabel.length > 0
                    ? card.configureActionLabel : qsTr("Configure")
                Accessible.name: configureButton.text
                onClicked: card.actionRequested(card.notificationId, "settings")

                contentItem: Kirigami.Icon {
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                    source: "configure"
                    fallback: "preferences-system-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                    Accessible.ignored: true
                }

                PunchiBalloonTooltip {
                    objectName: "fallbackPopupConfigureTooltip-" + card.notificationId
                    targetItem: configureButton
                    preferredEdge: "bottom"
                    text: configureButton.text
                    textFormat: Text.PlainText
                    visible: configureButton.hovered
                }
            }

            PunchiDecorationButton {
                objectName: "fallbackPopupDismiss-" + card.notificationId
                role: "close"
                fallbackIconName: "window-close-symbolic"
                Accessible.name: qsTr("Dismiss")
                onClicked: card.dismissRequested(card.notificationId)
            }
        }

        // Body row: prominent left app icon paired with summary and body.
        RowLayout {
            objectName: "fallbackPopupTextContainer-" + card.notificationId
            Layout.fillWidth: true
            spacing: Kirigami.Units.mediumSpacing

            PunchiNotificationIcon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                Layout.alignment: Qt.AlignTop
                iconObjectName: "fallbackPopupIcon-" + card.notificationId
                iconSize: Kirigami.Units.iconSizes.medium
                appIcon: card.hasAppIcon ? String(card.entryData.appIcon) : ""
                appIconIsFile: card.appIconIsFile
                appName: card.appNameText
            }

            ColumnLayout {
                id: textColumn
                Layout.fillWidth: true
                Layout.alignment: card.hasBody ? Qt.AlignTop : Qt.AlignVCenter
                spacing: Kirigami.Units.smallSpacing / 2
                visible: card.hasTextContent

                Label {
                    id: summaryLabel
                    objectName: "fallbackPopupSummary-" + card.notificationId
                    Layout.fillWidth: true
                    visible: card.hasSummary
                    text: card.summaryText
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
                    id: bodyLabel
                    objectName: "fallbackPopupBody-" + card.notificationId
                    Layout.fillWidth: true
                    visible: card.hasBody
                    text: card.bodyText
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

        // Hover-revealed compact trailing-aligned actions (bounded scroll on overflow).
        Flickable {
            id: actionsFlick
            objectName: "fallbackPopupActionsFlick-" + card.notificationId
            Layout.fillWidth: true
            Layout.preferredHeight: card.actionsRevealed ? card.actionsTargetHeight : 0
            visible: card.displayActions.length > 0 && (card.actionsRevealed || height > 0)
            opacity: card.actionsRevealed ? 1 : 0
            enabled: card.actionsRevealed
            clip: true
            interactive: actionsFlick.contentHeight > actionsFlick.height + 1
            contentWidth: actionsFlick.width
            contentHeight: Math.ceil(actionsFlow.implicitHeight)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            Behavior on Layout.preferredHeight {
                enabled: !card.reducedMotion
                NumberAnimation { duration: 140; easing.type: PunchiMotion.referenceOutCubic }
            }
            Behavior on opacity {
                enabled: !card.reducedMotion
                NumberAnimation { duration: 120; easing.type: PunchiMotion.referenceOutCubic }
            }

            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: actionsScrollBar
                objectName: "fallbackPopupActionsScrollBar-" + card.notificationId
            }

            readonly property real availableFlowWidth: Math.max(0, actionsFlick.width - actionsScrollBar.clearance)
            readonly property real singleRowWidth: {
                let total = 0
                let count = 0
                for (let i = 0; i < actionsRepeater.count; ++i) {
                    const item = actionsRepeater.itemAt(i)
                    if (!item) continue
                    total += Math.min(Math.ceil(item.implicitWidth), availableFlowWidth)
                    if (count > 0) total += actionsFlow.spacing
                    count += 1
                }
                return total
            }
            readonly property bool fitsOneRow: actionsFlick.availableFlowWidth > 0
                && actionsFlick.singleRowWidth > 0
                && actionsFlick.singleRowWidth <= actionsFlick.availableFlowWidth + 1

            Flow {
                id: actionsFlow
                objectName: "fallbackPopupActionsFlow-" + card.notificationId
                width: actionsFlick.fitsOneRow
                    ? Math.ceil(actionsFlick.singleRowWidth)
                    : actionsFlick.availableFlowWidth
                x: actionsFlick.fitsOneRow && !card.LayoutMirroring.enabled
                    ? Math.max(0, actionsFlick.availableFlowWidth - width)
                    : 0
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    id: actionsRepeater
                    model: card.displayActions
                    delegate: Button {
                        id: actionButton
                        required property var modelData
                        readonly property string actionKey: String(actionButton.modelData.key || "")
                        readonly property string actionLabel: {
                            const raw = String(actionButton.modelData.label || "").trim()
                            return raw.length > 0 ? raw : actionButton.actionKey
                        }
                        readonly property real availableButtonWidth: Math.max(0, actionsFlick.availableFlowWidth)
                        readonly property bool labelTruncated: actionLabelItem.truncated

                        objectName: "fallbackPopupAction-" + card.notificationId + "-" + actionButton.actionKey
                        PunchiPointerCursor {}
                        text: actionButton.actionLabel
                        topPadding: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))
                        bottomPadding: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))
                        leftPadding: Kirigami.Units.mediumSpacing
                        rightPadding: Kirigami.Units.mediumSpacing
                        width: actionButton.availableButtonWidth > 0
                            ? Math.min(Math.ceil(actionButton.implicitWidth), actionButton.availableButtonWidth)
                            : Math.ceil(actionButton.implicitWidth)
                        focusPolicy: Qt.NoFocus
                        Accessible.name: actionButton.actionLabel
                        onClicked: card.actionRequested(card.notificationId, actionButton.actionKey)

                        background: Rectangle {
                            radius: Kirigami.Units.cornerRadius
                            color: actionButton.down
                                ? Kirigami.ColorUtils.linearInterpolation(
                                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.16)
                                : (actionButton.hovered
                                    ? Kirigami.ColorUtils.linearInterpolation(
                                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.10)
                                    : Kirigami.ColorUtils.linearInterpolation(
                                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.05))
                            border.width: 1
                            border.color: Kirigami.ColorUtils.linearInterpolation(
                                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor,
                                actionButton.hovered ? 0.28 : Math.max(0.10, Kirigami.Theme.frameContrast * 0.5))
                        }

                        contentItem: Label {
                            id: actionLabelItem
                            text: actionButton.text
                            font: Kirigami.Theme.smallFont
                            color: actionButton.enabled
                                ? Kirigami.Theme.textColor
                                : Kirigami.Theme.disabledTextColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        PunchiBalloonTooltip {
                            objectName: "fallbackPopupActionTooltip-" + card.notificationId + "-" + actionButton.actionKey
                            targetItem: actionButton
                            preferredEdge: "bottom"
                            text: actionButton.actionLabel
                            textFormat: Text.PlainText
                            visible: actionButton.hovered && actionButton.labelTruncated
                        }
                    }
                }
            }
        }
    }
}
