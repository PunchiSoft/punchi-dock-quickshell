// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings

    readonly property bool arrowsAvailable: root.settings.windowPreviewGeometry !== "off"
        && root.settings.dockEdge === "bottom"

    objectName: "dockWindowPreviewsCard"
    Layout.fillWidth: true
    title: qsTr("Window thumbnails")

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Window previews")
        showSeparator: root.arrowsAvailable
        ComboBox {
            objectName: "windowPreviewGeometry"
            Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 13)
            model: [qsTr("Expand width and height"), qsTr("Expand width only"), qsTr("Off")]
            currentIndex: ["both", "width", "off"].indexOf(root.settings.windowPreviewGeometry)
            Accessible.name: qsTr("Window previews")
            onActivated: root.settings.windowPreviewGeometry = ["both", "width", "off"][currentIndex]
        }
    }
    PunchiSettingsRow {
        objectName: "windowPreviewShowArrowsRow"
        Layout.fillWidth: true
        visible: root.arrowsAvailable
        text: qsTr("Show side arrows")
        showSeparator: false
        Switch {
            id: showArrowsSwitch
            objectName: "windowPreviewShowArrows"
            checked: root.settings.windowPreviewShowArrows
            Accessible.name: qsTr("Show side arrows")
            onToggled: root.settings.windowPreviewShowArrows = showArrowsSwitch.checked
        }
    }
    Label {
        objectName: "windowPreviewShowArrowsHelp"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.arrowsAvailable
        text: qsTr("You can also browse windows with the wheel or with two fingers.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }
}
