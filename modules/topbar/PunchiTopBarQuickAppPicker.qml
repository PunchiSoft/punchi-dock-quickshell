// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

FocusScope {
    id: root
    objectName: "topBarQuickAppPicker"
    z: 1

    property var applicationSearch: null
    property var pinnedApps: []
    property int maximumQuickApps: 10
    property string searchQuery: ""

    readonly property int pinnedCount: root.pinnedApps ? root.pinnedApps.length : 0
    readonly property bool atLimit: root.pinnedCount >= root.maximumQuickApps

    signal backRequested()
    signal appSelected(string desktopId)

    function focusFirst(): void {
        if (searchField.visible && searchField.enabled)
            searchField.forceActiveFocus(Qt.PopupFocusReason)
        else
            backButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    function resetSearch(): void {
        root.searchQuery = ""
        if (searchField.text.length > 0) searchField.text = ""
    }

    Binding {
        target: root.applicationSearch
        property: "query"
        value: root.searchQuery
        when: root.applicationSearch !== null && root.enabled
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            ToolButton {
                id: backButton
                objectName: "quickAppPickerBackButton"
                PunchiPointerCursor {}
                icon.name: "go-previous"
                Accessible.name: qsTr("Back")
                onClicked: root.backRequested()
            }

            Label {
                Layout.fillWidth: true
                text: qsTr("Add quick app")
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Label {
                objectName: "quickAppPickerCount"
                text: qsTr("%1 / %2").arg(root.pinnedCount).arg(root.maximumQuickApps)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
        }

        TextField {
            id: searchField
            objectName: "quickAppPickerSearch"
            Layout.fillWidth: true
            placeholderText: qsTr("Search applications…")
            Accessible.name: qsTr("Search applications")
            text: root.searchQuery
            onTextEdited: root.searchQuery = text
            Keys.onDownPressed: event => {
                if (appList.count > 0) {
                    appList.currentIndex = 0
                    appList.forceActiveFocus(Qt.TabFocusReason)
                    event.accepted = true
                }
            }
        }

        ListView {
            id: appList
            objectName: "quickAppPickerList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
            boundsBehavior: Flickable.StopAtBounds
            model: root.applicationSearch
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: listScrollBar
            }

            delegate: ItemDelegate {
                id: appRow
                required property int index
                required property string desktopId
                required property string name
                required property string iconName
                required property string appIconName
                required property string description

                readonly property bool isPinned: (root.pinnedApps || []).indexOf(appRow.desktopId) >= 0
                readonly property bool selectable: !appRow.isPinned && !root.atLimit && appRow.desktopId.length > 0

                objectName: "quickAppPickerRow-" + appRow.desktopId
                width: Math.max(0, appList.width - listScrollBar.clearance)
                PunchiPointerCursor { enabled: appRow.selectable }
                enabled: appRow.selectable
                hoverEnabled: true
                Accessible.name: appRow.name.length > 0 ? appRow.name : appRow.desktopId
                Accessible.description: appRow.isPinned ? qsTr("Already added") : appRow.description

                onClicked: {
                    if (appRow.selectable)
                        root.appSelected(appRow.desktopId)
                }

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        source: appRow.appIconName.length > 0 ? appRow.appIconName
                            : (appRow.iconName.length > 0 ? appRow.iconName : "application-x-executable")
                        isMask: false
                        opacity: appRow.selectable ? 1.0 : 0.5
                        Accessible.ignored: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Label {
                            Layout.fillWidth: true
                            text: appRow.name.length > 0 ? appRow.name : appRow.desktopId
                            elide: Text.ElideRight
                            opacity: appRow.selectable ? 1.0 : 0.6
                        }

                        Label {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: appRow.isPinned ? qsTr("Pinned") : appRow.description
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.disabledTextColor
                            elide: Text.ElideRight
                        }
                    }

                    Kirigami.Icon {
                        visible: appRow.isPinned
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        source: "checkmark"
                        color: Kirigami.Theme.disabledTextColor
                        Accessible.ignored: true
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                visible: appList.count === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.disabledTextColor
                text: root.searchQuery.trim().length > 0
                    ? qsTr("No matching applications")
                    : qsTr("No applications available")
            }
        }
    }
}
