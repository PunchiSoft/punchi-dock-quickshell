// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Wayland
import org.kde.kirigami as Kirigami

// Transient click-through native Punchi Balloon/OSD for audio warnings:
// - System volume raised above 100% (5 s hold, single active notice, no focus theft)
// - First explicit activation of a PunchiSound mode (listening precautions)
PunchiTopBarNotificationOsd {
    id: root
    required property string warningKind
    property int volumePercent: 100

    labelText: root.warningKind === "volume-boost"
        ? qsTr("Volume above 100% (%1%). Prolonged high volume can damage your hearing or speakers.")
            .arg(root.volumePercent)
        : qsTr("Listening precautions: Lower the volume before switching outputs. Excessive volume can damage your hearing or speakers. Digital peak control cannot guarantee safe listening levels.")
    anchors.bottom: true
    anchors.right: true
    cardMaxWidth: Math.round(Kirigami.Units.gridUnit * 22)
    maximumLines: 12
    holdDuration: 5000
    appIcon: "dialog-warning-symbolic"
    tint: Kirigami.Theme.neutralTextColor
    WlrLayershell.namespace: "punchi-dock-quickshell:audio-warning-osd"
}
