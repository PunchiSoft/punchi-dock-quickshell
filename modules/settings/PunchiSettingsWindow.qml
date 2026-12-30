// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami
import "../../config"
import "../../services"

Window {
    id: root
    required property PunchiShellSettings settings
    property var applicationCatalog: null
    property var autostart: null
    property var license: null
    property var recentApplications: null
    property var updates: null
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null
    property var systemTray: null
    // Native KWin action owner injected by the shell; null keeps the Windows
    // editor button disabled in tests that do not provide one.
    property var tilingEditor: null
    property var minimizeEffectController: null
    property var radialSwitcher: null
    property var radialShortcutHints: null
    property var kdeTools: null
    property var memoryControl: null
    readonly property bool hasPendingChanges: editor.dirty
        || (autostart !== null && autostart.dirty)
        || (radialSwitcher !== null && radialSwitcher.dirty)
    // The settings view builds every page at once. Load it on the first open so
    // a shell that never opens settings does not keep that tree alive; after
    // closing, viewReleaseTimer unloads it following a short grace period.
    property bool viewRequested: false
    readonly property var view: settingsViewLoader.item
    title: qsTr("Punchi Dock Quickshell — Settings")
    visible: false
    readonly property real preferredWidth: Math.min(root.view
        ? root.view.implicitWidth : Kirigami.Units.gridUnit * 38,
        Screen.width - Kirigami.Units.gridUnit * 2)
    // Fixed height reference: pages scroll instead of resizing the window when
    // optional screen, desktop or activity rows appear.
    readonly property real preferredHeight: Math.min(Kirigami.Units.gridUnit * 38,
        Screen.height * 0.85)
    width: preferredWidth
    height: preferredHeight
    minimumWidth: Math.min(Kirigami.Units.gridUnit * 38, Screen.width - Kirigami.Units.gridUnit * 2)
    minimumHeight: Kirigami.Units.gridUnit * 14
    color: root.view ? root.view.palette.window : Kirigami.Theme.backgroundColor
    // A compositor resize replaces the width/height binding. Reinstall the
    // established Kirigami size when the window is opened again instead of
    // treating the last dragged geometry as the new default.
    function applyDefaultGeometry(): void {
        if (visibility === Window.Maximized || visibility === Window.FullScreen)
            showNormal()
        width = Qt.binding(function() { return root.preferredWidth })
        height = Qt.binding(function() { return root.preferredHeight })
    }
    property int pendingPanelTab: -1
    property string pendingPanelSection: ""
    property bool focusDefaultOnLoad: true
    function panelTargetForSection(section: string): var {
        if (section === "control-center") return {tab: 2, section: ""}
        if (section === "media") return {tab: 3, section: "media"}
        if (section === "dashboard") return {tab: 3, section: "dashboard"}
        return {tab: 3, section: "dashboard"}
    }
    function openPanelTab(index: int): void {
        root.pendingPanelTab = index
        root.pendingPanelSection = ""
        openPendingPanelTarget()
    }
    function openPanelSection(section: string): void {
        const target = panelTargetForSection(section)
        root.pendingPanelTab = target.tab
        root.pendingPanelSection = target.section
        openPendingPanelTarget()
    }
    function openPendingPanelTarget(): void {
        openWindow(false)
        if (root.view) {
            const tab = root.pendingPanelTab
            const section = root.pendingPanelSection
            root.pendingPanelTab = -1
            root.pendingPanelSection = ""
            Qt.callLater(function() { if (root.view) root.view.openPanelSection(tab, section) })
        }
    }
    function openWindow(focusDefault: bool): void {
        root.focusDefaultOnLoad = focusDefault
        if (!root.viewRequested)
            root.viewRequested = true
        const wasVisible = visible
        if (!wasVisible) {
            editor.begin()
            if (autostart !== null) autostart.begin()
            if (radialSwitcher !== null) radialSwitcher.begin()
            if (root.view) root.view.clearSelection()
            applyDefaultGeometry()
        }
        show(); raise(); requestActivate()
        if (!wasVisible) Qt.callLater(root.applyDefaultGeometry)
        if (focusDefault && root.view)
            Qt.callLater(function() { if (root.view) root.view.focusFirst() })
    }
    function open(): void {
        root.pendingPanelTab = -1
        root.pendingPanelSection = ""
        openWindow(true)
    }
    function keepFocusVisible(): void {
        if (root.view) Qt.callLater(function() {
            if (root.view) root.view.ensureFocusedVisible(root.activeFocusItem)
        })
    }
    onActiveFocusItemChanged: keepFocusVisible()
    onWidthChanged: {
        if (visible && width < minimumWidth) {
            width = minimumWidth
            return
        }
        keepFocusVisible()
    }
    onHeightChanged: {
        if (visible && height < minimumHeight) {
            height = minimumHeight
            return
        }
        keepFocusVisible()
    }
    onClosing: {
        if (root.view) root.view.cancelAddingItem(false)
        if (autostart !== null) autostart.cancel()
        if (radialSwitcher !== null) radialSwitcher.cancel()
        editor.cancel()
    }
    // Destroying the view while focus/layout callbacks are still queued logs
    // warnings and fails the settings tests. Release it only after a short
    // closed grace period; reopening cancels the timer.
    Timer {
        id: viewReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (!root.visible && root.viewRequested) {
                root.viewRequested = false
                if (root.memoryControl) root.memoryControl.scheduleTrim(1500)
            }
        }
    }
    onVisibleChanged: {
        // A compositor hide may not go through onClosing; never leave the dock
        // showing a preview that was not committed.
        if (!visible) {
            root.pendingPanelTab = -1
            root.pendingPanelSection = ""
            if (editor.active) editor.cancel()
            if (radialSwitcher !== null && radialSwitcher.editing) radialSwitcher.cancel()
        }
        if (visible) viewReleaseTimer.stop()
        else if (root.viewRequested) viewReleaseTimer.restart()
    }
    Component.onCompleted: applyDefaultGeometry()
    PunchiSettingsEditService { id: editor; settings: root.settings }
    Shortcut {
        sequence: "Escape"
        enabled: !(root.view && (root.view.addingItem || root.view.aboutDialogOpen))
        onActivated: root.close()
    }
    Loader {
        id: settingsViewLoader
        anchors.fill: parent
        active: root.viewRequested
        sourceComponent: Component {
            PunchiSettingsView {
                settings: editor.draft
                autostart: root.autostart
                license: root.license
                recentApplications: root.recentApplications
                updates: root.updates
                screens: root.screens
                primaryScreenName: root.primaryScreenName
                runningApplications: root.runningApplications
                systemTray: root.systemTray
                tilingEditor: root.tilingEditor
                minimizeEffectController: root.minimizeEffectController
                radialSwitcher: root.radialSwitcher
                radialShortcutHints: root.radialShortcutHints
                kdeTools: root.kdeTools
                hasPendingChanges: root.hasPendingChanges
                applicationCatalog: root.applicationCatalog
                onApplyRequested: {
                    editor.apply()
                    if (root.autostart !== null) root.autostart.apply()
                    if (root.radialSwitcher !== null) root.radialSwitcher.apply()
                }
                onAcceptRequested: {
                    editor.apply()
                    const autostartOk = root.autostart === null || root.autostart.apply()
                    const radialOk = root.radialSwitcher === null || root.radialSwitcher.apply()
                    if (autostartOk && radialOk) root.close()
                }
                onCloseRequested: root.close()
            }
        }
        onLoaded: {
            if (!root.visible) return
            root.applyDefaultGeometry()
            if (root.view) {
                if (root.pendingPanelTab >= 0) {
                    const tab = root.pendingPanelTab
                    const section = root.pendingPanelSection
                    root.pendingPanelTab = -1
                    root.pendingPanelSection = ""
                    root.view.openPanelSection(tab, section)
                } else if (root.focusDefaultOnLoad) {
                    root.view.focusFirst()
                }
            }
        }
    }
}
