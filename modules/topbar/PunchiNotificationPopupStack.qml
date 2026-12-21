// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../components"

// Bounded lazy popup stack for the opt-in fallback notification server.
// Mounted only while at least one un-suppressed notification popup exists.
// Renders plain text only and never steals keyboard focus.
PanelWindow {
    id: root
    property var popups: []
    property bool reducedMotion: false
    property int topMargin: Kirigami.Units.gridUnit * 3

    signal dismissRequested(int id)
    signal actionRequested(int id, string actionKey)

    readonly property bool isDarkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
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
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property int notificationId: Number(modelData.id || 0)
                readonly property var actionList: Array.isArray(modelData.actions) ? modelData.actions : []

                objectName: "fallbackPopupCard-" + card.notificationId
                Layout.fillWidth: true
                implicitHeight: Math.ceil(cardLayout.implicitHeight) + Kirigami.Units.largeSpacing * 2
                radius: Kirigami.Units.cornerRadius * 1.5
                color: Qt.alpha(Kirigami.Theme.backgroundColor, root.isDarkTheme ? 0.94 : 0.96)
                border.width: 1
                border.color: Number(modelData.urgency) === 2
                    ? Kirigami.Theme.negativeTextColor
                    : Qt.alpha(Kirigami.Theme.textColor, 0.22)

                ColumnLayout {
                    id: cardLayout
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.largeSpacing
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
