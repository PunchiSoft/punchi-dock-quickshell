// SPDX-License-Identifier: GPL-3.0-or-later
// Reused from Punchi Dock Remastered.
import QtQuick
import "../config/PunchiMotion.js" as PunchiMotion

Item {
    id: root

    required property int duration
    property bool secondaryHopEnabled: true
    property real progress: 0
    readonly property bool running: hops.running || settling.running

    visible: false
    Accessible.ignored: true

    function play() {
        if (running || duration <= 0) {
            return
        }
        hops.start()
    }

    function settle(interval: int) {
        hops.stop()
        settling.duration = Math.max(0, interval)
        settling.start()
    }

    function reset() {
        hops.stop()
        settling.stop()
        progress = 0
    }

    SequentialAnimation {
        id: hops
        NumberAnimation {
            target: root
            property: "progress"
            to: 1
            duration: Math.round(root.duration * 1.4)
            easing.type: PunchiMotion.referenceOutQuad
        }
        NumberAnimation {
            target: root
            property: "progress"
            to: 0
            duration: Math.round(root.duration * 1.2)
            easing.type: PunchiMotion.referenceInQuad
        }
        NumberAnimation {
            target: root
            property: "progress"
            to: root.secondaryHopEnabled ? 0.8 : 0
            duration: root.secondaryHopEnabled ? Math.round(root.duration * 1.25) : 0
            easing.type: PunchiMotion.referenceOutQuad
        }
        NumberAnimation {
            target: root
            property: "progress"
            to: 0
            duration: root.secondaryHopEnabled ? Math.round(root.duration * 1.15) : 0
            easing.type: PunchiMotion.referenceInQuad
        }
    }

    NumberAnimation {
        id: settling
        target: root
        property: "progress"
        to: 0
        easing.type: PunchiMotion.referenceOutCubic
    }
}
