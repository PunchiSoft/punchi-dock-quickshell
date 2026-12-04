// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiControlCenterItems.js" as PunchiControlCenterItems

ColumnLayout {
    id: root
    property var controls: null
    property var omittedEntries: ({})
    property bool reducedMotion: false
    property var itemModes: ({})
    property bool showAll: false
    signal settingsRequested(string module)
    spacing: Kirigami.Units.smallSpacing
            PunchiTopBarSection {
                id: mediaSection
                objectName: "topBarMediaSection"
                Layout.fillWidth: true
                visible: (media.forceVisible || !root.omittedEntries.media)
                    && PunchiControlCenterItems.visible(root.itemModes, root.showAll, "media", root.controls !== null
                        && root.controls.media !== null && root.controls.media.available === true)
                PunchiTopBarMediaControl {
                    id: media
                    reducedMotion: root.reducedMotion
                    forceVisible: PunchiControlCenterItems.forced(root.itemModes, root.showAll, "media")
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.media : null
                }
            }
}
