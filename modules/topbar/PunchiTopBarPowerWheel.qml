// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

WheelHandler {
    id: root
    property var energy: null

    enabled: !!root.energy?.canStepProfile
    acceptedDevices: PointerDevice.Mouse
    target: null
    onWheel: event => {
        const delta = event.angleDelta.y
        if (delta === 0) {
            event.accepted = false
            return
        }
        const steps = Math.round(Math.abs(delta) / 120)
        event.accepted = true
        root.energy.stepProfile((event.inverted ? 1 : -1) * Math.sign(delta) * steps)
    }
}
