// SPDX-License-Identifier: GPL-3.0-or-later
// Rendered fixture for the dock right-click menu. It places the production
// PunchiDockContextContent in an isolated window and captures the dock
// background menu and the pinned-app menu with the text shadow on and off, then
// the Move to Desktop and More submenus. It is evidence tooling, not a product
// view: the assertions live in the QML tests.
//@ pragma UseQApplication
//@ pragma RespectSystemStyle
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami
import "../../../components"
import "../../../modules/dock"

ShellRoot {
    id: probe
    readonly property string imageDir: Quickshell.env("PUNCHI_CTX_IMAGES") || ""
    readonly property var captureNames: [
        "dock-background-shadow-on",
        "dock-background-shadow-off",
        "app-menu-shadow-on",
        "app-menu-shadow-off",
        "app-menu-desktop-submenu",
        "app-menu-more-submenu"
    ]
    property int step: 0
    property bool finished: false
    property var samples: []
    readonly property real devicePixelRatio: win.devicePixelRatio
    readonly property var appActions: [
        {actionId: "new-window", name: "New Window", icon: "window-new"},
        {actionId: "open-terminal", name: "Open in Terminal", icon: "utilities-terminal"}
    ]
    readonly property var windowState: ({
        available: true,
        desktopChangeable: true,
        virtualDesktops: ["desktop-1"],
        onAllDesktops: false,
        movable: true,
        resizable: true,
        maximizable: true,
        maximized: false,
        minimizable: true,
        minimized: false,
        keepAbove: false,
        keepBelow: false,
        fullscreenable: true,
        fullscreen: false,
        canSetNoBorder: true,
        noBorder: false,
        canHideFromCapture: true,
        excludedFromCapture: false,
        closable: true
    })
    readonly property var desktops: [
        {id: "desktop-1", name: "Desktop 1", current: true},
        {id: "desktop-2", name: "Desktop 2", current: false}
    ]

    QtObject {
        id: fixtureSettings
        property bool menuTextShadow: true
        property bool effectiveReducedMotion: true
        property string panelMode: "autohide"
        property bool magnificationEnabled: true
        property string dockEdge: "bottom"
        property bool fanSupported: true
        function container(id) { return null }
    }

    Window {
        id: win
        visible: true
        width: 520
        height: 860
        color: "#20242b"
        Item {
            anchors.fill: parent
            PunchiDockContextContent {
                id: menu
                x: 16
                y: 16
                settings: fixtureSettings
                dockBackground: true
                pointerEmphasis: false
                actions: []
                windowActions: probe.windowState
                virtualDesktops: probe.desktops
                pinned: true
            }
        }
    }

    function findItem(parent, name) {
        const items = parent.children || []
        for (let index = 0; index < items.length; ++index) {
            if (items[index].objectName === name) return items[index]
            const nested = findItem(items[index], name)
            if (nested) return nested
        }
        return null
    }

    function sampleRow(name) {
        const row = findItem(menu, name)
        if (!row) return {name: name, missing: true}
        const label = findItem(row, "popupRowLabel")
        const marquee = findItem(row, "popupRowMarqueeLabel")
        const icon = findItem(row, "popupRowIcon")
        return {
            name: name,
            visible: row.visible,
            text: String(row.text || ""),
            enabled: row.enabled,
            marked: !!row.marked,
            submenu: !!row.submenu,
            leftPadding: row.leftPadding,
            topPadding: row.topPadding,
            spacing: row.spacing,
            implicitHeight: row.implicitHeight,
            iconBoxWidth: row.icon.width,
            iconBoxHeight: row.icon.height,
            rowY: row.mapToItem(menu, 0, 0).y,
            rowHeight: row.height,
            iconX: icon ? icon.mapToItem(menu, 0, 0).x : -1,
            iconY: icon ? icon.mapToItem(menu, 0, 0).y : -1,
            renderedIconWidth: icon ? icon.width : -1,
            renderedIconScale: icon ? icon.scale : -1,
            fontFamily: row.font.family,
            fontPointSize: row.font.pointSize,
            fontPixelSize: row.font.pixelSize,
            labelHeight: label ? label.height : -1,
            labelWidth: label ? label.width : -1,
            labelContentWidth: label ? label.contentWidth : -1,
            labelElideRight: label ? label.elide === Text.ElideRight : false,
            labelNoWrap: label ? label.wrapMode === Text.NoWrap : false,
            labelVerticalCenter: label ? label.verticalAlignment === Text.AlignVCenter : false,
            shadowEnabled: label ? label.shadowEnabled : false,
            shadowAvailable: label ? label.shadowAvailable : false,
            shadowOpacity: label ? label.shadowOpacity : -1,
            shadowBlur: label ? label.shadowBlur : -1,
            shadowOffset: label ? label.shadowOffset : -1,
            marqueeVisible: marquee ? marquee.visible : false
        }
    }

    function configure(index) {
        const appMenu = index >= 2
        menu.dockBackground = !appMenu
        menu.actions = appMenu ? probe.appActions : []
        menu.windowActions = appMenu ? probe.windowState : ({})
        menu.virtualDesktops = appMenu ? probe.desktops : []
        menu.pinned = appMenu
        fixtureSettings.menuTextShadow = index === 0 || index === 2
        const windowRows = findItem(menu, "dockWindowActions")
        if (windowRows)
            windowRows.openSubmenu = index === 4 ? "desktops"
                : index === 5 ? "window" : ""
    }

    function advance() {
        if (probe.finished) return
        if (probe.step >= probe.captureNames.length) {
            probe.finished = true
            console.warn("PUNCHI_CTX_DONE " + JSON.stringify({
                devicePixelRatio: probe.devicePixelRatio,
                imageDir: probe.imageDir,
                theme: {
                    fontFamily: Kirigami.Theme.defaultFont.family,
                    fontPointSize: Kirigami.Theme.defaultFont.pointSize,
                    fontPixelSize: Kirigami.Theme.defaultFont.pixelSize,
                    textColor: String(Kirigami.Theme.textColor),
                    backgroundColor: String(Kirigami.Theme.backgroundColor)
                },
                units: {
                    gridUnit: Kirigami.Units.gridUnit,
                    smallSpacing: Kirigami.Units.smallSpacing,
                    mediumSpacing: Kirigami.Units.mediumSpacing,
                    iconSmall: Kirigami.Units.iconSizes.small
                },
                menu: {
                    width: menu.width,
                    height: menu.height,
                    implicitWidth: menu.implicitWidth,
                    implicitHeight: menu.implicitHeight
                },
                samples: probe.samples
            }))
            Qt.quit()
            return
        }
        probe.configure(probe.step)
        probe.step += 1
        frame.start()
    }

    Timer {
        id: frame
        interval: 180
        onTriggered: {
            const name = probe.captureNames[probe.step - 1]
            const dockBackground = probe.step <= 2
            probe.samples.push({
                capture: name,
                dockBackground: dockBackground,
                textShadow: fixtureSettings.menuTextShadow,
                contentWidth: menu.width,
                contentHeight: menu.height,
                rows: dockBackground
                    ? ["dockAutoHideAction", "dockMagnificationAction",
                        "dockPositionSubmenu", "configureDockAction"]
                        .map(probe.sampleRow)
                    : ["desktopAction-new-window", "desktopAction-open-terminal",
                        "moveToDesktopSubmenu",
                        "moreWindowActionsSubmenu", "closeWindowAction",
                        "unpinDockAction", "configureDockAction"]
                        .map(probe.sampleRow)
            })
            menu.grabToImage(function(result) {
                const target = probe.imageDir + "/" + name + ".png"
                if (!result.saveToFile(target)) {
                    console.error("PUNCHI_CTX_FAILED_CAPTURE " + target)
                    Qt.quit()
                    return
                }
                probe.advance()
            })
        }
    }

    Component.onCompleted: probe.advance()
}
