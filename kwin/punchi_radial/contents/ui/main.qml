// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import org.kde.kwin as KWin
import org.kde.plasma.core as PlasmaCore
import "RadialDecoration.js" as RadialDecoration
import "RadialPreferences.js" as RadialPreferences

// KWin/WindowSwitcher package root. Kept strictly minimal with a single
// direct Item child because KWin's SwitcherItem exposes a singular default
// `item` property: adding a second root child would break KWin's dialog
// discovery and keyboard event delivery.
KWin.TabBoxSwitcher {
    id: tabBox

    property string surfaceSource: "RadialSurface.qml"

    function modelRowCount(): int {
        if (!tabBox.model)
            return 0
        if (typeof tabBox.model.rowCount === "function")
            return Math.max(0, Number(tabBox.model.rowCount()) || 0)
        if (typeof tabBox.model.count === "number")
            return Math.max(0, tabBox.model.count)
        return 0
    }

    function canCloseWindows(): bool {
        return !!(tabBox.model && typeof tabBox.model.close === "function")
    }

    function activateWindow(index: int): void {
        const count = modelRowCount()
        if (index < 0 || index >= count)
            return
        if (tabBox.model && typeof tabBox.model.activate === "function")
            tabBox.model.activate(index)
    }

    function closeWindow(index: int): void {
        const count = modelRowCount()
        if (index < 0 || index >= count)
            return
        if (tabBox.model && typeof tabBox.model.close === "function")
            tabBox.model.close(index)
    }

    Item {
        id: host

        Instantiator {
            id: dialogInstantiator
            active: tabBox.visible

            delegate: PlasmaCore.Dialog {
                id: switcherDialog
                location: PlasmaCore.Types.Floating
                visible: true
                flags: Qt.Popup | Qt.X11BypassWindowManagerHint
                backgroundHints: PlasmaCore.Types.NoBackground

                x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - dialogRoot.width) / 2)
                y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - dialogRoot.height) / 2)

                mainItem: FocusScope {
                    id: dialogRoot
                    focus: true
                    implicitWidth: activeSurface ? activeSurface.implicitWidth : 320
                    implicitHeight: activeSurface ? activeSurface.implicitHeight : 240
                    width: implicitWidth
                    height: implicitHeight

                    Settings {
                        id: radialSettings
                        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)
                            + "/punchi-dock-quickshell/radial-switcher.conf"
                        category: "Radial"
                        property int version: 1
                        property string size: "normal"
                        property int capacity: 8
                        property string hoverAnimation: "radialHop"
                        property bool showApplicationName: true
                        property bool showWindowTitle: true
                        property bool showPageDots: true
                        property bool animatePageTransitions: true
                        property bool animateCenterTransitions: true
                        property string ringMode: "fixed"
                    }

                    Settings {
                        id: kwinDecorationSettings
                        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation)
                            + "/kwinrc"
                        category: "org.kde.kdecoration2"
                    }

                    Settings {
                        id: auroraeThemeLayoutSettings
                        category: "Layout"
                    }

                    property string decorationClosePath: ""
                    property size decorationButtonSize: Qt.size(16, 16)

                    function resolveDecorationClose(): void {
                        kwinDecorationSettings.sync()
                        const library = String(kwinDecorationSettings.value("library", ""))
                        const theme = String(kwinDecorationSettings.value("theme", ""))
                        const themeName = RadialDecoration.parseAuroraeThemeName(library, theme)
                        if (themeName.length === 0) {
                            decorationClosePath = ""
                            decorationButtonSize = Qt.size(16, 16)
                            return
                        }
                        const closeUrl = StandardPaths.locate(
                            StandardPaths.GenericDataLocation,
                            "aurorae/themes/" + themeName + "/close.svg")
                        const closePath = RadialDecoration.urlToLocalPath(closeUrl)
                        if (closePath.length === 0) {
                            decorationClosePath = ""
                            decorationButtonSize = Qt.size(16, 16)
                            return
                        }
                        let btnW = 16
                        let btnH = 16
                        const rcUrl = StandardPaths.locate(
                            StandardPaths.GenericDataLocation,
                            "aurorae/themes/" + themeName + "/" + themeName + "rc")
                        if (String(rcUrl).length > 0) {
                            auroraeThemeLayoutSettings.location = rcUrl
                            auroraeThemeLayoutSettings.sync()
                            btnW = RadialDecoration.clampButtonDimension(
                                auroraeThemeLayoutSettings.value("ButtonWidth", 16), 16)
                            btnH = RadialDecoration.clampButtonDimension(
                                auroraeThemeLayoutSettings.value("ButtonHeight", 16), 16)
                        }
                        decorationButtonSize = Qt.size(btnW, btnH)
                        decorationClosePath = closePath
                    }

                    readonly property var validatedPreferences: RadialPreferences.normalizePreferences({
                        version: radialSettings.version,
                        size: radialSettings.size,
                        capacity: radialSettings.capacity,
                        hoverAnimation: radialSettings.hoverAnimation,
                        showApplicationName: radialSettings.showApplicationName,
                        showWindowTitle: radialSettings.showWindowTitle,
                        showPageDots: radialSettings.showPageDots,
                        animatePageTransitions: radialSettings.animatePageTransitions,
                        animateCenterTransitions: radialSettings.animateCenterTransitions,
                        ringMode: radialSettings.ringMode
                    })

                    Component.onCompleted: {
                        radialSettings.sync()
                        resolveDecorationClose()
                    }

                    readonly property Item activeSurface: surfaceLoader.status === Loader.Ready && surfaceLoader.item
                        ? surfaceLoader.item
                        : fallbackLoader.item

                    Loader {
                        id: surfaceLoader
                        objectName: "punchiRadialSurfaceLoader"
                        anchors.fill: parent
                        source: tabBox.surfaceSource
                        active: true
                        onLoaded: {
                            if (!item)
                                return
                            item.model = Qt.binding(() => tabBox.model)
                            item.currentIndex = Qt.binding(() => tabBox.currentIndex)
                            item.screenGeometry = Qt.binding(() => tabBox.screenGeometry)
                            item.canClose = Qt.binding(() => tabBox.canCloseWindows())
                            item.noModifierGrab = Qt.binding(() => Boolean(tabBox.noModifierGrab))
                            item.preferences = Qt.binding(() => dialogRoot.validatedPreferences)
                            if (item.decorationClosePath !== undefined)
                                item.decorationClosePath = Qt.binding(() => dialogRoot.decorationClosePath)
                            if (item.decorationButtonSize !== undefined)
                                item.decorationButtonSize = Qt.binding(() => dialogRoot.decorationButtonSize)
                            if (item.indexRequested)
                                item.indexRequested.connect(index => tabBox.currentIndex = index)
                            if (item.activationRequested)
                                item.activationRequested.connect(index => tabBox.activateWindow(index))
                            if (item.closeRequested)
                                item.closeRequested.connect(index => tabBox.closeWindow(index))
                        }
                    }

                    Loader {
                        id: fallbackLoader
                        objectName: "punchiRadialFallbackLoader"
                        anchors.fill: parent
                        active: surfaceLoader.status === Loader.Error || surfaceLoader.item === null
                        source: "RadialFallback.qml"
                        onLoaded: {
                            if (!item)
                                return
                            item.model = Qt.binding(() => tabBox.model)
                            item.currentIndex = Qt.binding(() => tabBox.currentIndex)
                            item.screenGeometry = Qt.binding(() => tabBox.screenGeometry)
                            item.canClose = Qt.binding(() => tabBox.canCloseWindows())
                            item.indexRequested.connect(index => tabBox.currentIndex = index)
                            item.activationRequested.connect(index => tabBox.activateWindow(index))
                            item.closeRequested.connect(index => tabBox.closeWindow(index))
                        }
                    }
                }

                onSceneGraphError: () => {}
            }
        }
    }
}
