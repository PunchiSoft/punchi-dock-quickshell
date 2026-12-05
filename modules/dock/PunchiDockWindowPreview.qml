// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects as Effects
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// One in-dock window preview. The surface starts exactly at the magnified icon
// rectangle and grows from the same progress the dock uses for its layout, so
// closing reverses from the current geometry instead of restarting. The icon
// itself stays in PunchiDockTile; this item is the container that receives the
// captured frame.
Item {
    id: root
    objectName: "dock-window-preview"

    property rect startFrame: Qt.rect(0, 0, 0, 0)
    property rect targetFrame: Qt.rect(0, 0, 0, 0)
    property real progress: 0
    property real sideLeft: 0
    property real sideRight: 0
    property string source: ""
    property bool reducedMotion: false
    property var paletteValue: null
    property bool interactive: root.progress >= 0.35 && root.source.length > 0
    readonly property real boundedProgress: Math.max(0, Math.min(1, root.progress))
    readonly property rect frame: {
        const p = root.boundedProgress
        const start = root.startFrame
        const target = root.targetFrame
        const x = start.x + (target.x - start.x) * p + root.sideLeft
        const y = start.y + (target.y - start.y) * p
        const width = start.width + (target.width - start.width) * p
        const height = start.height + (target.height - start.height) * p
        return Qt.rect(x, y, Math.max(0, width), Math.max(0, height))
    }
    // Surface dissolves into the icon across the lower progress band so closing
    // never leaves an opaque empty card covering the returning icon.
    readonly property real surfaceOpacity: {
        const p = root.boundedProgress
        if (p <= 0) return 0
        if (p >= 0.28) return 1
        const t = p / 0.28
        return t * t * (3 - 2 * t)
    }
    // Content reveals after the container has started moving. It is one image,
    // so it has no layout to resize; the frame's geometry is the only animation.
    readonly property real contentOpacity: {
        const p = root.boundedProgress
        if (p <= 0.25) return 0
        if (p >= 0.8) return 1
        const t = (p - 0.25) / 0.55
        return t * t * (3 - 2 * t)
    }
    property bool hovered: false
    signal activated()
    signal newWindowRequested()
    signal contextMenuRequested()
    signal imageFailed()

    x: root.frame.x
    y: root.frame.y
    width: root.frame.width
    height: root.frame.height
    visible: root.boundedProgress > 0
    enabled: true
    z: 100
    Accessible.ignored: true

    PunchiDockMetrics { id: metrics }

    PunchiAntialiasedSurface {
        id: surface
        anchors.fill: parent
        visible: root.visible
        opacity: root.surfaceOpacity
        Rectangle {
            anchors.fill: parent
            radius: Math.max(0, metrics.surfaceRadius
                + (metrics.previewRadius - metrics.surfaceRadius) * root.boundedProgress)
            color: root.paletteValue ? root.paletteValue.window : Kirigami.Theme.backgroundColor
            border.width: metrics.borderWidth
            border.color: root.paletteValue ? root.paletteValue.mid : Kirigami.Theme.disabledTextColor
        }
    }

    Image {
        id: content
        anchors.fill: parent
        source: root.source
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        smooth: true
        opacity: root.contentOpacity
        visible: root.source.length > 0
        layer.enabled: visible
        layer.samples: 4
        layer.effect: Effects.MultiEffect {
            maskEnabled: true
            maskSource: roundedMask
        }
        Accessible.ignored: true
        onStatusChanged: {
            if (status === Image.Error) root.imageFailed()
        }
    }

    // The captured frame is content-only and has square corners. Mask it to the
    // same theme radius as the container; the mask is fixed at the final radius
    // so it is not rebuilt on every animation frame.
    Item {
        id: roundedMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.samples: 4
        Rectangle {
            anchors.fill: parent
            radius: metrics.previewRadius
            color: "white"
            antialiasing: true
        }
    }

    HoverHandler {
        id: pointer
        enabled: root.visible
        blocking: false
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onHoveredChanged: root.hovered = hovered
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        enabled: root.interactive
        onTapped: root.activated()
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        enabled: root.interactive
        onTapped: root.newWindowRequested()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        enabled: root.interactive
        onTapped: root.contextMenuRequested()
    }
}
