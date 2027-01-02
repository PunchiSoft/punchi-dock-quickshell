// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQml
import org.kde.kirigami as Kirigami
import "../../config"
import "../../components"
import "../../services"
import "../../config/PunchiPanelItems.js" as PanelItems
import "../../config/PunchiTrayAutoHidePolicy.js" as AutoHidePolicy
import "../../config/PunchiControlCenterGeometry.js" as PunchiControlCenterGeometry
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiPowerProfileColors.js" as PowerProfileColors

// Qt Quick presentation of the top panel. The bar and its popups live here and
// know nothing about Quickshell windows, the menu controller or KDE adapters:
// the host injects the current time and the quick-controls facade, and this
// view only emits the intent the host forwards.
Item {
    id: root
    property date now: new Date()
    property var controls: null
    property var audioMixer: null
    readonly property bool audioDetailActive: entryPopup.visible && root.entryId === "volume"
    property var recentFiles: null
    property var sessionActions: null
    property var updateNotice: null
    property string userDisplayName: ""
    property var shortcutHints: null
    property string visibilityMode: "reserve"
    property string floatingMode: "panel"
    property string opacityMode: "opaque"
    property bool contact: false
    property bool floatingAttachOnContact: true
    property bool reducedMotion: false
    property int configuredBarHeight: 48
    property int configuredIconSize: 22
    property string menuButtonIcon: "start-here-kde"
    property bool menuButtonShowText: true
    property string menuButtonText: ""
    readonly property string effectiveMenuButtonIcon: root.menuButtonIcon.length > 0
        ? root.menuButtonIcon : "start-here-kde"
    // Empty or whitespace-only custom text falls back to Punchi. The raw text
    // is kept so clearing and re-enabling the field restores what was typed.
    readonly property string menuButtonLabel: root.menuButtonText.trim().length > 0
        ? root.menuButtonText : qsTr("Punchi")
    readonly property real menuButtonMaximumLabelWidth: Kirigami.Units.gridUnit * 12
    readonly property var menuButton: punchiButton
    property bool controlCenterKeepOpen: false
    property bool notificationFallbackEnabled: false
    property bool notificationFallbackHistoryEnabled: false
    signal controlCenterKeepOpenRequested(bool value)
    property string controlCenterLayout: "compact"
    property var panelItemModes: ({})
    property bool panelShowAll: false
    property string entryId: ""
    property bool entryFromCentre: false
    property Item entryFromCentreOrigin: null
    readonly property bool windowActive: root.Window.active
    property var controlCenterItemModes: ({})
    property bool controlCenterShowAll: false
    property string controlCenterMode: "auto"
    property bool controlCenterCustom: false
    property int controlCenterScale: 100
    // Clock presentation. Both default to the regional format the panel used
    // before the preference existed; the stored value is never shortened to fit.
    property string clockTimeFormat: "system"
    property string clockDateFormat: "system"
    property string clockAlignment: "center"
    property string clockPopupMode: "balloon"
    property var performanceAlerts: ({})
    property bool clockShowCpuPill: true
    property bool clockShowMediaPill: true
    property bool clockShowWeatherPill: false
    property bool clockMediaSpectrumMulticolor: true
    property string clockMediaArtworkStyle: "rounded"
    property string clockMediaLayout: "classic"
    property bool powerProfileColorEnabled: true
    property bool showBatteryPercentage: false
    signal showBatteryPercentageRequested(bool value)
    readonly property var powerControl: root.controls?.energy ?? null
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    readonly property string activePowerProfile: root.controls && root.controls.energy
        && root.controls.energy.powerProfilesAvailable
        ? String(root.controls.energy.activeProfile || "") : ""
    readonly property string activePowerProfileColorId: PowerProfileColors.colorIdForProfile(
        root.activePowerProfile, root.powerProfileColorEnabled,
        root.powerSaverColor, root.balancedColor, root.performanceColor)
    readonly property bool activePowerProfileTinted: PowerProfileColors.hasTint(root.activePowerProfileColorId)
    readonly property color activePowerProfileColor: PowerProfileColors.resolveThemeColor(
        root.activePowerProfileColorId, Kirigami.Theme)
    property bool trayEnabled: false
    property bool trayAutoHideEnabled: false
    property bool panelCanAutoHide: false
    property string trayRevealAnimation: "elastic"
    property var trayItemModes: ({})
    signal trayItemModeRequested(string appKey, string mode)
    property var hostInfo: null
    readonly property bool clockCentered: root.clockAlignment === "center"
    property rect workArea: Qt.rect(0, 0, root.width, root.height)
    property rect screenGeometry: Qt.rect(0, 0, 0, 0)
    property string screenName: ""
    property int screenIndex: 0
    property bool primaryBar: true
    property string pendingTrayKey: ""
    property int pendingTrayRequestId: 0
    property int openTrayRequestId: 0
    readonly property int edgeMargin: Math.round(Kirigami.Units.smallSpacing * 1.5)
    readonly property int barHeight: Math.max(root.edgeMargin * 2 + 12,
        root.configuredBarHeight > 0 ? root.configuredBarHeight : 48)
    readonly property int interactiveInterior: root.floatingMode === "panel"
        && !(root.visibilityMode === "reserve" && root.floatingAttachOnContact && root.contact)
        ? Math.max(0, root.barHeight - root.edgeMargin * 2) : root.barHeight
    readonly property real popupAnchorFloorY: barSurface.y + barSurface.height
    readonly property int effectiveIconSize: Math.max(12,
        Math.min(root.configuredIconSize, root.interactiveInterior - 8))
    // The quick-controls card opts into the usable bounds; the shared menu and
    // calendar keep their previous popup defaults.
    readonly property bool controlCenterNotificationsMode: root.controlCenterLayout === "split"
    readonly property var controlCenterSize: PunchiControlCenterGeometry.resolve(
        root.controlCenterMode, root.controlCenterCustom, root.controlCenterScale,
        Math.max(0, quickControlsPopup.availableRight - quickControlsPopup.availableLeft),
        Math.max(0, quickControlsPopup.availableBottom - quickControlsPopup.anchorBottomY),
        Kirigami.Units.gridUnit,
        quickControlsPopup.tailHeight + quickControlsPopup.inset * 2,
        quickControlsPopup.anchorGap,
        root.controlCenterLayout,
        quickControlsPopup.inset * 2 + Kirigami.Units.largeSpacing,
        controlCenterHeader.implicitHeight + Kirigami.Units.smallSpacing)
    readonly property real controlCenterWidth: root.controlCenterSize.popupWidth
    readonly property bool showLabels: root.width >= Kirigami.Units.gridUnit * 32
    readonly property PunchiClockFormat clockFormat: PunchiClockFormat {}
    readonly property var clockVariants: root.clockFormat.clockVariants(root.now, Qt.locale(),
        root.clockTimeFormat, root.clockDateFormat)
    readonly property string timeText: root.clockVariants.timeOnly
    readonly property string dateText: root.clockFormat.dateText(root.now, Qt.locale(),
        root.clockDateFormat)
    readonly property string clockFullText: root.clockVariants.full
    readonly property string clockBriefText: root.clockVariants.brief
    readonly property string clockTimeOnlyText: root.clockVariants.timeOnly
    // Reserve the fixed buttons and the clock's own padding before deciding
    // whether the full date, its brief form or only the time fits.
    readonly property var desktopPeek: root.controls && root.controls.desktopPeek ? root.controls.desktopPeek : null
    readonly property var notificationHistory: root.controls?.notificationHistory ?? null
    readonly property var notificationFallback: root.controls?.notificationFallback ?? null
    readonly property bool fallbackHistoryActive: !!(root.notificationFallback
        && root.notificationFallback.owning
        && root.notificationFallbackHistoryEnabled
        && !root.notificationFallback.screenLocked)
    readonly property int fallbackUnreadCount: root.fallbackHistoryActive
        ? Math.max(0, Number(root.notificationFallback.unreadCount || 0)) : 0
    onFallbackHistoryActiveChanged: {
        if (!root.fallbackHistoryActive && notificationHistoryPopup.openRequested) {
            notificationHistoryPopup.suppressFocusRestore = true
            notificationHistoryPopup.close()
        }
    }
    readonly property real notificationBellReservation: notificationBell.visible
        ? notificationBell.implicitWidth + barRow.spacing : 0
    readonly property real desktopPeekReservation: desktopPeekButton.visible
        ? desktopPeekButton.implicitWidth + barRow.spacing : 0
    readonly property real clockAvailableTextWidth: Math.max(0,
        barRow.width
        - punchiButton.implicitWidth - searchButton.implicitWidth
        - quickControlsButton.implicitWidth - root.notificationBellReservation
        - indicatorStrip.implicitWidth - (indicatorStrip.visible ? barRow.spacing : 0)
        - (trayStrip.visible ? trayStrip.implicitWidth + barRow.spacing : 0)
        - (trayRevealGroup.visible ? trayRevealGroup.implicitWidth + barRow.spacing : 0)
        - barRow.spacing * (root.clockCentered ? 5 : 4)
        - clockButton.leftPadding - clockButton.rightPadding
        - clockButton.standbyChromeWidth)
    readonly property real clockFullTextWidth: fullClockMetrics.advanceWidth
    readonly property real clockBriefTextWidth: briefClockMetrics.advanceWidth
    readonly property bool regionalClockOnNarrowBar: root.clockTimeFormat === "system"
        && root.clockDateFormat === "system" && root.width < Kirigami.Units.gridUnit * 40
    readonly property string clockText: root.regionalClockOnNarrowBar ? root.clockTimeOnlyText
        : fullClockMetrics.advanceWidth <= root.clockAvailableTextWidth
        ? root.clockFullText
        : (root.clockBriefText.length > 0
            && briefClockMetrics.advanceWidth <= root.clockAvailableTextWidth
            ? root.clockBriefText : root.clockTimeOnlyText)
    readonly property bool showDate: root.clockText !== root.clockTimeOnlyText
    // Digits are tabular in the KDE UI font, but the reserved width keeps the
    // clock button from moving the actions before it when a second ticks.
    readonly property string canonicalClockText: root.clockText.replace(/[0-9]/g, "0")
    readonly property string clockAccessibleName: root.now.toLocaleString(Qt.locale(),
        Locale.LongFormat)
    readonly property var visiblePopup: notificationHistoryPopup.visible ? notificationHistoryPopup
        : trayMenuPopup.visible ? trayMenuPopup
        : trayOverflowPopup.visible ? trayOverflowPopup
        : entryPopup.visible ? entryPopup : quickControlsPopup.visible ? quickControlsPopup
        : calendarPopup.visible ? calendarPopup
        : menuPopup.visible ? menuPopup : null
    readonly property var activePopup: notificationHistoryPopup.openRequested ? notificationHistoryPopup
        : trayMenuPopup.openRequested ? trayMenuPopup
        : trayOverflowPopup.openRequested ? trayOverflowPopup
        : entryPopup.openRequested ? entryPopup : quickControlsPopup.openRequested ? quickControlsPopup
        : calendarPopup.openRequested ? calendarPopup
        : menuPopup.openRequested ? menuPopup : null
    readonly property bool popupOpen: root.visiblePopup !== null
    readonly property bool barHovered: barPointer.hovered
    readonly property bool clockBalloonOpen: calendarPopup.visible && root.clockPopupMode === "balloon"
    readonly property int clockBalloonTab: root.loadedClockPopup && root.loadedClockPopup.currentTab !== undefined
        ? Number(root.loadedClockPopup.currentTab) : 0
    // Separate hit regions keep the transparent space around the submenu
    // available to the desktop.
    property bool clockPopupRequested: false
    property bool menuContentRequested: false
    property bool controlsCardRequested: false
    property bool trayMenuRequested: false
    property bool trayOverflowRequested: false
    readonly property var menuContent: menuContentLoader.item
    readonly property var controlsCard: controlsCardLoader.item
    readonly property var trayMenuContent: trayMenuContentLoader.item
    readonly property var trayOverflowContent: trayOverflowContentLoader.item
    readonly property rect popupRegion: {
        const popup = root.activePopup
        if (!popup) return Qt.rect(0, 0, 0, 0)
        const hasLateral = (popup === menuPopup && !!(root.menuContent && root.menuContent.lateralRecent))
            || (popup === trayMenuPopup && !!(root.trayMenuContent && root.trayMenuContent.lateralSubmenu))
        const margin = hasLateral ? 0 : root.edgeMargin
        return root.popupRect(popup.x + popup.primaryOffset - margin, popup.y - margin,
            popup.primaryWidth + margin * 2, popup.primaryHeight + margin * 2)
    }
    readonly property rect submenuRegion: {
        if (quickAppContextPopup.visible)
            return Qt.rect(0, 0, root.width, root.height)
        if (menuPopup.openRequested && root.menuContent && root.menuContent.lateralRecent) {
            const rect = root.menuContent.recentPanelRect
            return root.popupRect(menuPopup.x + menuPopup.inset + rect.x,
                menuPopup.y + menuPopup.tailHeight + menuPopup.inset + rect.y, rect.width, rect.height)
        }
        if (trayMenuPopup.openRequested && root.trayMenuContent && root.trayMenuContent.lateralSubmenu) {
            const rect = root.trayMenuContent.submenuPanelRect
            return root.popupRect(trayMenuPopup.x + trayMenuPopup.inset + rect.x,
                trayMenuPopup.y + trayMenuPopup.tailHeight + trayMenuPopup.inset + rect.y,
                rect.width, rect.height)
        }
        return Qt.rect(0, 0, 0, 0)
    }
    function popupRect(x: real, y: real, width: real, height: real): rect {
        const left = Math.max(0, Math.floor(x))
        const top = Math.max(0, Math.floor(y))
        const right = Math.min(root.width, Math.ceil(x + width))
        const bottom = Math.min(root.height, Math.ceil(y + height))
        return Qt.rect(left, top, Math.max(0, right - left), Math.max(0, bottom - top))
    }
    implicitWidth: root.width
    implicitHeight: root.barHeight
    signal dockSettingsRequested()
    signal panelSettingsRequested(string section)
    signal enableNotificationFallbackRequested()
    signal krunnerRequested()
    signal settingsModuleRequested(string module)
    signal clipboardRequested()
    signal bluetoothPairingRequested()
    signal kdeConnectRequested()
    signal screenCaptureRequested(bool recording)
    property bool screenCaptureAvailable: false
    signal displayOsdRequested()
    property bool displayOsdAvailable: false
    property bool desktopCubeAvailable: false
    signal desktopOverviewRequested()
    signal desktopCubeRequested()
    signal desktopWindowActivateRequested(string winId, string desktopId)
    property bool multipleScreens: false
    property var controlCenterPinnedApps: []
    property var quickAppContextService: null
    property string quickAppContextDesktopId: ""
    property Item quickAppContextAnchor: null
    signal controlCenterQuickAppLaunchRequested(string desktopId)
    signal controlCenterQuickAppActionRequested(string desktopId, string actionId)
    signal controlCenterQuickAppPinRequested(string desktopId)
    signal controlCenterQuickAppRemoveRequested(string desktopId)
    signal aboutRequested()
    signal systemSettingsRequested()
    signal discoverRequested()
    signal systemMonitorRequested()
    signal plasmaWeatherRequested()
    signal kweatherRequested()
    signal weatherUnitRequested(string unit)
    signal recentFileRequested(string resource)
    signal sessionActionRequested(string action)
    signal memoryReleaseRequested()
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    function cancelPendingTrayMenu(): void {
        const requestId = root.pendingTrayRequestId
        root.pendingTrayKey = ""
        root.pendingTrayRequestId = 0
        const tray = root.controls && root.controls.tray ? root.controls.tray : null
        if (requestId !== 0 && tray)
            tray.cancelPendingMenu(requestId)
    }
    function requestTrayMenu(key: string): void {
        const tray = trayStrip.tray
        if (!tray || key.length === 0) return
        root.pendingTrayKey = key
        root.pendingTrayRequestId = tray.nextMenuRequestId()
        if (!tray.requestMenu(key, root.pendingTrayRequestId))
            root.cancelPendingTrayMenu()
    }
    function trayAnchorRemoved(key: string): void {
        if (root.pendingTrayKey === key)
            root.cancelPendingTrayMenu()
        if (trayMenuPopup.openRequested && root.trayMenuContent
                && root.trayMenuContent.targetItemId === key) {
            trayMenuPopup.suppressFocusRestore = true
            trayMenuPopup.close()
        }
    }
    function openQuickAppContext(desktopId: string, title: string, anchor: Item, position: point, focusReason: int): void {
        if (!anchor || desktopId.length === 0) return
        root.quickAppContextDesktopId = desktopId
        root.quickAppContextAnchor = anchor
        if (root.quickAppContextService && typeof root.quickAppContextService.selectByDesktopId === "function")
            root.quickAppContextService.selectByDesktopId(desktopId)
        quickAppContext.initialFocusReason = focusReason
        quickAppContextPopup.open()
        quickAppContext.openFor(anchor, title, position)
    }
    function closeQuickAppContext(restoreFocus): void {
        if (!quickAppContextPopup.visible && !quickAppContext.visible) return
        const anchor = root.quickAppContextAnchor
        const reason = quickAppContext.initialFocusReason
        root.quickAppContextDesktopId = ""
        root.quickAppContextAnchor = null
        quickAppContext.close(false)
        quickAppContextPopup.close()
        if (restoreFocus !== false) {
            if (anchor && anchor.visible && anchor.enabled)
                anchor.forceActiveFocus(reason)
            else if (root.controlsCard && typeof root.controlsCard.focusFirst === "function")
                root.controlsCard.focusFirst()
        }
    }
    function closePopups(): void {
        root.cancelPendingTrayMenu()
        root.closeQuickAppContext(false)
        notificationHistoryPopup.suppressFocusRestore = true
        notificationHistoryPopup.close()
        trayMenuPopup.suppressFocusRestore = true
        trayMenuPopup.close()
        trayOverflowPopup.suppressFocusRestore = true
        trayOverflowPopup.close()
        entryPopup.suppressFocusRestore = true
        entryPopup.close()
        menuPopup.close()
        quickControlsPopup.close()
        calendarPopup.close()
    }
    function preparePopupSwitch(next: var): void {
        if (next !== trayMenuPopup) root.cancelPendingTrayMenu()
        root.closeQuickAppContext(false)
        // A fading card stays mapped but must not take back the new card's focus.
        for (const popup of [menuPopup, quickControlsPopup, calendarPopup, entryPopup, trayMenuPopup, trayOverflowPopup, notificationHistoryPopup]) {
            if (popup === next || !popup.visible) continue
            popup.suppressFocusRestore = true
            popup.close()
        }
    }
    function toggleTrayOverflow(): void {
        if (trayOverflowPopup.openRequested) {
            trayOverflowPopup.close()
            return
        }
        if (trayStrip.hiddenCount <= 0 || !trayStrip.overflowButton.visible)
            return
        trayOverflowReleaseTimer.stop()
        root.trayOverflowRequested = true
        root.preparePopupSwitch(trayOverflowPopup)
        trayOverflowPopup.anchorItem = trayStrip.overflowButton
        trayOverflowPopup.open()
    }
    readonly property PunchiPanelEntries panelEntries: PunchiPanelEntries {
        controls: root.controls
        modes: root.panelItemModes
        showAll: root.panelShowAll
        mediaInControlCenter: !root.controlCenterNotificationsMode
    }
    readonly property var indicatorPartition: AutoHidePolicy.partitionPanelEntries(
        root.panelEntries.entries,
        root.panelItemModes,
        root.panelShowAll,
        root.controls,
        root.trayAutoHideEnabled)
    readonly property var expandableIndicatorIds: root.indicatorPartition.expandable.map(entry => entry.id)
    readonly property var fixedIndicatorIds: root.indicatorPartition.fixed.map(entry => entry.id)
    readonly property var criticalIndicatorIds: root.indicatorPartition.criticalIds
    // Verified critical desktop activity holds an auto-hidden or dodge-windows
    // panel visible on every enabled screen until the last reason clears.
    readonly property bool criticalHold: trayStrip.criticalCount > 0
        || root.criticalIndicatorIds.length > 0
    readonly property var reachableIndicatorIds: {
        const result = []
        for (let i = 0; i < root.fixedIndicatorIds.length; ++i)
            result.push(root.fixedIndicatorIds[i])
        for (let i = 0; i < root.expandableIndicatorIds.length; ++i)
            if (result.indexOf(root.expandableIndicatorIds[i]) < 0)
                result.push(root.expandableIndicatorIds[i])
        return result
    }
    readonly property var centreOmissions: PanelItems.centreOmissions(root.panelItemModes,
        root.trayRevealActive
            ? root.reachableIndicatorIds
            : root.panelEntries.panelEntries.slice(0, root.indicatorCapacity).map(entry => entry.id))
    // Measure destinations before applying visibility. Using the rendered row
    // here would make a collapsed group depend on its own visible children.
    function indicatorReservation(ids: var): real {
        let total = 0
        for (let i = 0; i < indicatorRepeater.count; ++i) {
            if (!ids.includes(PanelItems.ids[i])) continue
            const button = indicatorRepeater.itemAt(i) as PunchiTopBarButton
            if (button) total += button.implicitWidth + barRow.spacing
        }
        return total
    }
    readonly property var trayBarCapacity: AutoHidePolicy.resolveBarCapacity(
        root.indicatorSpace,
        trayStrip.fixedCount * trayStrip.slotWidth
            + (trayStrip.hiddenCount > 0 ? trayStrip.overflowButton.implicitWidth + barRow.spacing : 0)
            + root.indicatorReservation(root.fixedIndicatorIds),
        trayRevealGroup.chevronWidth + barRow.spacing + trayRevealGroup.gapWidth,
        trayStrip.expandableCount * trayStrip.slotWidth
            + root.indicatorReservation(root.expandableIndicatorIds),
        root.trayRevealAnimation,
        root.reducedMotion,
        root.effectiveIconSize + Kirigami.Units.mediumSpacing * 2)
    readonly property bool trayRevealActive: root.trayAutoHideEnabled
        && root.trayBarCapacity.canReveal && root.trayBarCapacity.fitsAll
    function trayAnchorButton(key: string): Item {
        const fixed = trayStrip.buttonForKey(key)
        if (fixed)
            return fixed
        const expandable = expandableTrayStrip.buttonForKey(key)
        if (expandable)
            return expandable
        return null
    }
    readonly property var energyEntry: root.panelEntries.entries.find(entry => entry.id === "energy")
    readonly property real energyIndicatorReservation: {
        if (!root.energyEntry.available || indicatorStrip.children.length === 0) return 0
        const button = indicatorRepeater.itemAt(PanelItems.ids.indexOf("energy")) as PunchiTopBarButton
        return button ? button.implicitWidth + indicatorStrip.spacing : 0
    }
    readonly property PunchiConnectivityPopupSession scanning: PunchiConnectivityPopupSession {
        network: root.controls ? root.controls.network : null
        requested: (quickControlsPopup.openRequested && !!(root.controlsCard
                && root.controlsCard.detailOpen && root.controlsCard.detailSection === "network"))
            || (entryPopup.openRequested && root.entryId === "wifi")
    }
    readonly property Connections storageHotplugConnections: Connections {
        target: root.controls && root.controls.storage ? root.controls.storage : null
        ignoreUnknownSignals: true
        function onDriveConnected(driveId, name) {
            if (!root.primaryBar || !root.visible || root.activePopup) return
            if (!PanelItems.inPanel(root.panelItemModes, root.panelShowAll, "storage", true)) return
            Qt.callLater(function() {
                if (!root.primaryBar || !root.visible || root.activePopup) return
                const anchor = root.entryPanelAnchor("storage")
                if (!anchor || !anchor.visible || anchor === quickControlsButton) return
                if (root.controls && root.controls.storage
                        && typeof root.controls.storage.clearResult === "function")
                    root.controls.storage.clearResult()
                root.openEntry("storage", anchor)
            })
        }
    }
    readonly property real indicatorSpace: barRow.width - punchiButton.implicitWidth - searchButton.implicitWidth
        - quickControlsButton.implicitWidth - root.notificationBellReservation - minimumClockMetrics.advanceWidth
        - clockButton.leftPadding - clockButton.rightPadding - clockButton.standbyChromeWidth
        - barRow.spacing * (root.clockCentered ? 6 : 5)
    readonly property int indicatorCapacity: PanelItems.capacity(root.indicatorSpace - root.energyIndicatorReservation
        - (root.trayAutoHideEnabled && !root.trayRevealActive && trayStrip.visible
            ? trayStrip.implicitWidth + barRow.spacing : 0),
        root.effectiveIconSize + Kirigami.Units.mediumSpacing * 2, barRow.spacing)
    TextMetrics { id: minimumClockMetrics; text: root.clockTimeOnlyText; font: Kirigami.Theme.defaultFont }
    function pointerOver(button: Item): bool {
        if (!barPointer.hovered || !button.visible || !button.enabled) return false
        // Keep this binding reactive when layout moves beneath a stationary pointer.
        const position = barPointer.point.position
        const tracked = button.x + button.y + button.width + button.height
            + clockCenterSlot.x + clockRightSlot.x
            + indicatorStrip.x + indicatorStrip.y + trayStrip.x + trayStrip.y
            + trayRevealGroup.x + trayRevealGroup.y + trayRevealGroup.width
            + barRow.x + barRow.y + barRow.width + barRow.height
        return button.contains(button.mapFromItem(barSurface,
            position.x + tracked * 0, position.y))
    }
    function entryPanelAnchor(id: string): Item {
        const targetName = "panelIndicator-" + id
        const children = indicatorStrip.children || []
        for (let index = 0; index < children.length; ++index) {
            const child = children[index]
            if (child && child.objectName === targetName && child.visible)
                return child
        }
        const expChildren = expandableIndicatorStrip.children || []
        const expTargetName = "panelExpandableIndicator-" + id
        for (let index = 0; index < expChildren.length; ++index) {
            const child = expChildren[index]
            if (child && child.objectName === expTargetName && child.visible)
                return trayRevealGroup.expanded ? child : trayRevealGroup.chevronButton
        }
        return quickControlsButton
    }
    function toggleDesktopPeek(): void {
        if (!root.desktopPeek || !root.desktopPeek.available || root.desktopPeek.pending) return
        root.closePopups()
        root.desktopPeek.toggle()
    }
    function openEntry(id: string, anchor: Item): void {
        if (id === "desktopPeek") {
            root.toggleDesktopPeek()
            return
        }
        const fromTile = quickControlsPopup.openRequested
            && anchor !== null && anchor.objectName.indexOf("controlCenterTile-") === 0
        if (id === "dnd") {
            if (!fromTile || anchor.objectName !== "controlCenterTile-dnd") return
        } else if (id !== "energyMenu" && PanelItems.ids.indexOf(id) < 0) {
            return
        }
        if (id === "clipboard") {
            if (root.controls && root.controls.clipboard && root.controls.clipboard.available) {
                root.closePopups()
                root.clipboardRequested()
            }
            return
        }
        if (entryPopup.openRequested && root.entryId === id
                && (entryPopup.anchorItem === anchor || root.entryFromCentreOrigin === anchor)) {
            entryPopup.close()
            return
        }
        root.entryFromCentre = fromTile
        root.entryFromCentreOrigin = fromTile ? anchor : null
        root.preparePopupSwitch(entryPopup)
        if (id === "storage" && root.controls && root.controls.storage && !root.controls.storage.pending)
            root.controls.storage.clearResult()
        root.entryId = id
        // Keep the balloon anchored to a visible trigger on the panel bar rather
        // than a tile inside the closing quick-controls popup.
        entryPopup.anchorItem = fromTile ? root.entryPanelAnchor(id) : anchor
        entryPopup.open()
    }
    function openMenu(): void {
        menuReleaseTimer.stop()
        root.menuContentRequested = true
        root.preparePopupSwitch(menuPopup)
        if (root.shortcutHints && typeof root.shortcutHints.refresh === "function")
            root.shortcutHints.refresh()
        if (root.menuContent) root.menuContent.resetRecent()
        menuPopup.open()
    }
    function openQuickControls(): void {
        controlsReleaseTimer.stop()
        root.controlsCardRequested = true
        root.preparePopupSwitch(quickControlsPopup)
        // A result from an earlier popup session must not reappear here.
        if (root.controlsCard) root.controlsCard.resetTransientResults()
        if (root.controlCenterNotificationsMode && root.fallbackHistoryActive && root.notificationFallback)
            root.notificationFallback.markHistoryRead()
        quickControlsPopup.open()
    }
    readonly property var loadedClockPopup: clockPopupLoader.item
    function openCalendar(): void {
        clockReleaseTimer.stop()
        root.clockPopupRequested = true
        root.preparePopupSwitch(calendarPopup)
        if (root.hostInfo && typeof root.hostInfo.refreshUptime === "function")
            root.hostInfo.refreshUptime()
        if (root.shortcutHints && typeof root.shortcutHints.refresh === "function")
            root.shortcutHints.refresh()
        if (root.controls && root.controls.energy && typeof root.controls.energy.refresh === "function")
            root.controls.energy.refresh()
        if (root.controls && root.controls.weather && typeof root.controls.weather.refresh === "function")
            root.controls.weather.refresh(false)
        if (root.loadedClockPopup && typeof root.loadedClockPopup.openCurrentMonth === "function")
            root.loadedClockPopup.openCurrentMonth()
        calendarPopup.open()
    }
    Timer {
        id: menuReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: if (!menuPopup.visible && !menuPopup.openRequested) {
            root.menuContentRequested = false
            root.memoryReleaseRequested()
        }
    }
    Timer {
        id: controlsReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: if (!quickControlsPopup.visible && !quickControlsPopup.openRequested) {
            root.controlsCardRequested = false
            root.memoryReleaseRequested()
        }
    }
    Timer {
        id: clockReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: if (!calendarPopup.visible && !calendarPopup.openRequested) {
            root.clockPopupRequested = false
            root.memoryReleaseRequested()
        }
    }
    Timer {
        id: trayReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: if (!trayMenuPopup.visible && !trayMenuPopup.openRequested) {
            root.trayMenuRequested = false
            root.memoryReleaseRequested()
        }
    }
    Timer {
        id: trayOverflowReleaseTimer
        interval: 1000
        repeat: false
        onTriggered: if (!trayOverflowPopup.visible && !trayOverflowPopup.openRequested) {
            root.trayOverflowRequested = false
            root.memoryReleaseRequested()
        }
    }
    function toggleMenu(): void {
        if (menuPopup.visible) menuPopup.close()
        else root.openMenu()
    }
    function toggleQuickControls(): void {
        if (quickControlsPopup.openRequested) quickControlsPopup.close()
        else root.openQuickControls()
    }
    function toggleCalendar(): void {
        if (calendarPopup.visible) calendarPopup.close()
        else root.openCalendar()
    }
    function focusFirst(): void { punchiButton.forceActiveFocus(Qt.TabFocusReason) }
    TextMetrics {
        id: fullClockMetrics
        font: Kirigami.Theme.defaultFont
        text: root.clockFullText
    }
    TextMetrics {
        id: briefClockMetrics
        font: Kirigami.Theme.defaultFont
        text: root.clockBriefText
    }
    TextMetrics {
        id: stableClockMetrics
        font: Kirigami.Theme.defaultFont
        text: root.canonicalClockText
    }
    // The panel surface is a rounded bar inset from the screen edges; the
    // reserved height belongs to the host.
    Rectangle {
        id: barSurface
        objectName: "topBarSurface"
        readonly property bool attached: root.floatingMode === "none"
            || root.floatingMode === "applets"
            || (root.floatingMode === "panel" && root.visibilityMode === "reserve"
                && root.floatingAttachOnContact && root.contact)
        property real attachProgress: attached ? 1 : 0
        Behavior on attachProgress {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.longDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.drawer
            }
        }
        property real materialOpacity: root.opacityMode === "adaptive"
            ? (root.contact ? 1.0 : 0.78)
            : root.opacityMode === "translucent" ? 0.78 : 1.0
        Behavior on materialOpacity {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.longDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.drawer
            }
        }
        x: root.edgeMargin * (1 - attachProgress)
        y: root.edgeMargin * (1 - attachProgress)
        width: Math.max(0, root.width - root.edgeMargin * 2 * (1 - attachProgress))
        height: Math.max(0, root.barHeight - root.edgeMargin * 2 * (1 - attachProgress))
        radius: Math.min(height / 2, Kirigami.Units.cornerRadius * 2) * (1 - attachProgress)
        SystemPalette {
            id: systemPalette
            colorGroup: SystemPalette.Active
        }
        color: Qt.alpha(systemPalette.window, materialOpacity)
        border.width: attached ? 0 : 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
            Kirigami.Theme.textColor.b, 0.12)
        HoverHandler { id: barPointer }
        TapHandler {
            enabled: trayRevealGroup.active && trayRevealGroup.controller.touchLatched
            acceptedDevices: PointerDevice.TouchScreen
            acceptedButtons: Qt.LeftButton
            onTapped: function(eventPoint) {
                const pos = trayRevealGroup.mapFromItem(barSurface,
                    eventPoint.position.x, eventPoint.position.y)
                if (!trayRevealGroup.contains(pos))
                    trayRevealGroup.controller.dismissFromOutsideTouch()
            }
        }
        RowLayout {
            id: barRow
            anchors.fill: parent
            anchors.leftMargin: Kirigami.Units.mediumSpacing
            anchors.rightMargin: Kirigami.Units.mediumSpacing + root.desktopPeekReservation
            spacing: Kirigami.Units.smallSpacing
            PunchiTopBarButton {
                id: punchiButton
                pointerHovered: root.pointerOver(punchiButton)
                selectionActive: root.popupOpen
                tooltipAnchorFloorY: root.popupAnchorFloorY
                objectName: "punchiMenuButton"
                iconName: root.effectiveMenuButtonIcon
                fallbackIconName: "start-here-kde"
                text: root.menuButtonLabel
                showLabel: root.showLabels && root.menuButtonShowText
                maximumLabelWidth: root.menuButtonMaximumLabelWidth
                iconSize: root.effectiveIconSize
                selected: menuPopup.openRequested
                accessibleName: qsTr("Punchi menu")
                motionEnabled: !root.reducedMotion
                onClicked: root.toggleMenu()
            }
            Item {
                id: leftClockSpacer
                visible: root.clockCentered
                readonly property real leftUsed: punchiButton.implicitWidth + barRow.spacing * 2
                readonly property real rightUsed:
                    (trayRevealGroup.visible ? trayRevealGroup.implicitWidth + barRow.spacing : 0)
                    + (trayStrip.visible ? trayStrip.implicitWidth + barRow.spacing : 0)
                    + (indicatorStrip.visible ? indicatorStrip.implicitWidth + barRow.spacing : 0)
                    + searchButton.implicitWidth + quickControlsButton.implicitWidth + root.notificationBellReservation
                    + barRow.spacing * 3
                readonly property real slack: Math.max(0,
                    barRow.width - leftUsed - rightUsed - clockCenterSlot.implicitWidth)
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: Math.min(slack,
                    Math.max(0, (barRow.width + root.desktopPeekReservation - clockCenterSlot.implicitWidth) / 2 - leftUsed))
            }
            Item {
                id: clockCenterSlot
                visible: root.clockCentered
                implicitWidth: clockButton.implicitWidth
                implicitHeight: clockButton.implicitHeight
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: implicitHeight
                Layout.alignment: Qt.AlignVCenter
            }
            Item {
                id: rightClockSpacer
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: root.clockCentered
                    ? Math.max(0, leftClockSpacer.slack - leftClockSpacer.Layout.preferredWidth)
                    : 0
            }
            PunchiTopBarTrayRevealGroup {
                id: trayRevealGroup
                itemCount: trayStrip.expandableCount + root.expandableIndicatorIds.length
                visible: active
                autoHideEnabled: root.trayAutoHideEnabled && root.visible
                hasExpandableItems: root.trayAutoHideEnabled
                    && (trayStrip.expandableCount > 0 || root.expandableIndicatorIds.length > 0)
                canReveal: root.trayRevealActive
                animationMode: root.trayRevealAnimation
                reducedMotion: root.reducedMotion
                iconSize: root.effectiveIconSize
                maxClipWidth: root.trayBarCapacity.maxClipWidth
                selectionActive: root.popupOpen
                pointerOverFn: function(button) { return root.pointerOver(button) }
                tooltipAnchorFloorY: root.popupAnchorFloorY
                popupOpen: (trayMenuPopup.openRequested && root.trayMenuContent
                        && expandableTrayStrip.buttonForKey(root.trayMenuContent.targetItemId) !== null)
                    || (entryPopup.openRequested
                        && root.expandableIndicatorIds.indexOf(root.entryId) >= 0)
                onClosePopupRequested: {
                    if (trayMenuPopup.openRequested)
                        trayMenuPopup.close()
                    else if (entryPopup.openRequested)
                        entryPopup.close()
                }

                RowLayout {
                    id: expandableContentRow
                    spacing: barRow.spacing

                    PunchiTopBarTrayStrip {
                        id: expandableTrayStrip
                        revealGroup: trayRevealGroup
                        tray: root.trayAutoHideEnabled && root.trayEnabled
                            && root.controls && root.controls.tray ? root.controls.tray : null
                        trayItemModes: root.trayItemModes
                        autoHideEnabled: root.trayAutoHideEnabled
                        filterMode: "expandable"
                        showOverflowButton: false
                        iconSize: root.effectiveIconSize
                        motionEnabled: !root.reducedMotion
                        selectionActive: root.popupOpen
                        activeTrayKey: trayMenuPopup.openRequested && root.trayMenuContent ? root.trayMenuContent.targetItemId : ""
                        screenGeometry: root.screenGeometry
                        barCoordinateItem: root
                        pointerOverFn: function(button) { return root.pointerOver(button) }
                        tooltipAnchorFloorY: root.popupAnchorFloorY
                        onMenuRequested: key => root.requestTrayMenu(key)
                        onTrayItemRemoved: key => root.trayAnchorRemoved(key)
                        onCloseMenuRequested: trayMenuPopup.close()
                        onCloseOtherPopupsRequested: root.closePopups()
                    }

                    RowLayout {
                        id: expandableIndicatorStrip
                        objectName: "panelExpandableIndicatorStrip"
                        spacing: barRow.spacing
                        visible: root.trayRevealActive && root.expandableIndicatorIds.length > 0
                        Repeater {
                            id: expandableIndicatorRepeater
                            model: PanelItems.ids
                            delegate: PunchiPanelIndicatorButton {
                                isExpandableSlot: true
                            }
                        }
                    }
                }
            }
            PunchiTopBarTrayStrip {
                id: trayStrip
                tray: root.trayEnabled && root.controls && root.controls.tray ? root.controls.tray : null
                trayItemModes: root.trayItemModes
                autoHideEnabled: root.trayAutoHideEnabled
                filterMode: root.trayRevealActive ? "fixed" : "all"
                showOverflowButton: true
                iconSize: root.effectiveIconSize
                motionEnabled: !root.reducedMotion
                selectionActive: root.popupOpen
                activeTrayKey: trayMenuPopup.openRequested && root.trayMenuContent ? root.trayMenuContent.targetItemId : ""
                overflowOpen: trayOverflowPopup.openRequested
                screenGeometry: root.screenGeometry
                barCoordinateItem: root
                pointerOverFn: function(button) { return root.pointerOver(button) }
                tooltipAnchorFloorY: root.popupAnchorFloorY
                onMenuRequested: key => root.requestTrayMenu(key)
                onTrayItemRemoved: key => root.trayAnchorRemoved(key)
                onCloseMenuRequested: trayMenuPopup.close()
                onCloseOtherPopupsRequested: root.closePopups()
                onOverflowToggled: root.toggleTrayOverflow()
                onHiddenCountChanged: {
                    if (hiddenCount === 0 && trayOverflowPopup.openRequested)
                        trayOverflowPopup.close()
                }
            }
            RowLayout {
                id: indicatorStrip
                objectName: "panelIndicatorStrip"
                spacing: barRow.spacing
                visible: root.energyEntry.available
                    || root.criticalIndicatorIds.length > 0
                    || (root.panelEntries.panelEntries.length > 0 && root.indicatorCapacity > 0)
                Repeater {
                    id: indicatorRepeater
                    model: PanelItems.ids
                    delegate: PunchiPanelIndicatorButton {
                        isExpandableSlot: false
                    }
                }
            }
            PunchiTopBarButton {
                id: notificationBell
                objectName: "topBarNotifications"
                visible: !root.controlCenterNotificationsMode
                    && (!!root.notificationHistory?.available || root.fallbackHistoryActive)
                    && PanelItems.inPanel(root.panelItemModes, root.panelShowAll, "notifications", true)
                pointerHovered: root.pointerOver(notificationBell)
                selected: notificationHistoryPopup.openRequested
                selectionActive: root.popupOpen
                tooltipAnchorFloorY: root.popupAnchorFloorY
                iconName: "notification-inactive-symbolic"
                fallbackIconName: "notifications"
                text: qsTr("Notifications")
                accessibleName: root.fallbackUnreadCount > 0
                    ? qsTr("Notifications (%n unread)", "", root.fallbackUnreadCount)
                    : qsTr("Notifications")
                toolTipText: accessibleName
                showLabel: false
                iconSize: root.effectiveIconSize
                motionEnabled: !root.reducedMotion
                onClicked: {
                    if (root.fallbackHistoryActive) {
                        if (notificationHistoryPopup.openRequested) {
                            notificationHistoryPopup.close()
                        } else {
                            root.preparePopupSwitch(notificationHistoryPopup)
                            if (root.notificationFallback)
                                root.notificationFallback.markHistoryRead()
                            notificationHistoryPopup.open()
                        }
                        return
                    }
                    if (root.notificationHistory?.open())
                        root.preparePopupSwitch(null)
                }

                Rectangle {
                    id: notificationUnreadBadge
                    objectName: "topBarNotificationsBadge"
                    visible: root.fallbackUnreadCount > 0
                    z: 2
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: Math.max(0, Math.round(Kirigami.Units.smallSpacing * 0.5))
                    anchors.rightMargin: Math.max(0, Math.round(Kirigami.Units.smallSpacing * 0.5))
                    height: Math.max(14, unreadBadgeLabel.implicitHeight)
                    width: Math.max(height, unreadBadgeLabel.implicitWidth + 6)
                    radius: height / 2
                    color: Kirigami.Theme.highlightColor
                    Accessible.ignored: true

                    Label {
                        id: unreadBadgeLabel
                        anchors.centerIn: parent
                        text: root.fallbackUnreadCount > 99 ? "99+" : String(root.fallbackUnreadCount)
                        font.family: Kirigami.Theme.smallFont.family
                        font.pixelSize: Math.max(9, Kirigami.Units.smallSpacing * 2 + 1)
                        font.weight: Font.Bold
                        color: Kirigami.Theme.highlightedTextColor
                        textFormat: Text.PlainText
                        Accessible.ignored: true
                    }
                }
            }
            PunchiTopBarButton {
                id: searchButton
                pointerHovered: root.pointerOver(searchButton)
                selectionActive: root.popupOpen
                tooltipAnchorFloorY: root.popupAnchorFloorY
                objectName: "topBarSearch"
                iconName: "search"
                text: qsTr("Search")
                showLabel: false
                iconSize: root.effectiveIconSize
                accessibleName: qsTr("Search with KRunner")
                motionEnabled: !root.reducedMotion
                onClicked: {
                    root.closePopups()
                    root.krunnerRequested()
                }
            }
            PunchiTopBarButton {
                id: quickControlsButton
                pointerHovered: root.pointerOver(quickControlsButton)
                selectionActive: root.popupOpen
                tooltipAnchorFloorY: root.popupAnchorFloorY
                objectName: "topBarQuickControls"
                iconName: "settings-configure"
                text: qsTr("Quick controls")
                showLabel: false
                iconSize: root.effectiveIconSize
                selected: quickControlsPopup.openRequested
                accessibleName: root.controlCenterNotificationsMode && root.fallbackUnreadCount > 0
                    ? qsTr("Quick controls (%n unread notification(s))", "", root.fallbackUnreadCount)
                    : qsTr("Quick controls")
                motionEnabled: !root.reducedMotion
                onClicked: root.toggleQuickControls()

                Rectangle {
                    id: quickControlsUnreadBadge
                    objectName: "topBarQuickControlsBadge"
                    visible: root.controlCenterNotificationsMode && root.fallbackUnreadCount > 0
                    z: 2
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: Math.max(0, Math.round(Kirigami.Units.smallSpacing * 0.5))
                    anchors.rightMargin: Math.max(0, Math.round(Kirigami.Units.smallSpacing * 0.5))
                    height: Math.max(14, quickControlsUnreadLabel.implicitHeight)
                    width: Math.max(height, quickControlsUnreadLabel.implicitWidth + 6)
                    radius: height / 2
                    color: Kirigami.Theme.highlightColor
                    Accessible.ignored: true

                    Label {
                        id: quickControlsUnreadLabel
                        anchors.centerIn: parent
                        text: root.fallbackUnreadCount > 99 ? "99+" : String(root.fallbackUnreadCount)
                        font.family: Kirigami.Theme.smallFont.family
                        font.pixelSize: Math.max(9, Kirigami.Units.smallSpacing * 2 + 1)
                        font.weight: Font.Bold
                        color: Kirigami.Theme.highlightedTextColor
                        textFormat: Text.PlainText
                        Accessible.ignored: true
                    }
                }
            }
            Item {
                id: clockRightSlot
                visible: !root.clockCentered
                implicitWidth: clockButton.implicitWidth
                implicitHeight: clockButton.implicitHeight
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: implicitHeight
                Layout.alignment: Qt.AlignVCenter
            }
        }
        PunchiTopBarButton {
            id: desktopPeekButton
            anchors.right: parent.right
            anchors.rightMargin: Kirigami.Units.mediumSpacing
            anchors.verticalCenter: parent.verticalCenter
            objectName: "topBarDesktopPeek"
            visible: !!root.desktopPeek?.available
                && PanelItems.inPanel(root.panelItemModes, root.panelShowAll, "desktopPeek", false)
            enabled: !!root.desktopPeek?.available && !root.desktopPeek.pending
            pointerHovered: root.pointerOver(desktopPeekButton)
            selectionActive: root.popupOpen
            tooltipAnchorFloorY: root.popupAnchorFloorY
            iconName: "user-desktop-symbolic"
            fallbackIconName: "user-desktop"
            monochromeIcon: true
            text: selected ? qsTr("Stop Peeking at Desktop") : qsTr("Peek at Desktop")
            accessibleName: text
            toolTipText: text
            Accessible.checkable: true
            Accessible.checked: selected
            showLabel: false
            iconSize: root.effectiveIconSize
            selected: !!root.desktopPeek?.showingDesktop
            motionEnabled: !root.reducedMotion
            onClicked: root.toggleDesktopPeek()
        }
        PunchiTopBarClockTrigger {
            id: clockButton
            parent: root.clockCentered ? clockCenterSlot : clockRightSlot
            anchors.centerIn: parent
            width: implicitWidth
            height: implicitHeight
            pointerHovered: root.pointerOver(clockButton)
            selectionActive: root.popupOpen
            objectName: "topBarClock"
            text: root.clockText
            showLabel: true
            recessed: root.clockCentered || root.clockPopupMode === "balloon"
            showCpuPill: root.clockShowCpuPill
            cpuPercent: root.controls && root.controls.telemetry && root.controls.telemetry.available
                ? root.controls.telemetry.cpuPercent : -1
            showWeatherPill: root.clockShowWeatherPill
            weatherConfigured: !!(root.controls && root.controls.weather && root.controls.weather.configured)
            weatherHasForecast: !!(root.controls && root.controls.weather && root.controls.weather.hasForecast)
            weatherTemp: root.controls && root.controls.weather ? root.controls.weather.temperature : 0
            weatherIcon: root.controls && root.controls.weather
                ? root.controls.weather.iconName : "weather-none-available"
            showMediaPill: root.clockShowMediaPill
            spectrumMulticolor: root.clockMediaSpectrumMulticolor
            mediaAvailable: !!(root.controls && root.controls.media && root.controls.media.available)
            mediaPlaying: !!(root.controls && root.controls.media && root.controls.media.playing)
            maximumLabelWidth: root.clockAvailableTextWidth
            reservedLabelWidth: Math.min(root.clockAvailableTextWidth,
                stableClockMetrics.advanceWidth)
            selected: calendarPopup.openRequested
            accessibleName: root.clockAccessibleName
            motionEnabled: !root.reducedMotion
            availableBarHeight: root.interactiveInterior
            tooltipAnchorFloorY: root.popupAnchorFloorY
            toolTipText: root.clockDateFormat === "hidden"
                ? root.clockAccessibleName : root.clockFullText
            onClicked: root.toggleCalendar()
        }
    }
    PunchiTopBarPopup {
        id: menuPopup
        objectName: "topBarMenuPopup"
        parent: root
        anchorItem: punchiButton
        minimumAnchorBottomY: root.popupAnchorFloorY
        preferredWidth: Kirigami.Units.gridUnit * 17
        readonly property real rightRoom: menuPopup.windowWidth - menuPopup.screenMargin
            - menuPopup.primaryScreenX - menuPopup.primaryWidth
        readonly property real leftRoom: menuPopup.primaryScreenX - menuPopup.screenMargin
        readonly property real minimumSideWidth: Kirigami.Units.gridUnit * 11
        extendLeft: !!(root.menuContent && root.menuContent.lateralRecent && root.menuContent.sideOnLeft)
        sideExtension: root.menuContent && root.menuContent.lateralRecent
            ? root.menuContent.sideWidth + root.menuContent.sideGap : 0
        primaryContentHeight: root.menuContent
            ? root.menuContent.primaryContentHeight : Kirigami.Units.gridUnit * 4
        onVisibleChanged: {
            if (visible) menuReleaseTimer.stop()
            else if (!openRequested && root.menuContentRequested) menuReleaseTimer.restart()
        }
        Loader {
            id: menuContentLoader
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            active: root.menuContentRequested || menuPopup.visible || menuPopup.openRequested
            function focusFirst(): void {
                if (item && typeof item.focusFirst === "function") item.focusFirst()
            }
            sourceComponent: Component {
                PunchiTopBarMenuContent {
                    id: menuContent
                    maximumHeight: menuPopup.maximumContentHeight
                    primaryContentWidth: Math.max(0, menuPopup.primaryWidth - menuPopup.inset * 2)
                    menuInset: menuPopup.inset
                    sideOnLeft: menuPopup.rightRoom - menuContent.sideGap < menuPopup.minimumSideWidth
                        && menuPopup.leftRoom - menuContent.sideGap >= menuPopup.minimumSideWidth
                    sideWidth: {
                        const room = (menuContent.sideOnLeft ? menuPopup.leftRoom : menuPopup.rightRoom)
                            - menuContent.sideGap
                        return room >= menuPopup.minimumSideWidth ? Math.min(Kirigami.Units.gridUnit * 14, room) : 0
                    }
                    recent: root.recentFiles
                    session: root.sessionActions
                    updateNotice: root.updateNotice
                    userDisplayName: root.userDisplayName
                    shortcutHints: root.shortcutHints
                    onDockSettingsRequested: {
                        root.closePopups()
                        root.dockSettingsRequested()
                    }
                    onAboutRequested: { root.closePopups(); root.aboutRequested() }
                    onSystemSettingsRequested: { root.closePopups(); root.systemSettingsRequested() }
                    onDiscoverRequested: { root.closePopups(); root.discoverRequested() }
                    onSystemMonitorRequested: { root.closePopups(); root.systemMonitorRequested() }
                    onRecentFileRequested: function(resource) {
                        root.closePopups()
                        root.recentFileRequested(resource)
                    }
                    onSessionActionRequested: function(action) {
                        root.closePopups()
                        root.sessionActionRequested(action)
                    }
                }
            }
        }
        Connections {
            target: menuPopup
            function onClosed() {
                if (root.menuContent) root.menuContent.resetRecent()
                if (!menuPopup.visible && !menuPopup.openRequested && root.menuContentRequested)
                    menuReleaseTimer.restart()
            }
        }
    }
    PunchiTopBarPopup {
        id: quickControlsPopup
        objectName: "topBarQuickControlsPopup"
        keepOpen: root.controlCenterKeepOpen
        escapeOwnedByChild: quickAppContextPopup.visible
        property var pendingCapture: null
        property bool pendingDisplayOsd: false
        parent: root
        anchorItem: quickControlsButton
        minimumAnchorBottomY: root.popupAnchorFloorY
        alignment: "right"
        preferredWidth: root.controlCenterWidth
        availableLeft: Math.max(Kirigami.Units.smallSpacing,
            root.workArea.x + Kirigami.Units.smallSpacing)
        availableRight: Math.min(root.width - Kirigami.Units.smallSpacing,
            root.workArea.x + root.workArea.width - Kirigami.Units.smallSpacing)
        availableBottom: Math.min(root.height - Kirigami.Units.smallSpacing,
            root.workArea.y + root.workArea.height - Kirigami.Units.smallSpacing)
        contentMaximumHeight: root.controlCenterSize.maximumContentHeight
        minimumContentHeight: 0
        keepBelowAnchor: true
        revealOnOpen: true
        reducedMotion: root.reducedMotion
        // The transparent modeless overlay lets native outside presses close
        // the card while leaving the gear press to the toggle itself.
        dim: true
        Overlay.modeless: Item {
            id: outsideRegion
            containmentMask: QtObject {
                function contains(position: point): bool {
                    return !quickControlsButton.contains(
                        quickControlsButton.mapFromItem(outsideRegion, position))
                }
            }
        }
        enter: null
        exit: quickControlsPopup.reducedMotion ? null : revealExitTransition
        readonly property Transition revealExitTransition: Transition {
            NumberAnimation {
                target: quickControlsPopup
                property: "revealProgress"
                to: 0
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.exit
            }
        }
        RowLayout {
            id: controlCenterHeader
            objectName: "controlCenterHeader"
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: qsTr("Control centre")
                font.bold: true
                elide: Text.ElideRight
            }
            ToolButton {
                id: controlCenterKeepOpenButton
                objectName: "controlCenterKeepOpen"
                PunchiPointerCursor {}
                display: AbstractButton.IconOnly
                flat: true
                icon.name: root.controlCenterKeepOpen ? "window-pin-symbolic" : "window-unpin-symbolic"
                icon.width: Kirigami.Units.iconSizes.small
                icon.height: Kirigami.Units.iconSizes.small
                Accessible.name: qsTr("Keep open")
                checkable: true
                checked: root.controlCenterKeepOpen
                onClicked: root.controlCenterKeepOpenRequested(checked)
                PunchiBalloonTooltip {
                    objectName: "controlCenterKeepOpenTooltip"
                    targetItem: controlCenterKeepOpenButton
                    text: qsTr("Keep open")
                    textFormat: Text.PlainText
                    visible: controlCenterKeepOpenButton.hovered
                }
            }
            ToolButton {
                id: controlCenterSettingsButton
                objectName: "controlCenterSettings"
                PunchiPointerCursor {}
                display: AbstractButton.IconOnly
                flat: true
                icon.name: "settings-configure"
                icon.width: Kirigami.Units.iconSizes.small
                icon.height: Kirigami.Units.iconSizes.small
                Accessible.name: qsTr("Control centre settings")
                onClicked: {
                    quickControlsPopup.close()
                    root.panelSettingsRequested("control-center")
                }
                PunchiBalloonTooltip {
                    objectName: "controlCenterSettingsTooltip"
                    targetItem: controlCenterSettingsButton
                    text: qsTr("Control centre settings")
                    textFormat: Text.PlainText
                    visible: controlCenterSettingsButton.hovered
                }
            }
        }
        onVisibleChanged: {
            if (visible) controlsReleaseTimer.stop()
            else if (!openRequested && root.controlsCardRequested) controlsReleaseTimer.restart()
        }
        Loader {
            id: controlsCardLoader
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            active: root.controlsCardRequested || quickControlsPopup.visible || quickControlsPopup.openRequested
            property bool awaitingNotificationActivation: false
            Connections {
                target: root.controls
                ignoreUnknownSignals: true
                function onNotificationAppActivated() {
                    if (controlsCardLoader.awaitingNotificationActivation) {
                        controlsCardLoader.awaitingNotificationActivation = false
                        quickControlsPopup.close()
                    }
                }
                function onNotificationAppUnavailable() {
                    controlsCardLoader.awaitingNotificationActivation = false
                }
            }
            function focusFirst(): void {
                if (item && typeof item.focusFirst === "function") item.focusFirst()
            }
            sourceComponent: Component {
                PunchiTopBarControlsCard {
                    id: controlsCard
                    entries: root.panelEntries.entries
                    omittedEntries: root.centreOmissions
                    onEntryRequested: function(id, anchor) { root.openEntry(id, anchor) }
                    manageNetworkScanning: false
                    controls: root.controls
                    layout: root.controlCenterLayout
                    split: root.controlCenterSize.split
                    primaryWidth: root.controlCenterSize.primaryWidth - quickControlsPopup.inset * 2
                    itemModes: root.controlCenterItemModes
                    showAll: root.controlCenterShowAll
                    onPanelSettingsRequested: { root.closePopups(); root.dockSettingsRequested() }
                    maximumHeight: root.controlCenterSize.maximumContentHeight
                    fillHeight: root.controlCenterSize.fillHeight
                    singleColumn: root.controlCenterSize.singleColumn
                    reducedMotion: root.reducedMotion
                    onBluetoothPairingRequested: root.bluetoothPairingRequested()
                    screenCaptureAvailable: root.screenCaptureAvailable
                    displayOsdAvailable: root.displayOsdAvailable
                    multipleScreens: root.multipleScreens
                    pinnedApps: root.controlCenterPinnedApps
                    notificationsEnabled: root.fallbackHistoryActive
                    notificationsRequested: root.notificationFallbackEnabled
                        && root.notificationFallbackHistoryEnabled
                    notificationsActive: quickControlsPopup.visible && quickControlsPopup.openRequested
                    notificationEntries: root.fallbackHistoryActive && root.notificationFallback
                        ? root.notificationFallback.history : []
                    notificationUnreadCount: root.fallbackUnreadCount
                    onEnableNotificationFallbackRequested: root.enableNotificationFallbackRequested()
                    onNotificationRemoveRequested: id => {
                        if (root.notificationFallback)
                            root.notificationFallback.removeHistoryItem(id)
                    }
                    onNotificationClearAllRequested: {
                        if (root.notificationFallback)
                            root.notificationFallback.clearHistory()
                    }
                    onNotificationActivateRequested: (id, desktopEntry, invokeDefault, isLive, appName, appIcon, appIconIsFile) => {
                        if (isLive && invokeDefault && root.notificationFallback) {
                            root.notificationFallback.invokeAction(id, "default", root.Window.window)
                            quickControlsPopup.close()
                        } else if (desktopEntry.length > 0 && root.controls
                            && typeof root.controls.activateNotificationApplication === "function") {
                            controlsCardLoader.awaitingNotificationActivation = true
                            root.controls.activateNotificationApplication(
                                desktopEntry, appName, appIcon, appIconIsFile)
                        }
                    }
                    onScreenCaptureRequested: recording => {
                        if (!quickControlsPopup.openRequested || quickControlsPopup.pendingCapture !== null) return
                        quickControlsPopup.pendingCapture = recording
                        quickControlsPopup.close()
                    }
                    onDisplayOsdRequested: {
                        if (!quickControlsPopup.openRequested || quickControlsPopup.pendingDisplayOsd) return
                        quickControlsPopup.pendingDisplayOsd = true
                        quickControlsPopup.close()
                    }
                    onQuickAppLaunchRequested: desktopId => {
                        root.closePopups()
                        root.controlCenterQuickAppLaunchRequested(desktopId)
                    }
                    onQuickAppContextRequested: function(desktopId, title, anchor, position, focusReason) {
                        root.openQuickAppContext(desktopId, title, anchor, position, focusReason)
                    }
                    onQuickAppPinRequested: desktopId => root.controlCenterQuickAppPinRequested(desktopId)
                    onSettingsRequested: function(module) {
                        root.closePopups()
                        root.settingsModuleRequested(module)
                    }
                }
            }
        }
        onClosed: {
            root.closeQuickAppContext(false)
            if (root.controlsCard) root.controlsCard.resetDetail()
            const recording = quickControlsPopup.pendingCapture
            quickControlsPopup.pendingCapture = null
            if (recording !== null) root.screenCaptureRequested(recording)
            const openDisplayOsd = quickControlsPopup.pendingDisplayOsd
            quickControlsPopup.pendingDisplayOsd = false
            if (openDisplayOsd) root.displayOsdRequested()
            if (!quickControlsPopup.visible && !quickControlsPopup.openRequested && root.controlsCardRequested)
                controlsReleaseTimer.restart()
        }
    }
    PunchiTopBarPopup {
        id: entryPopup
        objectName: "topBarEntryPopup"
        parent: root
        minimumAnchorBottomY: root.popupAnchorFloorY
        onClosed: {
            const origin = root.entryFromCentreOrigin || entryPopup.anchorItem
            root.entryFromCentreOrigin = null
            if (!root.entryFromCentre || entryPopup.suppressFocusRestore || !root.windowActive) {
                if (!root.activePopup) root.memoryReleaseRequested()
                return
            }
            root.entryFromCentre = false
            Qt.callLater(function() {
                if (root.activePopup) return
                root.openQuickControls()
                Qt.callLater(function() {
                    if (quickControlsPopup.openRequested && origin && origin.visible)
                        origin.forceActiveFocus(Qt.PopupFocusReason)
                })
            })
        }

        alignment: "center"
        preferredWidth: Kirigami.Units.gridUnit * (root.entryId === "energyMenu" ? 29
            : root.entryId === "volume" || root.entryId === "storage" ? 25 : 21)
        revealOnOpen: true
        reducedMotion: root.reducedMotion
        PunchiTopBarEntryContent {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            controls: root.controls
            reducedMotion: root.reducedMotion
            audioMixer: root.audioMixer
            entryId: root.entryId
            showBatteryPercentage: root.showBatteryPercentage
            active: entryPopup.visible
            maximumHeight: entryPopup.maximumContentHeight
            onBackRequested: entryPopup.close()
            onShowBatteryPercentageRequested: value => {
                root.showBatteryPercentageRequested(value)
                entryPopup.close()
            }
            onBluetoothPairingRequested: {
                root.closePopups()
                root.bluetoothPairingRequested()
            }
            onKdeConnectRequested: {
                root.closePopups()
                root.kdeConnectRequested()
            }
            onSettingsRequested: function(module) {
                root.closePopups()
                root.settingsModuleRequested(module)
            }
            onEnableFallbackRequested: root.enableNotificationFallbackRequested()
        }
    }
    PunchiTopBarPopup {
        id: calendarPopup
        objectName: "topBarCalendarPopup"
        parent: root
        anchorItem: clockButton
        minimumAnchorBottomY: root.popupAnchorFloorY
        alignment: root.clockCentered ? "center" : "right"
        preferredWidth: root.clockPopupMode === "balloon"
            ? Math.min(calendarPopup.boundsWidth,
                Math.min(Kirigami.Units.gridUnit * 39,
                    Math.max(Kirigami.Units.gridUnit * 24, Math.round(root.width * 0.54))))
            : Kirigami.Units.gridUnit * 20
        revealOnOpen: root.clockPopupMode === "balloon"
        reducedMotion: root.reducedMotion
        escapeOwnedByChild: !!(root.loadedClockPopup && root.loadedClockPopup.weatherPickerOpen === true)
        onVisibleChanged: {
            if (visible) clockReleaseTimer.stop()
            else if (!openRequested && root.clockPopupRequested) clockReleaseTimer.restart()
        }
        onClosed: if (!calendarPopup.visible && !calendarPopup.openRequested && root.clockPopupRequested)
            clockReleaseTimer.restart()
        Item {
            id: clockPopupSlot
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: clockPopupFlickable.implicitHeight
            function focusFirst(): void {
                clockPopupFlickable.focusFirst()
            }

            Flickable {
                id: clockPopupFlickable
                anchors.fill: parent
                implicitHeight: Math.min(calendarPopup.maximumContentHeight, clockPopupLoader.implicitHeight)
                contentWidth: width
                contentHeight: clockPopupLoader.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function focusFirst(): void {
                    if (root.loadedClockPopup && typeof root.loadedClockPopup.focusFirst === "function")
                        root.loadedClockPopup.focusFirst()
                }
                ScrollBar.vertical: PunchiVerticalScrollBar {
                    id: clockPopupScrollBar
                }
                Loader {
                    id: clockPopupLoader
                    active: root.clockPopupRequested || calendarPopup.visible || calendarPopup.openRequested
                    width: Math.max(0, clockPopupFlickable.width - clockPopupScrollBar.clearance)
                    sourceComponent: root.clockPopupMode === "balloon"
                        ? clockBalloonComponent : classicCalendarComponent
                }
            }

            // Passive non-sizing overlay above clockPopupFlickable so the city
            // search drop-down extends outside the narrow weather column and
            // scroll viewport without changing popup or Dashboard geometry.
            Item {
                id: clockPopupOverlay
                objectName: "clockPopupOverlay"
                anchors.fill: parent
                z: 50
            }
        }
        Component {
            id: clockBalloonComponent
            PunchiTopBarClockBalloon {
                now: root.now
                hostInfo: root.hostInfo
                media: root.controls ? root.controls.media : null
                spectrum: root.controls && root.controls.spectrum ? root.controls.spectrum : null
                equalizer: root.controls && root.controls.audioEqualizer ? root.controls.audioEqualizer : null
                audioOutputs: root.controls && root.controls.audioOutputs ? root.controls.audioOutputs : null
                audio: root.controls ? root.controls.audio : null
                mediaSpectrumMulticolor: root.clockMediaSpectrumMulticolor
                mediaArtworkStyle: root.clockMediaArtworkStyle
                performanceAlerts: root.performanceAlerts
                mediaLayout: root.clockMediaLayout
                telemetry: root.controls && root.controls.telemetry ? root.controls.telemetry : null
                desktops: root.controls && root.controls.desktops ? root.controls.desktops : null
                previewWindows: root.controls && root.controls.desktopPreviewWindows ? root.controls.desktopPreviewWindows : []
                previewScreen: root.screenGeometry
                desktopCubeAvailable: root.desktopCubeAvailable
                applicationCatalog: root.controls && root.controls.applicationCatalog ? root.controls.applicationCatalog : null
                wallpaperSource: root.clockBalloonOpen && root.clockBalloonTab === 3
                    && root.controls && typeof root.controls.desktopWallpaperUrl === "function"
                    ? root.controls.desktopWallpaperUrl(root.screenIndex,
                        Kirigami.Theme.backgroundColor.hslLightness < 0.5)
                    : ""
                energy: root.controls && root.controls.energy ? root.controls.energy : null
                holidays: root.controls && root.controls.holidays ? root.controls.holidays : null
                powerProfileShortcut: root.shortcutHints && root.shortcutHints.powerProfile
                    ? String(root.shortcutHints.powerProfile) : ""
                powerProfileColorEnabled: root.powerProfileColorEnabled
                powerSaverColor: root.powerSaverColor
                balancedColor: root.balancedColor
                performanceColor: root.performanceColor
                weather: root.controls && root.controls.weather ? root.controls.weather : null
                plasmaWeatherAvailable: !!(root.controls && root.controls.plasmaWeatherAvailable)
                kweatherAvailable: !!(root.controls && root.controls.kweatherAvailable)
                hostActive: calendarPopup.visible && calendarPopup.openRequested
                overlayParent: clockPopupOverlay
                overlayScrollY: clockPopupFlickable.contentY
                reducedMotion: root.reducedMotion
                onSystemMonitorRequested: {
                    root.closePopups()
                    root.systemMonitorRequested()
                }
                onAudioSettingsRequested: { root.closePopups(); root.settingsModuleRequested("audio") }
                onPowerSettingsRequested: {
                    root.closePopups()
                    root.settingsModuleRequested("energy")
                }
                onPlasmaWeatherRequested: {
                    root.closePopups()
                    root.plasmaWeatherRequested()
                }
                onRegionalSettingsRequested: {
                    root.closePopups()
                    root.settingsModuleRequested("region")
                }
                onKweatherRequested: {
                    root.closePopups()
                    root.kweatherRequested()
                }
                onWeatherUnitChanged: unit => root.weatherUnitRequested(unit)
                onDesktopOverviewRequested: {
                    root.closePopups()
                    root.desktopOverviewRequested()
                }
                onDesktopCubeRequested: {
                    root.closePopups()
                    root.desktopCubeRequested()
                }
                onDesktopSettingsRequested: {
                    root.closePopups()
                    root.settingsModuleRequested("desktops")
                }
                onDesktopWindowActivateRequested: function(winId, desktopId) {
                    root.closePopups()
                    root.desktopWindowActivateRequested(winId, desktopId)
                }
                onSettingsRequested: function(section) {
                    const target = section
                    calendarPopup.close()
                    root.panelSettingsRequested(target)
                }
            }
        }
        Component {
            id: classicCalendarComponent
            PunchiTopBarCalendar {
                now: root.now
                holidayService: root.controls && root.controls.holidays ? root.controls.holidays : null
            }
        }
    }
    Connections {
        target: root.trayEnabled && root.controls && root.controls.tray ? root.controls.tray : null
        ignoreUnknownSignals: true
        function onMenuItemsChanged() {
            const tray = trayStrip.tray
            if (tray && trayMenuPopup.openRequested && root.trayMenuContent
                    && tray.menuItemId !== root.trayMenuContent.targetItemId)
                trayMenuPopup.close()
        }
        function onMenuRequestFinished(key, requestId, opened) {
            const tray = trayStrip.tray
            if (!tray || root.pendingTrayRequestId !== requestId || root.pendingTrayKey !== key) return
            root.pendingTrayKey = ""
            root.pendingTrayRequestId = 0
            if (!opened || tray.menuItemId !== key) return
            const anchor = root.trayAnchorButton(key)
            if (!anchor) {
                tray.closeMenu(key, requestId)
                return
            }
            root.openTrayRequestId = requestId
            trayReleaseTimer.stop()
            root.trayMenuRequested = true
            root.preparePopupSwitch(trayMenuPopup)
            if (root.trayMenuContent) {
                root.trayMenuContent.targetItemId = key
                root.trayMenuContent.resetSubmenus()
            }
            trayMenuPopup.anchorItem = anchor
            trayMenuPopup.open()
        }
    }
    PunchiTopBarPopup {
        id: trayMenuPopup
        objectName: "topBarTrayMenuPopup"
        parent: root
        minimumAnchorBottomY: root.popupAnchorFloorY
        alignment: "center"
        preferredWidth: (root.trayMenuContent
            ? root.trayMenuContent.desiredPrimaryWidth : Kirigami.Units.gridUnit * 14) + trayMenuPopup.inset * 2
        revealOnOpen: true
        reducedMotion: root.reducedMotion
        readonly property real rightRoom: trayMenuPopup.windowWidth - trayMenuPopup.screenMargin
            - trayMenuPopup.primaryScreenX - trayMenuPopup.primaryWidth
        readonly property real leftRoom: trayMenuPopup.primaryScreenX - trayMenuPopup.screenMargin
        readonly property real minimumSideWidth: Kirigami.Units.gridUnit * 10
        extendLeft: !!(root.trayMenuContent && root.trayMenuContent.lateralSubmenu && root.trayMenuContent.sideOnLeft)
        sideExtension: root.trayMenuContent && root.trayMenuContent.lateralSubmenu
            ? root.trayMenuContent.sideWidth + root.trayMenuContent.sideGap : 0
        primaryContentHeight: root.trayMenuContent
            ? root.trayMenuContent.primaryContentHeight : Kirigami.Units.gridUnit * 4
        onVisibleChanged: {
            if (visible) trayReleaseTimer.stop()
            else if (!openRequested && root.trayMenuRequested) trayReleaseTimer.restart()
        }
        onClosed: {
            const closedKey = root.trayMenuContent ? root.trayMenuContent.targetItemId : ""
            if (root.trayMenuContent) {
                root.trayMenuContent.resetSubmenus()
                root.trayMenuContent.targetItemId = ""
            }
            const tray = root.controls && root.controls.tray ? root.controls.tray : null
            const requestId = root.openTrayRequestId
            root.openTrayRequestId = 0
            if (tray && closedKey.length > 0 && requestId !== 0 && typeof tray.closeMenu === "function")
                tray.closeMenu(closedKey, requestId)
            if (!trayMenuPopup.visible && !trayMenuPopup.openRequested && root.trayMenuRequested)
                trayReleaseTimer.restart()
        }
        Loader {
            id: trayMenuContentLoader
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            active: root.trayMenuRequested || trayMenuPopup.visible || trayMenuPopup.openRequested
            function focusFirst(): void {
                if (item && typeof item.focusFirst === "function") item.focusFirst()
            }
            sourceComponent: Component {
                PunchiTopBarTrayMenuContent {
                    id: trayMenuContent
                    readonly property var trayObj: root.controls && root.controls.tray ? root.controls.tray : null
                    menuItems: trayObj && trayObj.menuItemId === targetItemId && trayObj.menuItems
                        ? trayObj.menuItems : []
                    menuSerial: trayObj && trayObj.menuSerial !== undefined ? Number(trayObj.menuSerial) : 0
                    maximumHeight: trayMenuPopup.maximumContentHeight
                    primaryContentWidth: Math.max(0, trayMenuPopup.primaryWidth - trayMenuPopup.inset * 2)
                    menuInset: trayMenuPopup.inset
                    motionEnabled: !root.reducedMotion
                    sideOnLeft: trayMenuPopup.rightRoom - trayMenuContent.sideGap < trayMenuPopup.minimumSideWidth
                        && trayMenuPopup.leftRoom - trayMenuContent.sideGap >= trayMenuPopup.minimumSideWidth
                    sideWidth: {
                        const room = (trayMenuContent.sideOnLeft ? trayMenuPopup.leftRoom : trayMenuPopup.rightRoom)
                            - trayMenuContent.sideGap
                        const target = trayMenuContent.desiredSideWidth
                        return room >= trayMenuPopup.minimumSideWidth
                            ? Math.min(target > 0 ? target : Kirigami.Units.gridUnit * 15, room) : 0
                    }
                    onItemTriggered: function(commandId) {
                        const tray = root.controls && root.controls.tray ? root.controls.tray : null
                        const key = trayMenuContent.targetItemId
                        if (tray && key.length > 0)
                            tray.triggerMenuItem(key, commandId)
                        trayMenuPopup.close()
                    }
                    onSubmenuRequested: function(menuId) {
                        const tray = root.controls && root.controls.tray ? root.controls.tray : null
                        const key = trayMenuContent.targetItemId
                        if (tray && key.length > 0 && typeof tray.requestSubmenu === "function")
                            tray.requestSubmenu(key, menuId)
                    }
                    onCloseRequested: trayMenuPopup.close()
                }
            }
        }
    }
    PunchiTopBarPopup {
        id: trayOverflowPopup
        objectName: "topBarTrayOverflowPopup"
        parent: root
        minimumAnchorBottomY: root.popupAnchorFloorY
        alignment: "center"
        preferredWidth: Kirigami.Units.gridUnit * 17
        revealOnOpen: true
        reducedMotion: root.reducedMotion
        onVisibleChanged: {
            if (visible) trayOverflowReleaseTimer.stop()
            else if (!openRequested && root.trayOverflowRequested) trayOverflowReleaseTimer.restart()
        }
        onClosed: {
            if (!trayOverflowPopup.visible && !trayOverflowPopup.openRequested && root.trayOverflowRequested)
                trayOverflowReleaseTimer.restart()
        }
        Loader {
            id: trayOverflowContentLoader
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            active: root.trayOverflowRequested || trayOverflowPopup.visible || trayOverflowPopup.openRequested
            function focusFirst(): void {
                if (item && typeof item.focusFirst === "function") item.focusFirst()
            }
            sourceComponent: Component {
                PunchiTopBarTrayOverflowContent {
                    tray: trayStrip.tray
                    trayItemModes: root.trayItemModes
                    autoHideEnabled: root.trayAutoHideEnabled
                    motionEnabled: !root.reducedMotion
                    activeTrayKey: trayMenuPopup.openRequested && root.trayMenuContent
                        ? root.trayMenuContent.targetItemId : ""
                    screenGeometry: root.screenGeometry
                    barCoordinateItem: root
                    hiddenCount: trayStrip.hiddenCount
                    onMenuRequested: key => root.requestTrayMenu(key)
                    onItemModeRequested: (appKey, mode) => root.trayItemModeRequested(appKey, mode)
                    onCloseRequested: trayOverflowPopup.close()
                }
            }
        }
    }
    PunchiTopBarPopup {
        id: notificationHistoryPopup
        objectName: "topBarNotificationHistoryPopup"
        parent: root
        anchorItem: notificationBell
        minimumAnchorBottomY: root.popupAnchorFloorY
        alignment: "center"
        keepBelowAnchor: true
        availableBottom: root.workArea.height > 0
            ? root.workArea.y + root.workArea.height - notificationHistoryPopup.screenMargin
            : notificationHistoryPopup.windowHeight - notificationHistoryPopup.screenMargin
        preferredWidth: Math.min(Math.round(Kirigami.Units.gridUnit * 21),
            Math.max(Kirigami.Units.gridUnit * 14, notificationHistoryPopup.boundsWidth))
        revealOnOpen: true
        reducedMotion: root.reducedMotion
        readonly property real usableHeight: Math.max(0,
            notificationHistoryPopup.availableBottom
            - (notificationHistoryPopup.anchorBottomY + notificationHistoryPopup.anchorGap)
            - notificationHistoryPopup.tailHeight - notificationHistoryPopup.inset * 2)
        readonly property real chromeReserve: notificationHistoryLoader.item
            ? (notificationHistoryLoader.item as PunchiNotificationHistoryContent).chromeHeight
            : Kirigami.Units.gridUnit * 4.5
        readonly property real maxHistoryListHeight: Math.max(Kirigami.Units.gridUnit * 6,
            Math.min(Kirigami.Units.gridUnit * 22,
                Math.round((notificationHistoryPopup.usableHeight
                    - notificationHistoryPopup.chromeReserve) * 0.72)))
        Loader {
            id: notificationHistoryLoader
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            active: notificationHistoryPopup.visible || notificationHistoryPopup.openRequested
            property bool awaitingNotificationActivation: false
            Connections {
                target: root.controls
                ignoreUnknownSignals: true
                function onNotificationAppActivated() {
                    if (notificationHistoryLoader.awaitingNotificationActivation) {
                        notificationHistoryLoader.awaitingNotificationActivation = false
                        notificationHistoryPopup.close()
                    }
                }
                function onNotificationAppUnavailable() {
                    notificationHistoryLoader.awaitingNotificationActivation = false
                }
            }
            function focusFirst(): void {
                if (item && typeof item.focusFirst === "function") item.focusFirst()
            }
            sourceComponent: Component {
                PunchiNotificationHistoryContent {
                    entries: root.fallbackHistoryActive && root.notificationFallback
                        ? root.notificationFallback.history : []
                    maxListHeight: notificationHistoryPopup.maxHistoryListHeight
                    active: notificationHistoryPopup.visible && notificationHistoryPopup.openRequested
                    reducedMotion: root.reducedMotion
                    onRemoveRequested: id => {
                        if (root.notificationFallback)
                            root.notificationFallback.removeHistoryItem(id)
                    }
                    onClearAllRequested: {
                        if (root.notificationFallback)
                            root.notificationFallback.clearHistory()
                    }
                    onActivateRequested: (id, desktopEntry, invokeDefault, isLive, appName, appIcon, appIconIsFile) => {
                        if (isLive && invokeDefault && root.notificationFallback) {
                            root.notificationFallback.invokeAction(id, "default", root.Window.window)
                            notificationHistoryPopup.close()
                        } else if (desktopEntry.length > 0 && root.controls
                            && typeof root.controls.activateNotificationApplication === "function") {
                            notificationHistoryLoader.awaitingNotificationActivation = true
                            root.controls.activateNotificationApplication(
                                desktopEntry, appName, appIcon, appIconIsFile)
                        }
                    }
                }
            }
        }
    }
    Popup {
        id: quickAppContextPopup
        objectName: "controlCenterQuickAppContextPopup"
        parent: root
        x: 0
        y: 0
        width: root.width
        height: root.height
        padding: 0
        modal: false
        focus: true
        background: null
        closePolicy: Popup.NoAutoClose
        enter: null
        exit: null
        contentItem: Item {
            width: root.width
            height: root.height
            PunchiPopupAppContext {
                id: quickAppContext
                objectName: "controlCenterQuickAppContext"
                anchors.fill: parent
                motionEnabled: !root.reducedMotion
                textShadow: false
                actions: root.quickAppContextService ? root.quickAppContextService.actions : []
                recentDocuments: root.quickAppContextService ? root.quickAppContextService.recentDocuments : null
                places: root.quickAppContextService ? root.quickAppContextService.places : null
                usesPlaces: !!(root.quickAppContextService && root.quickAppContextService.usesPlaces)
                canLaunchNewWindow: !!(root.quickAppContextService && root.quickAppContextService.canLaunchNewWindow)
                canPin: !!(root.quickAppContextService && root.quickAppContextService.canPin)
                pinned: !!(root.quickAppContextService && root.quickAppContextService.pinned)
                canEditApplication: !!(root.quickAppContextService && root.quickAppContextService.canEditApplication)
                canRemoveFromControlCenter: root.quickAppContextDesktopId.length > 0
                onClosed: root.closeQuickAppContext(true)
                onSecondaryClickOutside: root.closeQuickAppContext(true)
                onLaunchRequested: {
                    const desktopId = root.quickAppContextDesktopId
                    root.closePopups()
                    if (desktopId.length > 0) root.controlCenterQuickAppLaunchRequested(desktopId)
                }
                onActionRequested: function(actionId) {
                    const desktopId = root.quickAppContextDesktopId
                    root.closePopups()
                    if (desktopId.length > 0) root.controlCenterQuickAppActionRequested(desktopId, actionId)
                }
                onNewWindowRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.openNewWindow()
                    root.closePopups()
                }
                onPlaceRequested: function(resource) {
                    if (root.quickAppContextService) root.quickAppContextService.openPlace(resource)
                    root.closePopups()
                }
                onMorePlacesRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.showMorePlaces()
                }
                onPlacesGroupRequested: function(group) {
                    if (root.quickAppContextService) root.quickAppContextService.enterPlacesGroup(group)
                }
                onPlacesBackRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.leavePlacesGroup()
                }
                onRecentRequested: function(resource) {
                    if (root.quickAppContextService) root.quickAppContextService.openRecent(resource)
                    root.closePopups()
                }
                onForgetRecentRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.forgetRecent()
                }
                onPinRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.pin()
                    root.closeQuickAppContext(true)
                }
                onUnpinRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.unpin()
                    root.closeQuickAppContext(true)
                }
                onEditApplicationRequested: {
                    if (root.quickAppContextService) root.quickAppContextService.editApplication()
                    root.closePopups()
                }
                onRemoveFromControlCenterRequested: {
                    const desktopId = root.quickAppContextDesktopId
                    root.closeQuickAppContext(false)
                    if (desktopId.length > 0) root.controlCenterQuickAppRemoveRequested(desktopId)
                    if (root.controlsCard && typeof root.controlsCard.focusFirst === "function")
                        root.controlsCard.focusFirst()
                }
            }
        }
    }

    component PunchiPanelIndicatorButton: PunchiTopBarButton {
        id: indicator
        property bool isExpandableSlot: false
        pointerHovered: root.pointerOver(indicator)
        selectionActive: root.popupOpen
        tooltipAnchorFloorY: root.popupAnchorFloorY
        required property int index
        required property string modelData
        readonly property var entry: root.panelEntries.entries.find(
            item => item.id === indicator.modelData)
        readonly property int panelIndex: root.panelEntries.panelEntries.findIndex(
            item => item.id === indicator.modelData)
        readonly property bool isCriticalIndicator: root.criticalIndicatorIds.indexOf(modelData) >= 0
        objectName: (indicator.isExpandableSlot
            ? "panelExpandableIndicator-" : "panelIndicator-") + modelData
        visible: {
            if (indicator.isExpandableSlot)
                return root.trayRevealActive && root.expandableIndicatorIds.includes(modelData)
            if (indicator.isCriticalIndicator && (root.trayAutoHideEnabled || root.panelCanAutoHide))
                return true
            if (root.trayRevealActive)
                return root.fixedIndicatorIds.includes(modelData)
            if (modelData === "energy")
                return !!(entry && entry.available)
            return !!entry && panelIndex >= 0 && panelIndex < root.indicatorCapacity
        }
        transform: PunchiTrayItemReveal {
            id: indicatorReveal
            button: indicator
            group: indicator.isExpandableSlot && indicator.visible ? trayRevealGroup : null
        }
        opacity: indicatorReveal.progress
        enabled: !!entry && entry.enabled !== false && indicatorReveal.progress >= 0.85
        readonly property bool keyboardBadge: modelData === "keyboard"
            && !!(entry && entry.badge && entry.badge.length > 0)
        iconName: keyboardBadge ? "" : (entry ? entry.icon : "")
        fallbackIconName: modelData === "wifi" ? "network-wireless" : ""
        accessibleName: entry ? entry.text : ""
        text: keyboardBadge ? entry.badge : (entry ? entry.text : "")
        toolTipText: modelData === "energy" && root.powerControl
            ? root.powerControl.trayTooltip
            : entry && entry.status && entry.status.length > 0
                ? entry.text + " — " + entry.status : (entry ? entry.text : "")
        trailingPercent: modelData === "energy" && root.showBatteryPercentage
            && root.powerControl?.percentKnown && root.powerControl.chargeState !== "fullyCharged"
            ? root.powerControl.percent : -1
        showLabel: keyboardBadge
        iconSize: root.effectiveIconSize
        motionEnabled: !root.reducedMotion
        hasAccentColor: (modelData === "energy" && root.activePowerProfileTinted)
            || (modelData === "camera" && !!(root.controls && root.controls.camera
                && root.controls.camera.inUse))
            || (modelData === "printers" && !!(root.controls && root.controls.printers
                && (root.controls.printers.hasError || root.controls.printers.printing)))
            || (modelData === "keylocks" && !!(root.controls && root.controls.keyLocks
                && root.controls.keyLocks.capsLock))
        accentColor: modelData === "camera"
            ? Kirigami.Theme.negativeTextColor
            : (modelData === "printers"
                ? (root.controls && root.controls.printers && root.controls.printers.hasError
                    ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor)
                : (modelData === "keylocks"
                    ? Kirigami.Theme.highlightColor
                    : root.activePowerProfileColor))
        selected: entryPopup.openRequested && entryPopup.anchorItem === indicator
        Accessible.description: modelData === "energy" || modelData === "keyboard"
            ? indicator.toolTipText : ""
        onClicked: root.openEntry(modelData, indicator)
        onMiddleClicked: {
            if (modelData === "energy" && root.powerControl)
                root.powerControl.toggleManualInhibition()
            else if (modelData === "keyboard" && root.controls && root.controls.keyboardLayout)
                root.controls.keyboardLayout.switchToNextLayout()
            else if (modelData === "volume" && root.controls && root.controls.audio)
                root.controls.audio.toggleMute()
        }
        WheelHandler {
            enabled: indicator.modelData === "keyboard"
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                const kb = root.controls && root.controls.keyboardLayout
                    ? root.controls.keyboardLayout : null
                if (!kb) return
                if (event.angleDelta.y > 0) kb.switchToPreviousLayout()
                else if (event.angleDelta.y < 0) kb.switchToNextLayout()
            }
        }
        TapHandler {
            enabled: indicator.modelData === "energy"
            acceptedButtons: Qt.RightButton
            onTapped: root.openEntry("energyMenu", indicator)
        }
        Keys.onPressed: event => {
            if (indicator.modelData === "energy" && (event.key === Qt.Key_Menu
                || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier))) {
                root.openEntry("energyMenu", indicator)
                event.accepted = true
            }
        }
        PunchiTopBarPowerWheel {
            energy: indicator.modelData === "energy" ? root.powerControl : null
        }
        onVisibleChanged: {
            if (!visible && entryPopup.anchorItem === indicator && entryPopup.openRequested) {
                entryPopup.suppressFocusRestore = true
                entryPopup.close()
                if (root.windowActive) quickControlsButton.forceActiveFocus(Qt.PopupFocusReason)
            }
        }
    }
}
