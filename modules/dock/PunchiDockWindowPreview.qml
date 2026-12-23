// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects as Effects
import org.kde.kirigami as Kirigami
import "../../adapters/kde"
import "../../components"
import "../../config"
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiPaging.js" as PunchiPaging

// One in-dock window preview. For a single window the frame starts at the
// magnified icon rectangle and shows only the captured image plus close button.
// For two or more eligible windows of the same application, the outer frame,
// overlay arrows, close button, and bottom indicator strip stay fixed while
// only the inner image slides horizontally (A16).
Item {
    id: root
    objectName: "dock-window-preview"

    property rect startFrame: Qt.rect(0, 0, 0, 0)
    property rect targetFrame: Qt.rect(0, 0, 0, 0)
    property real progress: 0
    property real sideLeft: 0
    property real sideRight: 0
    property string source: ""
    property string windowTitle: ""
    property int groupCount: 0
    property int groupIndex: 0
    property int indicatorReserve: 0
    property int slideDirection: 0
    property bool reducedMotion: false
    property var paletteValue: null
    property bool interactive: root.progress >= 0.35
        && (root.source.length > 0 || root.isGroup)
    property bool closable: false
    property bool decorationActive: true

    readonly property bool isGroup: root.groupCount >= 2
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
    readonly property real surfaceOpacity: {
        const p = root.boundedProgress
        if (p <= 0) return 0
        if (p >= 0.28) return 1
        const t = p / 0.28
        return t * t * (3 - 2 * t)
    }
    readonly property real contentOpacity: {
        const p = root.boundedProgress
        if (p <= 0.25) return 0
        if (p >= 0.8) return 1
        const t = (p - 0.25) / 0.55
        return t * t * (3 - 2 * t)
    }
    readonly property bool hovered: pointer.hovered
        || closeButton.hovered
        || prevButton.hovered
        || nextButton.hovered
        || dotsHover.hovered
    readonly property real effectiveIndicatorReserve: root.isGroup
        ? Math.max(0, root.indicatorReserve) : 0
    readonly property bool transitioning: slideAnim.running

    property string outgoingSource: ""
    property int activeSlideDirection: 0
    property real slideOffset: 0
    property var wheelState: PunchiPaging.createWheelState()

    signal activated()
    signal newWindowRequested()
    signal contextMenuRequested()
    signal closeWindowRequested()
    signal imageFailed()
    signal prevRequested()
    signal nextRequested()
    signal selectIndexRequested(int index)

    x: root.frame.x
    y: root.frame.y
    width: root.frame.width
    height: root.frame.height
    visible: root.boundedProgress > 0
    enabled: true
    z: 100
    Accessible.ignored: true

    function triggerSlide(previousSource: string, direction: int): void {
        slideAnim.stop()
        if (!root.isGroup || root.reducedMotion || Kirigami.Units.longDuration <= 0
                || direction === 0 || previousSource.length === 0) {
            root.outgoingSource = ""
            root.activeSlideDirection = 0
            root.slideOffset = 0
            return
        }
        root.outgoingSource = previousSource
        root.activeSlideDirection = direction > 0 ? 1 : -1
        root.slideOffset = 0
        slideAnim.start()
    }

    function resetWheel(): void {
        PunchiPaging.resetWheelState(root.wheelState)
    }

    function handleGroupWheel(handlerAxis: int, event): bool {
        if (!root.isGroup || !root.interactive) return false
        const result = PunchiPaging.consumeWheelEvent(root.wheelState, handlerAxis, event)
        if (result.step > 0) root.nextRequested()
        else if (result.step < 0) root.prevRequested()
        return result.accepted
    }

    onVisibleChanged: if (!visible) {
        slideAnim.stop()
        root.outgoingSource = ""
        root.slideOffset = 0
        root.resetWheel()
    }
    onGroupIndexChanged: root.resetWheel()
    onGroupCountChanged: if (root.groupCount <= 1) {
        slideAnim.stop()
        root.outgoingSource = ""
        root.slideOffset = 0
        root.resetWheel()
    }

    NumberAnimation {
        id: slideAnim
        target: root
        property: "slideOffset"
        from: 0
        to: 1
        duration: 180
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.move
        onFinished: {
            root.outgoingSource = ""
            root.activeSlideDirection = 0
            root.slideOffset = 0
        }
    }

    PunchiDockMetrics { id: metrics }

    Item {
        id: cardArea
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.max(0, root.height - root.effectiveIndicatorReserve)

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

        Item {
            id: imageViewport
            objectName: "previewImageViewport"
            anchors.fill: parent
            clip: true

            Image {
                id: outgoingImage
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width
                x: root.outgoingSource.length > 0
                    ? -root.activeSlideDirection * root.slideOffset * parent.width : 0
                source: root.outgoingSource
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
                opacity: root.contentOpacity
                visible: root.outgoingSource.length > 0 && root.transitioning
                layer.enabled: visible
                layer.effect: Effects.MultiEffect {
                    maskEnabled: true
                    maskSource: roundedMask
                }
                Accessible.ignored: true
            }

            Image {
                id: content
                objectName: "previewImage"
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width
                x: root.transitioning && root.activeSlideDirection !== 0
                    ? root.activeSlideDirection * (1 - root.slideOffset) * parent.width : 0
                source: root.source
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
                opacity: root.contentOpacity
                visible: root.source.length > 0
                layer.enabled: visible
                layer.effect: Effects.MultiEffect {
                    maskEnabled: true
                    maskSource: roundedMask
                }
                Accessible.ignored: true
                onStatusChanged: {
                    if (status === Image.Error) root.imageFailed()
                }
            }

            // Neutral placeholder when a group window frame is still loading or
            // unavailable; never shows the previous window under the new title.
            Label {
                id: placeholderTitle
                objectName: "previewPlaceholderTitle"
                anchors.centerIn: parent
                width: Math.max(0, parent.width - Kirigami.Units.gridUnit * 4)
                visible: root.isGroup && root.source.length === 0
                opacity: root.contentOpacity
                text: root.windowTitle
                color: root.paletteValue ? root.paletteValue.text : Kirigami.Theme.textColor
                font: Kirigami.Theme.smallFont
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            WheelHandler {
                id: groupWheelVertical
                objectName: "previewWheelVertical"
                orientation: Qt.Vertical
                enabled: root.isGroup && root.interactive
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    event.accepted = root.handleGroupWheel(2, event)
                }
            }

            WheelHandler {
                id: groupWheelHorizontal
                objectName: "previewWheelHorizontal"
                orientation: Qt.Horizontal
                enabled: root.isGroup && root.interactive
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    event.accepted = root.handleGroupWheel(1, event)
                }
            }
        }

        // Fixed rounded mask matching the card frame.
        Item {
            id: roundedMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                radius: metrics.previewRadius
                color: "white"
                antialiasing: true
            }
        }

        Item {
            anchors.fill: parent
            z: 0
            Accessible.ignored: true

            TapHandler {
                acceptedButtons: Qt.LeftButton
                enabled: root.interactive && !root.transitioning
                    && !closeButton.hovered && !closeButton.down
                    && !prevButton.hovered && !prevButton.down
                    && !nextButton.hovered && !nextButton.down
                onTapped: root.activated()
            }
            TapHandler {
                acceptedButtons: Qt.MiddleButton
                enabled: root.interactive && !root.transitioning
                onTapped: root.newWindowRequested()
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                enabled: root.interactive && !root.transitioning
                onTapped: root.contextMenuRequested()
            }
        }

        // Fallback backdrop keeps close icon legible over bright/dark frames.
        Rectangle {
            anchors.centerIn: closeButton
            width: closeButton.width
            height: closeButton.height
            radius: width / 2
            z: 1
            visible: closeButton.visible && !closeButton.usingDecoration
            opacity: closeButton.opacity
            color: Qt.alpha(root.paletteValue ? root.paletteValue.window : Kirigami.Theme.backgroundColor, 0.85)
            border.width: 1
            border.color: Qt.alpha(root.paletteValue ? root.paletteValue.mid : Kirigami.Theme.disabledTextColor, 0.7)
            Accessible.ignored: true
        }

        PunchiDecorationButton {
            id: closeButton
            objectName: "previewCloseButton"
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Kirigami.Units.smallSpacing
            z: 2
            visible: root.interactive && root.closable && !root.transitioning
            opacity: root.contentOpacity
            role: "close"
            decorationImagePath: decorationButtons.pathFor("close")
            decorationButtonSize: decorationButtons.buttonSize
            decorationActive: root.decorationActive
            activePointerStates: true
            fallbackIconName: "window-close"
            Accessible.name: qsTr("Close window")
            onClicked: if (!root.transitioning) root.closeWindowRequested()
        }

        ToolButton {
            id: prevButton
            objectName: "previewPrevButton"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.smallSpacing
            width: Kirigami.Units.iconSizes.medium
            height: Kirigami.Units.iconSizes.medium
            z: 2
            visible: root.isGroup && root.interactive
            opacity: root.contentOpacity
            focusPolicy: Qt.NoFocus
            icon.name: "go-previous-symbolic"
            Accessible.name: qsTr("Previous window")
            PunchiPointerCursor {}
            onClicked: root.prevRequested()
            background: Rectangle {
                radius: width / 2
                color: Qt.alpha(root.paletteValue ? root.paletteValue.window : Kirigami.Theme.backgroundColor,
                    prevButton.hovered ? 0.92 : 0.72)
                border.width: 1
                border.color: Qt.alpha(root.paletteValue ? root.paletteValue.mid : Kirigami.Theme.disabledTextColor, 0.55)
            }
        }

        ToolButton {
            id: nextButton
            objectName: "previewNextButton"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: Kirigami.Units.smallSpacing
            width: Kirigami.Units.iconSizes.medium
            height: Kirigami.Units.iconSizes.medium
            z: 2
            visible: root.isGroup && root.interactive
            opacity: root.contentOpacity
            focusPolicy: Qt.NoFocus
            icon.name: "go-next-symbolic"
            Accessible.name: qsTr("Next window")
            PunchiPointerCursor {}
            onClicked: root.nextRequested()
            background: Rectangle {
                radius: width / 2
                color: Qt.alpha(root.paletteValue ? root.paletteValue.window : Kirigami.Theme.backgroundColor,
                    nextButton.hovered ? 0.92 : 0.72)
                border.width: 1
                border.color: Qt.alpha(root.paletteValue ? root.paletteValue.mid : Kirigami.Theme.disabledTextColor, 0.55)
            }
        }
    }

    Item {
        id: indicatorBar
        objectName: "previewIndicatorBar"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.effectiveIndicatorReserve
        visible: root.isGroup && root.boundedProgress > 0.25
        opacity: root.contentOpacity

        HoverHandler {
            id: dotsHover
            enabled: indicatorBar.visible
        }

        PunchiPageDots {
            id: pageDots
            objectName: "previewPageDots"
            anchors.centerIn: parent
            count: root.groupCount
            currentIndex: root.groupIndex
            maxDots: 5
            reducedMotion: root.reducedMotion
            paletteValue: root.paletteValue
            itemLabel: qsTr("Window")
            onSelectRequested: index => root.selectIndexRequested(index)
        }
    }

    HoverHandler {
        id: pointer
        enabled: root.visible
        blocking: false
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    PunchiDecorationButtonProvider { id: decorationButtons }
}
