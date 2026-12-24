// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// Single notification popup card rendered inside PunchiNotificationPopupStack.
// Kept free of Quickshell imports so Qt Quick Test can verify actions, default
// body click, and safe icon rendering offscreen.
Item {
    id: card
    property var entryData: ({})
    property bool hasTopTail: false
    property PunchiTooltipStyle balloonMetrics: PunchiTooltipStyle {}
    property real maxActionsHeight: Kirigami.Units.gridUnit * 6

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey)
    signal activateApplicationRequested(
        int id, string desktopEntry, string appName, string appIcon, bool appIconIsFile, bool resident)

    readonly property int notificationId: Number(card.entryData.id || 0)
    readonly property int topTailHeight: card.hasTopTail ? card.balloonMetrics.tailHeight : 0
    readonly property bool isCritical: Number(card.entryData.urgency) === 2
    readonly property color strokeColor: card.isCritical
        ? Kirigami.Theme.negativeTextColor
        : Kirigami.ColorUtils.linearInterpolation(
            Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
    // Qt 6 QML may surface nested QVariantList entries where Array.isArray is false.
    readonly property var actionList: (card.entryData.actions
        && typeof card.entryData.actions.length === "number")
        ? card.entryData.actions : []
    readonly property bool hasAppIcon: !!(card.entryData.appIcon
        && String(card.entryData.appIcon).length > 0)
    readonly property bool appIconIsFile: card.entryData.appIconIsFile === true
    readonly property string appNameText: String(card.entryData.appName || "")
    readonly property string desktopEntry: String(card.entryData.desktopEntry || "")
    readonly property bool resident: card.entryData.resident === true
    readonly property bool hasDefaultAction: card.entryData.hasDefaultAction === true
    readonly property bool canActivate: card.hasDefaultAction || card.desktopEntry.length > 0
    readonly property string summaryText: String(card.entryData.summary || "")
    readonly property string bodyText: String(card.entryData.body || "")
    readonly property bool hasSummary: card.summaryText.length > 0
    readonly property bool hasBody: card.bodyText.length > 0
    readonly property bool hasTextContent: card.hasSummary || card.hasBody

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    objectName: "fallbackPopupCard-" + card.notificationId
    implicitHeight: Math.ceil(cardLayout.implicitHeight)
        + card.topTailHeight + card.balloonMetrics.padding * 2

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

    ColumnLayout {
        id: cardLayout
        anchors.fill: parent
        anchors.topMargin: card.topTailHeight + card.balloonMetrics.padding
        anchors.bottomMargin: card.balloonMetrics.padding
        anchors.leftMargin: card.balloonMetrics.padding
        anchors.rightMargin: card.balloonMetrics.padding
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                objectName: "fallbackPopupIcon-" + card.notificationId
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                source: card.hasAppIcon ? String(card.entryData.appIcon) : "notifications-symbolic"
                fallback: "notifications-symbolic"
                isMask: !card.hasAppIcon
                    || (!card.appIconIsFile && String(card.entryData.appIcon).endsWith("-symbolic"))
                color: Kirigami.Theme.textColor
                Accessible.ignored: true
            }

            Label {
                Layout.fillWidth: true
                text: String(card.entryData.appName || "")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            PunchiDecorationButton {
                objectName: "fallbackPopupDismiss-" + card.notificationId
                role: "close"
                fallbackIconName: "window-close-symbolic"
                Accessible.name: qsTr("Dismiss")
                onClicked: card.dismissRequested(card.notificationId)
            }
        }

        Item {
            objectName: "fallbackPopupTextContainer-" + card.notificationId
            Layout.fillWidth: true
            implicitHeight: card.hasTextContent ? textColumn.implicitHeight : 0
            visible: card.hasTextContent

            ColumnLayout {
                id: textColumn
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Kirigami.Units.smallSpacing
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
                    color: Kirigami.Theme.textColor
                    wrapMode: Text.WordWrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            MouseArea {
                objectName: "fallbackPopupBodyClick-" + card.notificationId
                anchors.fill: parent
                enabled: card.canActivate && card.hasTextContent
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
        }

        Flickable {
            id: actionsFlick
            objectName: "fallbackPopupActionsFlick-" + card.notificationId
            Layout.fillWidth: true
            Layout.preferredHeight: card.actionList.length === 0
                ? 0
                : Math.min(Math.ceil(actionsFlow.implicitHeight),
                    Math.max(Kirigami.Units.gridUnit * 2, card.maxActionsHeight))
            visible: card.actionList.length > 0
            clip: true
            interactive: actionsFlick.contentHeight > actionsFlick.height + 1
            contentWidth: actionsFlick.width
            contentHeight: Math.ceil(actionsFlow.implicitHeight)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: actionsScrollBar
                objectName: "fallbackPopupActionsScrollBar-" + card.notificationId
            }

            Flow {
                id: actionsFlow
                objectName: "fallbackPopupActionsFlow-" + card.notificationId
                width: Math.max(0, actionsFlick.width - actionsScrollBar.clearance)
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: card.actionList
                    delegate: Button {
                        id: actionButton
                        required property var modelData
                        readonly property string actionKey: String(actionButton.modelData.key || "")
                        readonly property string actionLabel: String(
                            actionButton.modelData.label || actionButton.modelData.key || "")
                        readonly property real availableButtonWidth: Math.max(0, actionsFlow.width)
                        readonly property bool labelTruncated: actionLabelItem.truncated

                        objectName: "fallbackPopupAction-" + card.notificationId + "-" + actionButton.actionKey
                        PunchiPointerCursor {}
                        text: actionButton.actionLabel
                        width: actionButton.availableButtonWidth > 0
                            ? Math.min(Math.ceil(actionButton.implicitWidth), actionButton.availableButtonWidth)
                            : Math.ceil(actionButton.implicitWidth)
                        focusPolicy: Qt.NoFocus
                        Accessible.name: actionButton.actionLabel
                        onClicked: card.actionRequested(card.notificationId, actionButton.actionKey)

                        contentItem: Label {
                            id: actionLabelItem
                            text: actionButton.text
                            font: actionButton.font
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
