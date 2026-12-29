// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// Windows category. KWin owns window placement and the native tiling editor; this
// page only opens KWin's own editor through the injected action and never
// applies a layout, spacing or padding change itself.
ColumnLayout {
    id: root
    property var settings: null
    property var tilingEditor: null
    property var minimizeEffectController: null
    readonly property var minimizeEffectOptions: {
        const controller = root.minimizeEffectController
        const items = [
            {effect: "system", label: qsTr("Follow KDE"), selectable: true},
            {effect: "none", label: qsTr("No Effect"), selectable: true}
        ]
        if (controller && controller.squashAvailable)
            items.push({effect: "squash", label: qsTr("Squash"), selectable: true})
        if (controller && controller.magicLampAvailable)
            items.push({effect: "magiclamp", label: qsTr("Magic Lamp"), selectable: true})
        if (root.settings === null && controller && controller.effect === "other")
            items.push({effect: "other", label: qsTr("Other"), selectable: false})
        return items
    }
    readonly property int minimizeEffectIndex: {
        const current = root.settings !== null
            ? String(root.settings.minimizeEffect || "system")
            : (root.minimizeEffectController ? String(root.minimizeEffectController.effect || "none") : "system")
        const index = root.minimizeEffectOptions.findIndex(item => item.effect === current)
        return index >= 0 ? index : 0
    }
    spacing: Kirigami.Units.largeSpacing
    function focusFirst(): void { editTilingButton.forceActiveFocus() }
    function refreshEditor(): void {
        if (root.tilingEditor !== null && typeof root.tilingEditor.refresh === "function")
            root.tilingEditor.refresh()
    }
    onTilingEditorChanged: root.refreshEditor()
    onVisibleChanged: if (visible) root.refreshEditor()
    Component.onCompleted: root.refreshEditor()
    PunchiSettingsCard {
        Layout.fillWidth: true
        title: qsTr("Tiling")
        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Native tiling editor")
            showSeparator: false
            PunchiShortcutKeycaps {
                id: tilingShortcut
                shortcutObjectName: "tilingEditorShortcut"
                shortcutText: editTilingButton.enabled ? root.tilingEditor.shortcutText : ""
            }
            Button {
                id: editTilingButton
                objectName: "openTilingEditor"
                text: qsTr("Edit tiling layout")
                Accessible.name: text
                Accessible.description: tilingShortcut.shortcutTokens.map(token => token.label).join(" + ")
                enabled: root.tilingEditor !== null && root.tilingEditor.available === true
                onClicked: if (root.tilingEditor !== null) root.tilingEditor.open()
            }
        }
        Label {
            objectName: "tilingEditorNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: qsTr("Opens KWin's native tiling editor, where you can split, move or remove custom tiles and choose the direction and place of each one. KWin saves the layout. To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }
    PunchiSettingsCard {
        objectName: "windowsMinimizeEffectCard"
        Layout.fillWidth: true
        title: qsTr("Minimizing")
        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Minimize windows using")
            showSeparator: false
            ComboBox {
                id: minimizeEffectCombo
                objectName: "windowsMinimizeEffect"
                Layout.minimumWidth: implicitWidth
                Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 11)
                enabled: root.minimizeEffectController !== null
                    && root.minimizeEffectController.available === true
                model: root.minimizeEffectOptions.map(item => item.label)
                currentIndex: root.minimizeEffectIndex
                Accessible.name: qsTr("Minimize windows using")
                onActivated: function(index) {
                    const option = root.minimizeEffectOptions[index]
                    if (option && option.selectable) {
                        if (root.settings !== null) root.settings.minimizeEffect = option.effect
                        else if (root.minimizeEffectController !== null && option.effect !== "system")
                            root.minimizeEffectController.setEffect(option.effect)
                    }
                    minimizeEffectCombo.currentIndex = Qt.binding(() => root.minimizeEffectIndex)
                }
                onModelChanged: minimizeEffectCombo.currentIndex = Qt.binding(() => root.minimizeEffectIndex)
            }
        }
        Label {
            objectName: "windowsMinimizeEffectNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: qsTr("Follow KDE leaves KWin untouched. Choosing another effect applies it while Punchi runs, saves your choice for future starts, and restores KDE's previous value on clean shutdown.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }
    Item { Layout.fillHeight: true }
}
