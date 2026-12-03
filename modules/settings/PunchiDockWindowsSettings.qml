// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// Windows category. KWin owns window placement and the native tiling editor; this
// page only opens KWin's own editor through the injected action and never
// applies a layout, spacing or padding change itself.
ColumnLayout {
    id: root
    property var tilingEditor: null
    spacing: Kirigami.Units.largeSpacing
    function focusFirst(): void { editTilingButton.forceActiveFocus() }
    function refreshEditor(): void {
        if (root.tilingEditor !== null && typeof root.tilingEditor.refresh === "function")
            root.tilingEditor.refresh()
    }
    onTilingEditorChanged: root.refreshEditor()
    Component.onCompleted: root.refreshEditor()
    PunchiSettingsCard {
        Layout.fillWidth: true
        title: qsTr("Tiling")
        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Native tiling editor")
            showSeparator: false
            Button {
                id: editTilingButton
                objectName: "openTilingEditor"
                text: qsTr("Edit tiling layout")
                Accessible.name: text
                enabled: root.tilingEditor !== null && root.tilingEditor.available === true
                onClicked: if (root.tilingEditor !== null) root.tilingEditor.open()
            }
        }
        // Explains what the native editor does, not only how it is opened. The
        // shortcut is configurable in KDE's own shortcut settings and is not
        // duplicated here.
        Label {
            objectName: "tilingEditorNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: qsTr("Opens KWin's native tiling editor (the same action as Meta+T), where you can split, move or remove custom tiles and choose the direction and place of each one. KWin saves the layout. To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }
    Item { Layout.fillHeight: true }
}
