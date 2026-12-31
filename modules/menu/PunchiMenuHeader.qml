// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../components"
import "../../adapters/kde"

// Header of the fullscreen menu. The reference presentation centres the search
// entry under the distribution identity; the compact presentation replaces the
// entry with a two-island stage: a search circle and the session capsule, merged
// while the search is in use. Every control is a real focus stop, so the keyboard
// path never depends on the pointer.
Item {
    id: root

    property string distributionName: ""
    property string distributionLogo: ""
    property bool showDistributionName: true
    property bool textShadow: false
    property string closeButtonPosition: "right"
    // One text for both presentations. Each visible entry binds to it and reports
    // user edits, so switching presentation keeps the query and the two entries
    // never fight over one alias.
    property string searchText: ""
    property bool motionEnabled: true
    // Reference header or the compact two-island stage.
    property bool compactPresentation: false
    // Shared session intents, forwarded to the menu window. This view only reads
    // capabilities and emits the request; the service owns the action.
    property var sessionActions: null
    // Compact stage: false = islands apart, true = the search pill is merged and
    // the session capsule is absorbed.
    property bool searchMerged: false
    // Compact stage: show the Suspend/Restart/Shut Down/Log Out capsule beside
    // the search circle. When hidden, the search circle sits centered on screen
    // and keeps its hover and elastic merge animations.
    property bool showSessionControls: true
    // The pointer hover animation configured for the menu (none, individual,
    // pulse or bounce), shared with the application cells through one motion
    // component per island.
    property string hoverAnimation: "pulse"

    PunchiMenuHoverMotion {
        id: searchHoverMotion
        hovered: root.compactSearchHovered
        motionEnabled: root.motionEnabled
        animationMode: root.hoverAnimation
    }
    PunchiMenuHoverMotion {
        id: sessionHoverMotion
        hovered: sessionIsland.pointerHovered
        motionEnabled: root.motionEnabled
        animationMode: root.hoverAnimation
    }

    // Current pointer motion of each island, exposed for the component tests.
    readonly property real hoverScale: searchHoverMotion.scale
    readonly property real sessionHoverScale: sessionHoverMotion.scale

    // The frame is an accessibility affordance for keyboard focus; a pointer
    // hover uses the same small motion as the application cells instead. The
    // hover flag is pushed by the pass-through area instead of reading a later
    // id from a root binding, which evaluates before the child exists.
    readonly property bool compactSearchKeyboardFocus: searchToggle.activeFocus
        || compactSearch.activeFocus
    property bool compactSearchPointerHovered: false
    readonly property bool compactSearchHovered: !root.searchMerged
        && root.compactSearchPointerHovered

    // Roughly a fifth of the surface, as in the reference, with a floor a
    // placeholder still fits and a ceiling that stops it spanning the menu.
    property int searchWidth: Math.round(Math.max(Kirigami.Units.gridUnit * 12,
        Math.min(Kirigami.Units.gridUnit * 26, width * 0.18)))

    readonly property bool closeOnLeft: root.closeButtonPosition === "left"
    readonly property bool closeButtonVisible: root.closeButtonPosition !== "hidden"
    readonly property int controlSize: Kirigami.Units.gridUnit * 2
    // 10 px at the reference 40 px island, expressed through the theme metrics.
    readonly property int islandGap: Math.round(Kirigami.Units.smallSpacing * 2.5)
    readonly property int sessionCapsuleWidth: root.showSessionControls
        ? sessionIsland.capsuleWidth : 0
    readonly property int splitIslandsWidth: root.showSessionControls
        ? root.controlSize + root.islandGap + root.sessionCapsuleWidth
        : root.controlSize
    // The stage always reserves the merged width, so a presentation change or the
    // morph never reflows the column or moves the title row.
    readonly property int islandStageWidth: Math.max(
        root.splitIslandsWidth + Kirigami.Units.smallSpacing * 2,
        Math.min(root.searchWidth,
            Math.max(root.splitIslandsWidth, root.width - root.controlSize * 2)))

    signal searchEdited(string text)
    signal closeRequested()
    signal searchFocusRequested()
    // The compact search was collapsed by its own control, so the caller can move
    // focus back to the grid.
    signal searchCollapsed()
    // Escape reached the compact search entry; the menu window decides between
    // collapsing the islands and closing the surface.
    signal escapeRequested()
    signal sessionActionRequested(string action)

    implicitHeight: Math.max(content.implicitHeight, root.controlSize)

    Shortcut {
        sequence: "Escape"
        // The compact presentation routes Escape through the menu window so one
        // press collapses the islands before a later one closes the menu.
        enabled: !root.compactPresentation
        onActivated: root.closeRequested()
    }

    function activeSearchField(): var {
        return root.compactPresentation ? compactSearch : search
    }

    function focusSearch(): void {
        if (root.compactPresentation) root.searchMerged = true
        const field = root.activeSearchField()
        field.forceActiveFocus()
        // A key that started the search already filled the field; keep the
        // caret after it instead of selecting the first glyph.
        field.cursorPosition = field.text.length
    }

    function expandCompactSearch(): void {
        root.searchMerged = true
        Qt.callLater(function() {
            if (!root.searchMerged) return
            compactSearch.forceActiveFocus()
            compactSearch.cursorPosition = compactSearch.text.length
        })
    }

    function collapseCompactSearch(clearText): void {
        if (clearText && root.searchText.length > 0) {
            root.searchText = ""
            root.searchEdited("")
        }
        root.searchMerged = false
    }

    function resetCompactState(): void {
        root.searchMerged = false
    }

    function setSearchText(text): void {
        if (root.searchText === text) return
        root.searchText = text
    }



    onCompactPresentationChanged: root.searchMerged = false

    // Pinned to the surface corner instead of the centred row: the original menu
    // kept one close affordance in the configured corner and let the header stay
    // symmetrical. The menu window places this header at its shared chrome gutter
    // on both axes, so the control keeps one distance from the top and the side
    // edge at every screen size.
    PunchiDecorationButton {
        objectName: "menuCloseButton"
        visible: root.closeButtonVisible
        anchors.top: parent.top
        anchors.left: root.closeOnLeft ? parent.left : undefined
        anchors.right: root.closeOnLeft ? undefined : parent.right
        width: root.controlSize
        height: root.controlSize
        role: "close"
        // The decoration of the user's window, with a theme icon as fallback so the
        // control is never invisible when the decoration ships no button.
        decorationImagePath: decorationButtons.pathFor("close")
        decorationButtonSize: decorationButtons.buttonSize
        fallbackIconName: "window-close"
        activePointerStates: true
        Accessible.name: qsTr("Close menu")
        onClicked: root.closeRequested()
    }
    PunchiDecorationButtonProvider { id: decorationButtons }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: titleRow.implicitHeight
            visible: root.distributionName.length > 0

            RowLayout {
                id: titleRow
                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                    Layout.preferredWidth: implicitWidth
                    Layout.preferredHeight: implicitHeight
                    roundToIconSize: true
                    source: root.distributionLogo
                    visible: root.showDistributionName
                        && root.distributionLogo.length > 0 && valid
                    Accessible.ignored: true
                }
                PunchiPopupShadowLabel {
                    objectName: "menuDistributionTitle"
                    shadowEnabled: root.textShadow
                    text: root.showDistributionName ? root.distributionName : ""
                    font.family: Kirigami.Theme.defaultFont.family
                    // Kirigami.Heading level 2 is 1.20x the default point size.
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                    font.weight: Font.Normal
                    color: Kirigami.Theme.textColor
                    Accessible.role: Accessible.Heading
                    Accessible.name: root.distributionName
                }
            }
        }

        // Reference presentation: one centred search pill.
        RowLayout {
            visible: !root.compactPresentation
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            PunchiMenuSearchField {
                id: search
                Layout.preferredWidth: root.searchWidth
                Layout.preferredHeight: root.controlSize
                motionEnabled: root.motionEnabled
                text: root.searchText
                onTextEdited: {
                    root.searchText = text
                    root.searchEdited(text)
                }
                onCleared: {
                    root.searchText = ""
                    root.searchEdited("")
                    root.searchFocusRequested()
                }
                Keys.onEscapePressed: root.closeRequested()
            }
        }

        // Compact presentation: search circle and session capsule. While merged the
        // circle grows into the reference pill and the capsule is absorbed.
        Item {
            id: islandRow
            objectName: "menuCompactStageRow"
            visible: root.compactPresentation
            Layout.fillWidth: true
            Layout.preferredHeight: root.controlSize

            // The compact strip is an exception to the backdrop's click-to-close
            // behaviour: a blank click inside it stays inside the menu.
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Row {
                id: islandStage
                anchors.centerIn: parent
                height: root.controlSize
                // Reference spacing: the islands pack together while merging.
                spacing: root.searchMerged || !root.showSessionControls ? 0 : root.islandGap
                Behavior on spacing {
                    enabled: root.motionEnabled
                    NumberAnimation {
                        duration: 360
                        easing.type: PunchiMotion.referenceOutCubic
                    }
                }

                Rectangle {
                    id: searchIsland
                    objectName: "menuCompactSearchIsland"
                    height: root.controlSize
                    width: root.searchMerged ? root.islandStageWidth : root.controlSize
                    radius: height / 2
                    clip: true
                    // The reference's island surface and frame: a theme-background
                    // wash with a subtle outline that becomes the focus colour while
                    // the pill is merged or holds keyboard focus. Pointer hover is a
                    // small menu-configured motion, never a frame.
                    readonly property bool keyboardFocused: root.compactSearchKeyboardFocus
                    color: Qt.alpha(Qt.tint(Kirigami.Theme.backgroundColor,
                        Qt.alpha(Kirigami.Theme.textColor, 0.14)), 0.88)
                    // The frame is the keyboard-focus affordance; a pointer
                    // hover keeps the focus outline invisible and only moves.
                    border.width: root.searchMerged || searchIsland.keyboardFocused ? 1 : 0
                    border.color: Kirigami.Theme.focusColor
                    Rectangle {
                        objectName: "menuCompactSearchSurfaceOutline"
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.20)
                        visible: searchIsland.border.width === 0
                        Accessible.ignored: true
                    }
                    scale: searchHoverMotion.scale
                    transform: [
                        Scale {
                            origin.x: searchIsland.width / 2
                            origin.y: searchIsland.height
                            xScale: searchHoverMotion.hopStretchX
                            yScale: searchHoverMotion.hopStretchY
                        },
                        Translate { y: searchHoverMotion.hopOffset }
                    ]

                    Behavior on width {
                        enabled: root.motionEnabled
                        NumberAnimation {
                            duration: 680
                            easing.type: PunchiMotion.referenceOutElastic
                            easing.amplitude: PunchiMotion.expansionElasticAmplitude
                            easing.period: PunchiMotion.expansionElasticPeriod
                        }
                    }

                    // One glyph for both states: it lives in the island instead
                    // of the button or the entry, so it never changes size or
                    // position between the circle and the pill.
                    Kirigami.Icon {
                        id: searchGlyph
                        objectName: "menuCompactSearchGlyph"
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: Kirigami.Units.iconSizes.small
                        source: "system-search-symbolic"
                        isMask: true
                        color: Kirigami.Theme.textColor
                        x: root.searchMerged
                            ? Kirigami.Units.smallSpacing
                            : Math.round((searchIsland.width - width) / 2)
                        Accessible.ignored: true
                        Behavior on x {
                            enabled: root.motionEnabled
                            NumberAnimation {
                                duration: Kirigami.Units.shortDuration
                                easing.type: PunchiMotion.referenceOutCubic
                            }
                        }
                    }

                    Controls.ToolButton {
                        id: searchToggle
                        objectName: "menuCompactSearchToggle"
                        anchors.fill: parent
                        visible: !root.searchMerged
                        background: null
                        display: Controls.AbstractButton.IconOnly
                        // The island draws the single glyph; the button owns the
                        // accessible name and the click target.
                        contentItem: Item { Accessible.ignored: true }
                        text: qsTr("Search applications")
                        Accessible.name: text
                        focusPolicy: Qt.TabFocus
                        Controls.ToolTip.visible: root.compactSearchPointerHovered
                        Controls.ToolTip.text: text
                        Controls.ToolTip.delay: Kirigami.Units.toolTipDelay
                        onClicked: root.expandCompactSearch()

                        // Qt 6 Controls expose no cursor shape, so the hand of the
                        // interactive island lives on a pass-through mouse area.
                        MouseArea {
                            id: searchCursorArea
                            objectName: "menuCompactSearchCursor"
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: root.compactSearchPointerHovered
                                = searchCursorArea.containsMouse
                        }
                    }

                    PunchiMenuSearchField {
                        id: compactSearch
                        objectName: "menuCompactSearchField"
                        anchors.fill: parent
                        frameless: true
                        showIcon: false
                        motionEnabled: root.motionEnabled
                        trailingInset: splitButton.visible
                            ? splitButton.width + Kirigami.Units.smallSpacing : 0
                        enabled: root.searchMerged
                        opacity: root.searchMerged ? 1 : 0
                        visible: root.searchMerged || opacity > 0.001
                        text: root.searchText
                        onTextEdited: {
                            root.searchText = text
                            root.searchEdited(text)
                        }
                        onCleared: {
                            root.searchText = ""
                            root.searchEdited("")
                            root.searchFocusRequested()
                        }
                        Keys.onEscapePressed: function(event) {
                            event.accepted = true
                            root.escapeRequested()
                        }
                        // The field appears after the pill has passed the
                        // collision, as in the reference; the fade out is
                        // immediate so a split never looks delayed.
                        Behavior on opacity {
                            enabled: root.motionEnabled
                            SequentialAnimation {
                                PauseAnimation {
                                    duration: root.searchMerged
                                        ? Kirigami.Units.shortDuration : 0
                                }
                                NumberAnimation {
                                    duration: Kirigami.Units.shortDuration
                                    easing.type: PunchiMotion.referenceOutCubic
                                }
                            }
                        }
                    }

                    Controls.ToolButton {
                        id: splitButton
                        objectName: "menuCompactSplit"
                        visible: root.searchMerged
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: Kirigami.Units.smallSpacing
                        width: Math.round(root.controlSize * 0.8)
                        height: width
                        // A mouse click must not leave a keyboard focus ring.
                        focusPolicy: Qt.TabFocus
                        display: Controls.AbstractButton.IconOnly
                        Accessible.name: qsTr("Close search")
                        // Reference control: a circular close affordance inside
                        // the merged pill, with the icon only.
                        background: Rectangle {
                            radius: height / 2
                            color: splitButton.hovered || splitButton.activeFocus
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
                                : "transparent"
                            border.width: splitButton.activeFocus ? 1 : 0
                            border.color: Kirigami.Theme.focusColor
                        }
                        contentItem: Kirigami.Icon {
                            anchors.centerIn: parent
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            source: "window-close-symbolic"
                            isMask: true
                            color: Kirigami.Theme.textColor
                            Accessible.ignored: true
                        }
                        Controls.ToolTip.visible: splitButton.hovered
                        Controls.ToolTip.text: qsTr("Close search")
                        Controls.ToolTip.delay: Kirigami.Units.toolTipDelay
                        onClicked: {
                            root.collapseCompactSearch(true)
                            root.searchCollapsed()
                        }

                        MouseArea {
                            objectName: "menuCompactSplitCursor"
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }

                PunchiMenuSessionIsland {
                    id: sessionIsland
                    objectName: "menuSessionIsland"
                    readonly property int splitWidth: root.sessionCapsuleWidth
                    height: root.controlSize
                    width: root.searchMerged || !root.showSessionControls ? 0 : sessionIsland.splitWidth
                    // The capsule collapses to a sliver and fades while the search
                    // pill grows, as in the reference.
                    clip: true
                    scale: root.searchMerged ? 0.78 : sessionHoverMotion.scale
                    transform: [
                        Scale {
                            origin.x: sessionIsland.width / 2
                            origin.y: sessionIsland.height
                            xScale: sessionHoverMotion.hopStretchX
                            yScale: sessionHoverMotion.hopStretchY
                        },
                        Translate { y: sessionHoverMotion.hopOffset }
                    ]
                    opacity: root.searchMerged || !root.showSessionControls ? 0 : 1
                    visible: root.showSessionControls && opacity > 0.001
                    controlSize: root.controlSize
                    motionEnabled: root.motionEnabled
                    sessionActions: root.sessionActions
                    enabled: root.showSessionControls && !root.searchMerged
                    onActionRequested: function(action) { root.sessionActionRequested(action) }

                    Behavior on width {
                        enabled: root.motionEnabled
                        NumberAnimation {
                            duration: 540
                            easing.type: PunchiMotion.referenceOutElastic
                            easing.amplitude: PunchiMotion.capsuleElasticAmplitude
                            easing.period: PunchiMotion.capsuleElasticPeriod
                        }
                    }
                    Behavior on opacity {
                        enabled: root.motionEnabled
                        NumberAnimation { duration: 180 }
                    }
                    Behavior on scale {
                        enabled: root.motionEnabled
                        NumberAnimation {
                            duration: 240
                            easing.type: PunchiMotion.referenceOutCubic
                        }
                    }
                }

            }
        }
    }
}
