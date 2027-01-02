// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../../components"

// Keep the displayed value tied to the confirmed device during a switch.
ComboBox {
    id: root
    required property var service
    property bool reducedMotion: false
    signal settingsRequested()
    displayText: root.service?.activeFriendlyName || root.Accessible.name
    Accessible.description: root.service?.activeTransportLabel || ""
    readonly property real availableWidthForMenu: Window.width > 0 ? Window.width : Kirigami.Units.gridUnit * 24
    wheelEnabled: false
    onVisibleChanged: if (!visible && popup) popup.close()
    PunchiPointerCursor {}
    PunchiBalloonTooltip {
        targetItem: root
        visible: root.hovered && !root.popup.visible
        text: [root.Accessible.name, root.service?.activeFriendlyName,
            root.service?.activeTransportLabel].filter(Boolean).join(" · ")
        textFormat: Text.PlainText
    }
    popup: Popup {
        id: menu
        y: root.height + Kirigami.Units.smallSpacing
        x: Math.round(root.width - width)
        width: Math.min(root.availableWidthForMenu - 2 * margins,
            Math.max(root.width, Kirigami.Units.gridUnit * 16))
        margins: Kirigami.Units.smallSpacing
        padding: Kirigami.Units.smallSpacing
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        onOpened: (content.item as PunchiTopBarAudioOutputSelector)?.focusSelection()
        contentItem: Loader {
            id: content
            active: menu.visible
            sourceComponent: PunchiTopBarAudioOutputSelector {
                id: picker
                outputs: root.service?.outputs || []
                activeId: root.service?.activeId || ""
                maximumVisibleRows: 3
                embedded: true
                reducedMotion: root.reducedMotion
                property string selectedId: ""
                busy: !!root.service?.requestPending
                failure: selectedId && !busy ? root.service?.lastError || "" : ""
                onOutputSelected: id => {
                    selectedId = id
                    if (id === activeId) menu.close()
                    else if (root.service) root.service.selectOutput(id)
                }
                Connections {
                    target: root.service
                    ignoreUnknownSignals: true
                    function onOutputSwitchConfirmed(id, sink) {
                        if (id === picker.selectedId) menu.close()
                    }
                }
                onSoundSettingsRequested: {
                    menu.close()
                    root.settingsRequested()
                }
            }
        }
    }
}
