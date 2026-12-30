// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Both snapshots share one geometry. Only the automatic icons and the
// direction of the chevron change. No tray providers or input handlers.
Rectangle {
    id: root
    property bool autoHideEnabled: false
    readonly property int iconSize: Kirigami.Units.iconSizes.smallMedium
    readonly property int gap: Kirigami.Units.mediumSpacing
    readonly property bool stacked: width < Kirigami.Units.gridUnit * 24

    objectName: "topBarTrayAutoHidePreview"
    implicitHeight: comparison.implicitHeight + root.gap * 2
    color: Qt.alpha(Kirigami.Theme.textColor, 0.03)
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    radius: Kirigami.Units.cornerRadius
    Accessible.role: Accessible.Grouping
    Accessible.name: root.autoHideEnabled
        ? qsTr("Preview: automatic icon hiding enabled")
        : qsTr("Preview: automatic icon hiding disabled")

    ColumnLayout {
        id: comparison
        anchors.centerIn: parent
        width: Math.min(Math.max(0, root.width - root.gap * 2), Kirigami.Units.gridUnit * 23)
        spacing: root.gap

        Snapshot {
            expanded: false
            caption: qsTr("At rest")
        }
        Snapshot {
            expanded: true
            caption: qsTr("On pointer hover")
        }
    }

    component TrayIcon: Kirigami.Icon {
        Layout.preferredWidth: root.iconSize
        Layout.preferredHeight: root.iconSize
        isMask: true
        color: Kirigami.Theme.textColor
        Accessible.ignored: true
    }

    component Snapshot: GridLayout {
        id: snapshot
        required property bool expanded
        required property string caption
        Layout.fillWidth: true
        columns: root.stacked ? 1 : 2
        columnSpacing: root.gap
        rowSpacing: Kirigami.Units.smallSpacing

        Label {
            Layout.fillWidth: true
            text: snapshot.caption
            wrapMode: Text.Wrap
            horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
        }

        Rectangle {
            Layout.alignment: root.stacked ? Qt.AlignHCenter : Qt.AlignRight
            implicitWidth: icons.implicitWidth + root.gap * 2
            implicitHeight: icons.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: height / 2
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.20)

            RowLayout {
                id: icons
                anchors.centerIn: parent
                spacing: root.gap

                Rectangle {
                    objectName: snapshot.expanded ? "trayAutoHidePreviewGroup" : "trayPreviewRestGroup"
                    visible: snapshot.expanded
                    implicitWidth: extras.implicitWidth + root.gap * 2
                    implicitHeight: root.iconSize + root.gap
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.18)

                    RowLayout {
                        id: extras
                        anchors.centerIn: parent
                        spacing: root.gap
                        TrayIcon { source: "network-wireless-symbolic"; fallback: "network-wireless" }
                        TrayIcon { source: "network-bluetooth-symbolic"; fallback: "network-bluetooth" }
                        TrayIcon { source: "audio-volume-high-symbolic"; fallback: "audio-volume-high" }
                    }
                }

                Rectangle {
                    id: arrow
                    objectName: snapshot.expanded ? "trayAutoHidePreviewChevron" : "trayPreviewRestChevron"
                    implicitWidth: root.iconSize + root.gap
                    implicitHeight: implicitWidth
                    radius: height / 2
                    color: snapshot.expanded ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.09)

                    TrayIcon {
                        anchors.centerIn: parent
                        width: root.iconSize
                        height: width
                        source: "go-previous-symbolic"
                        fallback: "arrow-left-symbolic"
                        rotation: snapshot.expanded ? 180 : 0
                        color: snapshot.expanded ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    }
                    TrayIcon {
                        objectName: snapshot.expanded ? "trayPreviewPointer" : "trayPreviewRestPointer"
                        visible: snapshot.expanded
                        x: arrow.width * 0.46
                        y: arrow.height * 0.53
                        width: root.iconSize + Kirigami.Units.smallSpacing
                        height: width
                        source: "cursor-arrow-symbolic"
                        fallback: "preferences-desktop-cursors"
                    }
                }

                Rectangle {
                    objectName: snapshot.expanded ? "trayAutoHidePreviewCritical" : "trayPreviewRestCritical"
                    implicitWidth: root.iconSize
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.16)
                    border.width: 1
                    border.color: Kirigami.Theme.negativeTextColor
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(root.iconSize * 0.46)
                        height: width
                        radius: width / 2
                        color: Kirigami.Theme.negativeTextColor
                    }
                }
                TrayIcon { source: "battery-full-symbolic"; fallback: "battery-full" }
                TrayIcon { source: "notifications-symbolic"; fallback: "notifications" }
            }
        }
    }
}
