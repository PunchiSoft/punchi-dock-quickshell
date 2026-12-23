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
// For two or more eligible windows of the same application, the reserved space,
// overlay arrows, close button, and bottom indicator strip stay fixed while
// each image slides horizontally with its own fitted backing, outline, and mask (A16).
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
    property string selectedDesktopId: ""
    property string selectedWinId: ""
    property int groupCount: 0
    property int groupIndex: 0
    property int indicatorReserve: 0
    property bool showArrows: true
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
        || (prevButton.visible && prevButton.hovered)
        || (nextButton.visible && nextButton.hovered)
        || dotsHover.hovered
    readonly property real effectiveIndicatorReserve: root.isGroup
        ? Math.max(0, root.indicatorReserve) : 0
    readonly property bool transitioning: slideAnim.running
    readonly property int slideDuration: !root.reducedMotion && Kirigami.Units.longDuration > 0
        ? Math.max(260, Math.round(Kirigami.Units.longDuration * 1.4)) : 0
    readonly property real slideGap: Kirigami.Units.smallSpacing * 2
    readonly property color surfaceColor: root.paletteValue
        ? root.paletteValue.window : Kirigami.Theme.backgroundColor
    readonly property color borderColor: root.paletteValue
        ? root.paletteValue.mid : Kirigami.Theme.disabledTextColor
    readonly property color iconTextColor: root.paletteValue
        ? root.paletteValue.text : Kirigami.Theme.textColor

    property string outgoingSource: ""
    property int activeSlideDirection: 0
    property real slideOffset: 0
    property string closePressedDesktopId: ""
    property string closePressedWinId: ""
    property string tapPressedDesktopId: ""
    property string tapPressedWinId: ""
    property bool steppingFromWheel: false
    property var wheelState: PunchiPaging.createWheelState()

    signal activated()
    signal exactActivated(string desktopId, string winId)
    signal newWindowRequested()
    signal contextMenuRequested()
    signal closeWindowRequested()
    signal exactCloseRequested(string desktopId, string winId)
    signal imageFailed()
    signal prevRequested()
    signal nextRequested()
    signal stepRequested(int delta)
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
        const nextDir = direction > 0 ? 1 : -1
        if (!root.isGroup || root.slideDuration <= 0 || direction === 0
                || previousSource.length === 0) {
            slideAnim.stop()
            root.outgoingSource = ""
            root.activeSlideDirection = 0
            root.slideOffset = 0
            return
        }
        // Redirect from the current visible offset when reversing or chaining rapidly.
        const continuing = slideAnim.running && root.activeSlideDirection === nextDir
        const startOffset = continuing ? Math.min(0.65, root.slideOffset) : 0
        slideAnim.stop()
        root.outgoingSource = previousSource
        root.activeSlideDirection = nextDir
        root.slideOffset = startOffset
        slideAnim.from = startOffset
        slideAnim.to = 1
        slideAnim.duration = Math.max(60, Math.round(root.slideDuration * (1 - startOffset)))
        slideAnim.start()
    }

    function resetWheel(): void {
        PunchiPaging.resetWheelState(root.wheelState)
    }

    function resetPressGuards(): void {
        root.closePressedDesktopId = ""
        root.closePressedWinId = ""
        root.tapPressedDesktopId = ""
        root.tapPressedWinId = ""
    }

    function handleGroupWheel(handlerAxis: int, event): bool {
        if (!root.isGroup || !root.interactive) return false
        const result = PunchiPaging.consumeWheelEvent(root.wheelState, handlerAxis, event)
        if (result.step !== 0) {
            root.steppingFromWheel = true
            root.stepRequested(result.step)
            root.steppingFromWheel = false
        }
        return result.accepted
    }

    onVisibleChanged: if (!visible) {
        slideAnim.stop()
        root.outgoingSource = ""
        root.slideOffset = 0
        root.resetWheel()
        root.resetPressGuards()
    }
    onSelectedWinIdChanged: {
        // Any change of selected identity invalidates an in-flight press.
        if (root.closePressedWinId !== root.selectedWinId) {
            root.closePressedDesktopId = ""
            root.closePressedWinId = ""
        }
        if (root.tapPressedWinId !== root.selectedWinId) {
            root.tapPressedDesktopId = ""
            root.tapPressedWinId = ""
        }
    }
    onGroupIndexChanged: if (!root.steppingFromWheel) root.resetWheel()
    onGroupCountChanged: if (root.groupCount <= 1) {
        slideAnim.stop()
        root.outgoingSource = ""
        root.slideOffset = 0
        root.resetWheel()
    }
    onReducedMotionChanged: if (root.reducedMotion && slideAnim.running) {
        slideAnim.stop()
        root.outgoingSource = ""
        root.activeSlideDirection = 0
        root.slideOffset = 0
    }

    NumberAnimation {
        id: slideAnim
        target: root
        property: "slideOffset"
        from: 0
        to: 1
        duration: root.slideDuration
        easing.type: Easing.BezierSpline
        // Leaves immediately and settles softly without the abrupt whip of `move`.
        easing.bezierCurve: PunchiMotion.drawer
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

        // Each slide owns its solid backing, fitted mask, captured pixels,
        // loading title, and crisp border so switching aspect ratios never
        // stretches pixels, flashes a hollow border, or floats bare text.
        component PreviewSlide: Item {
            id: slide
            required property bool outgoing

            width: imageViewport.width
            height: imageViewport.height
            visible: !outgoing || (root.transitioning && root.outgoingSource.length > 0)
            readonly property real slideTravel: width + root.slideGap
            x: root.transitioning
                ? root.activeSlideDirection * ((outgoing ? 0 : 1) - root.slideOffset) * slide.slideTravel : 0

            readonly property bool ready: picture.status === Image.Ready
                && picture.paintedWidth > 0 && picture.paintedHeight > 0
            readonly property real cornerRadius: Math.max(0, metrics.surfaceRadius
                + (metrics.previewRadius - metrics.surfaceRadius) * root.boundedProgress)
            readonly property real frameWidth: slide.ready ? picture.paintedWidth : slide.width
            readonly property real frameHeight: slide.ready ? picture.paintedHeight : slide.height
            readonly property bool showFrame: slide.ready || !slide.outgoing

            Rectangle {
                id: backing
                objectName: slide.outgoing ? "previewOutgoingBacking" : "previewBacking"
                anchors.centerIn: parent
                anchors.alignWhenCentered: false
                width: slide.frameWidth
                height: slide.frameHeight
                radius: slide.cornerRadius
                visible: slide.showFrame
                opacity: root.surfaceOpacity
                color: root.surfaceColor
                antialiasing: true
                Accessible.ignored: true
            }

            Image {
                id: picture
                objectName: slide.outgoing ? "previewOutgoingImage" : "previewImage"
                anchors.fill: parent
                source: slide.outgoing ? root.outgoingSource : root.source
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
                opacity: root.contentOpacity
                visible: slide.ready
                layer.enabled: visible
                layer.effect: Effects.MultiEffect {
                    maskEnabled: true
                    maskSource: roundedMask
                }
                Accessible.ignored: true
                onStatusChanged: {
                    if (!slide.outgoing && status === Image.Error) root.imageFailed()
                }
            }

            // MultiEffect samples the whole image item including letterbox
            // margins; align the opaque mask strictly to the painted pixels.
            Item {
                id: roundedMask
                anchors.fill: parent
                visible: false
                layer.enabled: slide.visible && slide.ready
                Rectangle {
                    objectName: slide.outgoing ? "previewOutgoingMask" : "previewMask"
                    anchors.centerIn: parent
                    anchors.alignWhenCentered: false
                    width: slide.frameWidth
                    height: slide.frameHeight
                    radius: slide.cornerRadius
                    color: "white"
                    antialiasing: true
                }
            }

            Label {
                id: placeholderTitle
                objectName: "previewPlaceholderTitle"
                anchors.centerIn: parent
                width: Math.max(0, slide.frameWidth - Kirigami.Units.gridUnit * 4)
                visible: root.isGroup && !slide.outgoing && !slide.ready
                    && root.windowTitle.length > 0
                opacity: root.contentOpacity
                text: root.windowTitle
                color: root.iconTextColor
                font: Kirigami.Theme.smallFont
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Rectangle {
                id: outline
                objectName: slide.outgoing ? "previewOutgoingOutline" : "previewOutline"
                anchors.centerIn: parent
                anchors.alignWhenCentered: false
                width: slide.frameWidth
                height: slide.frameHeight
                visible: slide.showFrame
                opacity: root.surfaceOpacity
                radius: slide.cornerRadius
                color: "transparent"
                border.width: metrics.borderWidth
                border.color: root.borderColor
                antialiasing: true
                Accessible.ignored: true
            }
        }

        Item {
            id: imageViewport
            objectName: "previewImageViewport"
            anchors.fill: parent
            clip: true

            PreviewSlide { outgoing: true }
            PreviewSlide { outgoing: false }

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

        Item {
            anchors.fill: parent
            z: 0
            Accessible.ignored: true

            TapHandler {
                acceptedButtons: Qt.LeftButton
                enabled: root.interactive && !root.transitioning
                    && !closeButton.hovered && !closeButton.down
                    && (!prevButton.visible || (!prevButton.hovered && !prevButton.down))
                    && (!nextButton.visible || (!nextButton.hovered && !nextButton.down))
                onPressedChanged: {
                    if (pressed) {
                        root.tapPressedDesktopId = root.selectedDesktopId
                        root.tapPressedWinId = root.selectedWinId
                    }
                }
                onTapped: {
                    if (root.isGroup) {
                        const desk = root.tapPressedDesktopId
                        const win = root.tapPressedWinId
                        root.tapPressedDesktopId = ""
                        root.tapPressedWinId = ""
                        if (!root.transitioning && desk.length > 0 && win.length > 0
                                && desk === root.selectedDesktopId
                                && win === root.selectedWinId) {
                            root.exactActivated(desk, win)
                        }
                        return
                    }
                    root.activated()
                }
                onCanceled: {
                    root.tapPressedDesktopId = ""
                    root.tapPressedWinId = ""
                }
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
            color: Qt.alpha(root.surfaceColor, 0.85)
            border.width: 1
            border.color: Qt.alpha(root.borderColor, 0.7)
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
            onPressed: {
                root.closePressedDesktopId = root.selectedDesktopId
                root.closePressedWinId = root.selectedWinId
            }
            onCanceled: {
                root.closePressedDesktopId = ""
                root.closePressedWinId = ""
            }
            onClicked: {
                if (root.transitioning) return
                if (root.isGroup) {
                    const desk = root.closePressedDesktopId
                    const win = root.closePressedWinId
                    root.closePressedDesktopId = ""
                    root.closePressedWinId = ""
                    // Cancel if the window changed or disappeared between press and release.
                    if (desk.length > 0 && win.length > 0
                            && desk === root.selectedDesktopId
                            && win === root.selectedWinId) {
                        root.exactCloseRequested(desk, win)
                    }
                    return
                }
                root.closeWindowRequested()
            }
        }

        // Explicit Kirigami.Icon contentItem keeps arrows visible under
        // org.kde.desktop/ToolButton.qml, which draws icon.name inside background.
        ToolButton {
            id: prevButton
            objectName: "previewPrevButton"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.smallSpacing
            width: Kirigami.Units.iconSizes.medium
            height: Kirigami.Units.iconSizes.medium
            z: 2
            visible: root.isGroup && root.showArrows && root.interactive
            opacity: root.contentOpacity
            focusPolicy: Qt.NoFocus
            Accessible.name: qsTr("Previous window")
            PunchiPointerCursor {}
            onClicked: root.prevRequested()
            contentItem: Item {
                Kirigami.Icon {
                    objectName: "previewPrevIcon"
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    source: "go-previous-symbolic"
                    fallback: "arrow-left"
                    isMask: true
                    color: root.iconTextColor
                    Accessible.ignored: true
                }
            }
            background: Rectangle {
                radius: width / 2
                color: Qt.alpha(root.surfaceColor, prevButton.hovered ? 0.92 : 0.72)
                border.width: 1
                border.color: Qt.alpha(root.borderColor, 0.55)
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
            visible: root.isGroup && root.showArrows && root.interactive
            opacity: root.contentOpacity
            focusPolicy: Qt.NoFocus
            Accessible.name: qsTr("Next window")
            PunchiPointerCursor {}
            onClicked: root.nextRequested()
            contentItem: Item {
                Kirigami.Icon {
                    objectName: "previewNextIcon"
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    source: "go-next-symbolic"
                    fallback: "arrow-right"
                    isMask: true
                    color: root.iconTextColor
                    Accessible.ignored: true
                }
            }
            background: Rectangle {
                radius: width / 2
                color: Qt.alpha(root.surfaceColor, nextButton.hovered ? 0.92 : 0.72)
                border.width: 1
                border.color: Qt.alpha(root.borderColor, 0.55)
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
