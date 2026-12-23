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

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey)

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
    readonly property bool hasDefaultAction: card.entryData.hasDefaultAction === true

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
            Layout.fillWidth: true
            implicitHeight: textColumn.implicitHeight
            visible: textColumn.visible

            ColumnLayout {
                id: textColumn
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Kirigami.Units.smallSpacing
                visible: summaryLabel.visible || bodyLabel.visible

                Label {
                    id: summaryLabel
                    objectName: "fallbackPopupSummary-" + card.notificationId
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: String(card.entryData.summary || "")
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
                    visible: text.length > 0
                    text: String(card.entryData.body || "")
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
                enabled: card.hasDefaultAction
                cursorShape: card.hasDefaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: card.actionRequested(card.notificationId, "default")
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: card.actionList.length > 0
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: card.actionList
                delegate: Button {
                    required property var modelData
                    objectName: "fallbackPopupAction-" + card.notificationId + "-" + String(modelData.key || "")
                    PunchiPointerCursor {}
                    text: String(modelData.label || modelData.key || "")
                    onClicked: card.actionRequested(card.notificationId, String(modelData.key || ""))
                }
            }
        }
    }
}
