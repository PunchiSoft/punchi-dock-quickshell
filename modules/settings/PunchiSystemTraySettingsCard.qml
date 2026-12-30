// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiPanelItems.js" as PunchiPanelItems

// Built-in panel indicator placement rules in Settings -> Panel -> System tray.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    objectName: "systemTraySettingsCard"
    title: qsTr("System indicators")
    Layout.fillWidth: true

    readonly property var entries: [
        {id: "wifi", text: qsTr("Wi-Fi"), icon: "network-wireless-symbolic", fallback: "network-wireless"},
        {id: "bluetooth", text: qsTr("Bluetooth"), icon: "network-bluetooth-symbolic", fallback: "network-bluetooth"},
        {id: "brightness", text: qsTr("Brightness"), icon: "brightness-high-symbolic", fallback: "brightness-high"},
        {id: "volume", text: qsTr("Volume"), icon: "audio-volume-high-symbolic", fallback: "audio-volume-high"},
        {id: "media", text: qsTr("Media"), icon: "media-playback-start-symbolic", fallback: "media-playback-start"},
        {id: "storage", text: qsTr("Removable storage"), icon: "device-notifier-symbolic", fallback: "device-notifier"},
        {id: "clipboard", text: qsTr("Clipboard"), icon: "klipper-symbolic", fallback: "edit-paste-symbolic"},
        {id: "keyboard", text: qsTr("Keyboard layout"), icon: "input-keyboard-symbolic", fallback: "input-keyboard"},
        {id: "keylocks", text: qsTr("Keyboard locks & input"), icon: "input-caps-on-symbolic", fallback: "input-keyboard-symbolic"},
        {id: "kdeconnect", text: qsTr("KDE Connect"), icon: "kdeconnect-symbolic", fallback: "kdeconnect"},
        {id: "vault", text: qsTr("Plasma Vault"), icon: "plasmavault-symbolic", fallback: "plasmavault"},
        {id: "camera", text: qsTr("Camera"), icon: "camera-on-symbolic", fallback: "camera-web-symbolic"},
        {id: "printers", text: qsTr("Printers"), icon: "printer-symbolic", fallback: "printer"},
        {id: "notifications", text: qsTr("Notifications"), icon: "notification-inactive-symbolic", fallback: "notifications"},
        {id: "desktopPeek", text: qsTr("Peek at Desktop"), icon: "user-desktop-symbolic", fallback: "user-desktop"}
    ]
    readonly property var modeLabels: [
        qsTr("Automatic"),
        qsTr("Always show"),
        qsTr("Only in control centre")
    ]
    function focusFirst(): void {
        showAllSwitch.forceActiveFocus(Qt.TabFocusReason)
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show all indicators")
        Switch {
            id: showAllSwitch
            objectName: "controlCenterShowAll"
            Accessible.name: qsTr("Show all indicators")
            checked: !!(root.settings && root.settings.panelShowAll)
            onToggled: if (root.settings) root.settings.panelShowAll = checked
        }
    }

    Rectangle {
        objectName: "controlCenterShowAllNotice"
        visible: !!(root.settings && root.settings.panelShowAll)
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        implicitHeight: showAllNoticeLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.12)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.35)
        Label {
            id: showAllNoticeLabel
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            text: qsTr("Show all is overriding individual placement in the panel. Saved options below are preserved.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
    }

    Repeater {
        model: root.entries
        delegate: PunchiSettingsSegmentedSelector {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            text: row.modelData.text
            iconSource: row.modelData.icon
            iconFallback: row.modelData.fallback
            iconIsMask: true
            reserveIconSlot: true
            controlObjectName: "controlCenterMode-" + row.modelData.id
            options: row.modelData.id === "keylocks"
                ? [qsTr("Automatic (on-screen alert)"), qsTr("Show in panel"), qsTr("Hidden")]
                : (row.modelData.id === "clipboard" || row.modelData.id === "notifications"
                    || row.modelData.id === "keyboard" || row.modelData.id === "kdeconnect"
                    || row.modelData.id === "vault" || row.modelData.id === "camera"
                    || row.modelData.id === "printers"
                    ? [root.modeLabels[0], root.modeLabels[1], qsTr("Hidden")] : root.modeLabels)
            mutedOverride: !!(root.settings && root.settings.panelShowAll)
            showSeparator: row.index + 1 < root.entries.length
            currentIndex: PunchiPanelItems.modes.indexOf(
                PunchiPanelItems.mode(root.settings ? root.settings.panelItemModes : ({}), row.modelData.id))
            toolTipText: currentIndex === 2
                ? qsTr("This icon may appear temporarily when you need to take an important action.")
                : ""
            onActivated: function(index) {
                if (!root.settings) return
                const modes = Object.assign({}, root.settings.panelItemModes)
                modes[row.modelData.id] = PunchiPanelItems.modes[index]
                root.settings.panelItemModes = modes
            }
        }
    }
}
