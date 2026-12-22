// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// Bounded lazy popup stack for the opt-in fallback notification server.
// Mounted only while at least one un-suppressed notification popup exists.
// Renders plain text only inside a solid PunchiBalloonSurface matching the
// rest of the top panel, and never steals keyboard focus.
PanelWindow {
    id: root
    property var popups: []
    property bool reducedMotion: false
    property int topMargin: Kirigami.Units.gridUnit * 2

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey)

    readonly property PunchiTooltipStyle balloonMetrics: PunchiTooltipStyle {}
    readonly property int cardWidth: Math.round(Kirigami.Units.gridUnit * 21)

    WlrLayershell.namespace: "punchi-dock-quickshell:notification-fallback"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors.top: true
    anchors.right: true
    implicitWidth: root.cardWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: Math.max(1, Math.ceil(popupColumn.implicitHeight) + root.topMargin + Kirigami.Units.smallSpacing)
    mask: Region { item: popupColumn }

    ColumnLayout {
        id: popupColumn
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        objectName: "fallbackPopupColumn"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: root.topMargin
        anchors.rightMargin: Kirigami.Units.largeSpacing
        width: root.cardWidth
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            id: popupRepeater
            model: root.popups
            delegate: Item {
                id: card
                required property int index
                required property var modelData
                readonly property int notificationId: Number(modelData.id || 0)
                readonly property bool hasTopTail: card.index === 0
                readonly property int topTailHeight: card.hasTopTail ? root.balloonMetrics.tailHeight : 0
                readonly property bool isCritical: Number(modelData.urgency) === 2
                readonly property color strokeColor: card.isCritical
                    ? Kirigami.Theme.negativeTextColor
                    : Kirigami.ColorUtils.linearInterpolation(
                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
                readonly property var actionList: Array.isArray(modelData.actions) ? modelData.actions : []

                Kirigami.Theme.inherit: false
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                objectName: "fallbackPopupCard-" + card.notificationId
                Layout.fillWidth: true
                implicitHeight: Math.ceil(cardLayout.implicitHeight)
                    + card.topTailHeight + root.balloonMetrics.padding * 2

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
                        borderWidth: root.balloonMetrics.borderWidth
                        cornerRadius: root.balloonMetrics.cornerRadius
                        tailHeight: root.balloonMetrics.tailHeight
                        tailEdge: "top"
                        pointerX: Math.max(root.balloonMetrics.cornerRadius + root.balloonMetrics.tailHeight,
                            width - Kirigami.Units.gridUnit * 2)
                    }
                }

                Component {
                    id: plainCardBackground
                    Rectangle {
                        Kirigami.Theme.inherit: false
                        Kirigami.Theme.colorSet: Kirigami.Theme.Window
                        radius: root.balloonMetrics.cornerRadius
                        color: Kirigami.Theme.backgroundColor
                        border.width: root.balloonMetrics.borderWidth
                        border.color: card.strokeColor
                    }
                }

                ColumnLayout {
                    id: cardLayout
                    anchors.fill: parent
                    anchors.topMargin: card.topTailHeight + root.balloonMetrics.padding
                    anchors.bottomMargin: root.balloonMetrics.padding
                    anchors.leftMargin: root.balloonMetrics.padding
                    anchors.rightMargin: root.balloonMetrics.padding
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                            source: (card.modelData.appIcon && String(card.modelData.appIcon).length > 0)
                                ? String(card.modelData.appIcon) : "notifications-symbolic"
                            fallback: "notifications-symbolic"
                            isMask: !(card.modelData.appIcon && String(card.modelData.appIcon).length > 0)
                            color: Kirigami.Theme.textColor
                            Accessible.ignored: true
                        }

                        Label {
                            Layout.fillWidth: true
                            text: String(card.modelData.appName || "")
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
                            onClicked: root.dismissRequested(card.notificationId)
                        }
                    }

                    Label {
                        objectName: "fallbackPopupSummary-" + card.notificationId
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: String(card.modelData.summary || "")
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
                        objectName: "fallbackPopupBody-" + card.notificationId
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: String(card.modelData.body || "")
                        color: Kirigami.Theme.textColor
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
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
                                onClicked: root.actionRequested(card.notificationId, String(modelData.key || ""))
                            }
                        }
                    }
                }
            }
        }
    }
}
