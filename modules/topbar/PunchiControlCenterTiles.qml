// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiControlCenterItems.js" as LegacyItems
import "../../config/PunchiMotion.js" as PunchiMotion

ColumnLayout {
    id: root
    property var entries: []
    property var omittedEntries: ({})
    property var itemModes: ({})
    property bool showAll: false
    property bool screenCaptureAvailable: false
    property bool displayOsdAvailable: false
    property bool displayRelevant: false
    property var pinnedApps: []
    property var applicationCatalog: null
    property int maximumQuickApps: LegacyItems.maximumQuickApps
    readonly property bool canAddQuickApp: (root.pinnedApps ? root.pinnedApps.length : 0) < root.maximumQuickApps
    property int storageDeviceCount: 0
    property var dndControl: null
    property var desktopPeek: null
    property bool storageDrawerOpen: false
    property var energyControl: null
    property var airplaneControl: null
    property var networkControl: null
    property int currentPage: 0
    property bool reducedMotion: false
    property real wheelAccumulator: 0
    property int wheelAxis: 0
    property bool wheelUseAngle: true
    property int wheelDeviceType: 0
    signal entryRequested(string id, Item anchor)
    signal storageDrawerRequested()
    signal screenCaptureRequested(bool recording)
    signal displayOsdRequested()
    signal displaySettingsRequested()
    signal hotspotConfigRequested()
    signal quickAppPickerRequested(Item anchor)
    signal quickAppLaunchRequested(string desktopId)
    signal quickAppRemoveRequested(string desktopId)
    signal configureRequested()

    readonly property var builtInIds: ["dnd", "storage", "inhibit", "display", "screenshot", "record", "desktopPeek", "airplane", "hotspot"]
    readonly property var appTileIds: (root.pinnedApps || []).map(id => "app:" + id)
    readonly property var tileIds: root.builtInIds.concat(root.appTileIds)
    readonly property var visibleIds: root.tileIds.filter(id =>
        id.startsWith("app:") ? true
        : id === "screenshot" || id === "record" ? root.screenCaptureAvailable
        : id === "desktopPeek" && !root.desktopPeek?.available ? false
        : id === "airplane"
            ? !!(root.airplaneControl && root.airplaneControl.available)
                && LegacyItems.visible(root.itemModes, root.showAll, "airplane", true)
                && (LegacyItems.forced(root.itemModes, root.showAll, "airplane")
                    || LegacyItems.mode(root.itemModes, "wifi") !== "disabled"
                    || LegacyItems.mode(root.itemModes, "bluetooth") !== "disabled")
        : id === "hotspot"
            ? !!(root.networkControl && root.networkControl.hotspotSupported)
                && LegacyItems.visible(root.itemModes, root.showAll, "hotspot", true)
        : id === "display"
            ? root.displayOsdAvailable && !root.omittedEntries.display
                && LegacyItems.visible(root.itemModes, root.showAll, "display", root.displayRelevant)
        : id === "inhibit"
            ? !root.omittedEntries.inhibit
                && (LegacyItems.forced(root.itemModes, root.showAll, "energy")
                    || (LegacyItems.visible(root.itemModes, root.showAll, "energy", true)
                        && !!(root.energyControl && root.energyControl.manualInhibitionAvailable === true)))
        : (LegacyItems.forced(root.itemModes, root.showAll, id) || !root.omittedEntries[id])
            && LegacyItems.visible(root.itemModes, root.showAll, id, true))
    readonly property int visibleCount: root.visibleIds.length
    // Reference: four compact rectangles in one row. Derive their width from
    // the measured centre column so smaller layouts page whole tiles.
    readonly property int gap: Kirigami.Units.smallSpacing * 2
    readonly property int pageSize: Math.max(1, Math.min(4, Math.floor(
        (width + gap) / (Kirigami.Units.gridUnit * 4 + gap))))
    readonly property int pageCount: visibleCount > 0
        ? Math.ceil((visibleCount + (root.canAddQuickApp ? 1 : 0)) / pageSize) : 0
    readonly property int tileWidth: Math.max(0, Math.floor((width - gap * (pageSize - 1)) / pageSize))
    readonly property int tileHeight: Math.round(Kirigami.Units.gridUnit * 4.2)
    readonly property int tileIconSize: tileHeight >= Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing
        ? Kirigami.Units.iconSizes.large : Kirigami.Units.iconSizes.medium
    readonly property int emptySlotCount: root.canAddQuickApp
        ? Math.max(0, root.pageCount * root.pageSize - root.visibleCount) : 0

    objectName: "controlCenterTiles"
    Layout.minimumWidth: 0
    Layout.maximumWidth: Number.POSITIVE_INFINITY
    visible: visibleCount > 0
    spacing: Kirigami.Units.smallSpacing
    onPageCountChanged: {
        currentPage = Math.min(currentPage, Math.max(0, pageCount - 1))
        resetWheelState()
    }
    onCurrentPageChanged: resetWheelState()
    onVisibleChanged: if (!visible) resetWheelState()

    function resetWheelState(): void {
        root.wheelAccumulator = 0
        root.wheelAxis = 0
    }

    function handleWheelEvent(handlerAxis: int, event): bool {
        if (root.pageCount <= 1) return false
        const hasAngle = event.angleDelta.x !== 0 || event.angleDelta.y !== 0
        const hasPixel = event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0
        if (!hasAngle && !hasPixel) return false

        const useAngle = hasAngle
        const dx = useAngle ? event.angleDelta.x : event.pixelDelta.x
        const dy = useAngle ? event.angleDelta.y : event.pixelDelta.y
        const dominantAxis = Math.abs(dx) > Math.abs(dy) ? 1 : 2
        if (dominantAxis !== handlerAxis) return false

        const rawDelta = dominantAxis === 1 ? dx : dy
        if (rawDelta === 0) return false

        const deviceType = event.device ? event.device.type : 0
        if (root.wheelAxis !== dominantAxis
            || root.wheelUseAngle !== useAngle
            || root.wheelDeviceType !== deviceType
            || (root.wheelAccumulator !== 0 && ((rawDelta > 0) !== (root.wheelAccumulator > 0)))) {
            root.wheelAccumulator = 0
        }
        root.wheelAxis = dominantAxis
        root.wheelUseAngle = useAngle
        root.wheelDeviceType = deviceType

        const threshold = useAngle ? 120 : 40
        root.wheelAccumulator += rawDelta
        if (Math.abs(root.wheelAccumulator) >= threshold) {
            const step = root.wheelAccumulator < 0 ? 1 : -1
            root.wheelAccumulator = 0
            root.stepPage(step)
        }
        return true
    }

    function stepPage(delta: int): bool {
        if (root.pageCount <= 1 || delta === 0) return false
        const next = Math.max(0, Math.min(root.pageCount - 1, root.currentPage + delta))
        if (next === root.currentPage) return false
        root.currentPage = next
        return true
    }

    function colorfulGlyph(id: string, dndActive: bool, inhibitActive: bool, airplaneActive: bool): string {
        switch (id) {
        case "dnd":
            return dndActive ? "notifications-disabled-symbolic" : "notifications-symbolic"
        case "storage":
            return "device-notifier-symbolic"
        case "inhibit":
            return inhibitActive ? "system-suspend-inhibited-symbolic" : "system-suspend-uninhibited-symbolic"
        case "display":
            return "preferences-desktop-display-randr-symbolic"
        case "screenshot":
            return "camera-photo-symbolic"
        case "record":
            return "media-record-symbolic"
        case "desktopPeek":
            return "user-desktop-symbolic"
        case "airplane":
            return airplaneActive ? "network-flightmode-on-symbolic" : "network-flightmode-off-symbolic"
        case "hotspot":
            return "network-wireless-hotspot-symbolic"
        default:
            return ""
        }
    }

    function focusTileById(id: string): bool {
        const position = root.visibleIds.indexOf(id)
        if (position < 0) return false
        const tile = tiles.itemAt(root.tileIds.indexOf(id))
        if (!tile || !tile.enabled) return false
        root.currentPage = Math.floor(position / root.pageSize)
        tile.forceActiveFocus(Qt.PopupFocusReason)
        return true
    }

    function focusTile(start: int, step: int): bool {
        for (let index = start; index >= 0 && index < root.visibleCount; index += step) {
            const tile = tiles.itemAt(root.tileIds.indexOf(root.visibleIds[index]))
            if (!tile || !tile.enabled) continue
            root.currentPage = Math.floor(index / root.pageSize)
            tile.forceActiveFocus(step > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
            return true
        }
        return false
    }

    function focusFirst(): bool {
        return root.visible && root.focusTile(root.currentPage * root.pageSize, 1)
    }

    Item {
        id: viewport
        objectName: "controlCenterTileViewport"
        Layout.fillWidth: true
        implicitHeight: root.tileHeight
        clip: true

        readonly property real pageStride: viewport.width + root.gap
        property real visualPage: root.currentPage
        readonly property bool animatingPage: !root.reducedMotion
            && Math.abs(visualPage - root.currentPage) > 0.001

        // Use the shell's shared elastic expansion profile so wheel/dot page
        // switches rebound gently without leaving clipped tiles focusable once settled.
        Behavior on visualPage {
            enabled: !root.reducedMotion && root.visible && viewport.width > 0
            NumberAnimation {
                duration: Kirigami.Units.longDuration * 1.6
                easing.type: PunchiMotion.referenceOutElastic
                easing.amplitude: PunchiMotion.expansionElasticAmplitude
                easing.period: PunchiMotion.expansionElasticPeriod
            }
        }

        WheelHandler {
            id: wheelPaging
            objectName: "controlCenterTileWheel"
            orientation: Qt.Vertical
            enabled: root.pageCount > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                event.accepted = root.handleWheelEvent(2, event)
            }
        }

        WheelHandler {
            id: wheelPagingHorizontal
            objectName: "controlCenterTileWheelHorizontal"
            orientation: Qt.Horizontal
            enabled: root.pageCount > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                event.accepted = root.handleWheelEvent(1, event)
            }
        }

        Repeater {
            id: tiles
            model: root.tileIds
            delegate: Button {
                id: tile
                required property string modelData
                readonly property int position: root.visibleIds.indexOf(modelData)
                readonly property int pageIndex: position >= 0 ? Math.floor(position / root.pageSize) : -1
                readonly property int columnIndex: position >= 0 ? position % root.pageSize : 0
                readonly property var entry: root.entries.find(item => item.id === tile.modelData)
                readonly property bool capture: modelData === "screenshot" || modelData === "record"
                readonly property bool isDnd: modelData === "dnd"
                readonly property bool isStorage: modelData === "storage"
                readonly property bool isInhibit: modelData === "inhibit"
                readonly property bool isDisplay: modelData === "display"
                readonly property bool isDesktopPeek: modelData === "desktopPeek"
                readonly property bool isAirplane: modelData === "airplane"
                readonly property bool isHotspot: modelData === "hotspot"
                readonly property bool isApp: modelData.startsWith("app:")
                readonly property string desktopId: tile.isApp ? modelData.slice(4) : ""
                readonly property var appEntry: {
                    if (!tile.isApp || !root.applicationCatalog) return null
                    const revision = root.applicationCatalog.revision
                    void(revision)
                    if (typeof root.applicationCatalog.applicationByDesktopId !== "function")
                        return null
                    const entry = root.applicationCatalog.applicationByDesktopId(tile.desktopId)
                    return entry && Object.keys(entry).length > 0 ? entry : null
                }
                readonly property bool dndActive: tile.isDnd && root.dndControl?.active === true
                readonly property bool dndManualActive: tile.isDnd && root.dndControl?.manualActive === true
                readonly property string dndOwnerState: !tile.isDnd || !root.dndControl ? "unknown"
                    : (typeof root.dndControl.ownerState === "string"
                        ? root.dndControl.ownerState
                        : (root.dndControl.available ? "present" : "unknown"))
                readonly property bool dndAbsenceConfirmed: tile.isDnd && root.dndControl !== null
                    && tile.dndOwnerState === "absent" && root.dndControl.absenceSettled === true
                readonly property bool dndOwnerPresent: tile.dndOwnerState === "present"
                readonly property string dndEffectiveState: !tile.isDnd || !root.dndControl ? "unknown"
                    : (typeof root.dndControl.effectiveState === "string"
                        ? root.dndControl.effectiveState
                        : (tile.dndActive ? "on" : "off"))
                readonly property bool dndCrossed: tile.dndManualActive || tile.dndEffectiveState === "on"
                readonly property string dndStatusMessage: {
                    if (!tile.isDnd || !root.dndControl) return ""
                    if (tile.dndAbsenceConfirmed)
                        return qsTr("%1\n%2")
                            .arg(qsTr("Notification service unavailable"))
                            .arg(qsTr("No active server was detected. Check the Plasma Notifications widget or start your preferred notification service."))
                    if (tile.dndEffectiveState === "checking")
                        return qsTr("Checking Do Not Disturb status…")
                    if (!tile.dndManualActive && tile.dndEffectiveState === "off")
                        return qsTr("Do Not Disturb is off.")
                    if (tile.dndManualActive && tile.dndEffectiveState === "on")
                        return qsTr("Do Not Disturb is on.")
                    if (!tile.dndManualActive && tile.dndEffectiveState === "on")
                        return qsTr("Notifications are still muted.")
                    if (tile.dndManualActive && tile.dndEffectiveState === "off")
                        return qsTr("Preference saved. The server reports that Do Not Disturb is off.")
                    if (tile.dndOwnerPresent)
                        return tile.dndManualActive
                            ? qsTr("Preference saved. Check notification settings to verify Do Not Disturb.")
                            : qsTr("This server cannot confirm Do Not Disturb. Check your notification settings.")
                    return qsTr("Notification status is unknown. Check again later.")
                }
                readonly property string statusMarkIcon: (!tile.isDnd || !root.dndControl) ? ""
                    : tile.dndAbsenceConfirmed ? "dialog-warning-symbolic"
                    : tile.dndEffectiveState === "checking" ? "clock-symbolic"
                    : tile.dndEffectiveState === "unknown" ? "help-contextual-symbolic"
                    : (!tile.dndManualActive && tile.dndEffectiveState === "on") ? "dialog-information-symbolic"
                    : ""
                readonly property string statusMarkFallback:
                    tile.statusMarkIcon === "dialog-warning-symbolic" ? "dialog-warning"
                    : tile.statusMarkIcon === "dialog-information-symbolic" ? "dialog-information" : ""
                readonly property bool inhibitActive: tile.isInhibit
                    && !!(root.energyControl && root.energyControl.manuallyInhibited === true)
                readonly property bool airplaneActive: tile.isAirplane
                    && !!(root.airplaneControl && root.airplaneControl.active === true)
                readonly property bool hotspotActive: tile.isHotspot
                    && !!(root.networkControl && root.networkControl.hotspotActive === true)
                readonly property bool accentActive: tile.isDnd
                    ? (tile.dndManualActive && tile.dndEffectiveState === "on")
                    : tile.tileActive
                readonly property color accentColor: Kirigami.Theme.highlightColor
                readonly property bool dndInteractive: !tile.isDnd
                    || !root.dndControl || root.dndControl.canToggle === true
                readonly property bool inhibitInteractive: !tile.isInhibit
                    || !!(root.energyControl && root.energyControl.manualInhibitionAvailable === true
                        && root.energyControl.inhibitionPending !== true)
                readonly property bool airplaneInteractive: !tile.isAirplane
                    || !!(root.airplaneControl && root.airplaneControl.actionEnabled === true)
                readonly property bool hotspotInteractive: !tile.isHotspot
                    || !!(root.networkControl && root.networkControl.hotspotSupported === true
                        && root.networkControl.hotspotBusy !== true)
                readonly property int deviceCount: tile.isStorage ? root.storageDeviceCount : 0
                readonly property bool hasDevices: tile.isStorage && tile.deviceCount > 0
                readonly property bool tileActive: tile.dndActive
                    || tile.inhibitActive
                    || tile.airplaneActive
                    || tile.hotspotActive
                    || (tile.isDesktopPeek && !!root.desktopPeek?.showingDesktop)
                    || (tile.isStorage && root.storageDrawerOpen)
                readonly property string label: tile.isApp
                    ? ((tile.appEntry && tile.appEntry.name && tile.appEntry.name.length > 0)
                        ? tile.appEntry.name : tile.desktopId)
                    : modelData === "display" ? qsTr("Display Configuration")
                    : modelData === "screenshot" ? qsTr("Screenshot")
                    : modelData === "record" ? qsTr("Record Screen")
                    : tile.isAirplane ? qsTr("Airplane Mode")
                    : tile.isHotspot ? qsTr("Wi-Fi Hotspot")
                    : tile.isDnd ? qsTr("Do Not Disturb")
                    : tile.isStorage ? qsTr("Storage")
                    : tile.isInhibit ? qsTr("Block sleep and screen locking")
                    : tile.isDesktopPeek && tile.tileActive ? qsTr("Stop Peeking at Desktop")
                    : entry ? entry.text : ""
                readonly property string tooltipLabel: tile.isStorage && tile.deviceCount > 0
                    ? qsTr("Storage · %n device(s)", "", tile.deviceCount)
                    : tile.isAirplane && root.airplaneControl
                        ? root.airplaneControl.statusText
                    : tile.isHotspot && root.networkControl
                        ? (tile.hotspotActive
                            ? qsTr("Wi-Fi Hotspot · %1").arg(root.networkControl.hotspotSsid)
                            : root.networkControl.hotspotHasSavedConnection
                                ? qsTr("Start Wi-Fi Hotspot · Right-click to configure")
                                : qsTr("Configure Wi-Fi Hotspot"))
                    : tile.isDnd && root.dndControl
                        ? tile.dndStatusMessage
                    : tile.label
                readonly property string glyph: tile.isApp
                    ? ((tile.appEntry && tile.appEntry.appIconName && tile.appEntry.appIconName.length > 0)
                        ? tile.appEntry.appIconName
                        : ((tile.appEntry && tile.appEntry.iconName && tile.appEntry.iconName.length > 0)
                            ? tile.appEntry.iconName : "application-x-executable"))
                    : root.colorfulGlyph(modelData, dndCrossed, inhibitActive, airplaneActive)

                objectName: "controlCenterTile-" + (tile.isApp ? "app-" + tile.desktopId : modelData)
                PunchiPointerCursor {}
                visible: position >= 0 && (pageIndex === root.currentPage || viewport.animatingPage)
                activeFocusOnTab: activeFocus || (visible && pageIndex === root.currentPage)
                enabled: (!entry || entry.enabled !== false) && tile.dndInteractive && tile.inhibitInteractive
                    && tile.airplaneInteractive && tile.hotspotInteractive
                    && (!tile.isDesktopPeek || !root.desktopPeek?.pending)
                x: pageIndex >= 0
                    ? columnIndex * (root.tileWidth + root.gap)
                        + (pageIndex - viewport.visualPage) * viewport.pageStride
                    : 0
                y: 0
                width: root.tileWidth
                height: root.tileHeight
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                leftPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                rightPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                hoverEnabled: true
                Accessible.name: label
                Accessible.checkable: tile.isDnd || tile.isInhibit || tile.isStorage || tile.isDesktopPeek
                    || tile.isAirplane || tile.isHotspot
                Accessible.checked: tile.isDnd ? tile.dndManualActive : tile.tileActive
                Accessible.description: tile.isApp
                    ? qsTr("Quick launch app · Right-click or press Menu to remove")
                    : tile.isDisplay
                        ? qsTr("Open display mode selector · Right-click for Display Configuration")
                    : tile.isHotspot
                        ? qsTr("Toggle Wi-Fi Hotspot · Right-click or press Menu to configure")
                    : tile.isAirplane
                        ? qsTr("Disable or restore Wi-Fi and Bluetooth radios")
                    : tile.isStorage
                    ? (deviceCount > 0 ? qsTr("Removable storage · %n device(s)", "", deviceCount)
                        : qsTr("Removable storage"))
                    : tile.isInhibit
                        ? (tile.inhibitActive ? qsTr("Sleep and screen locking blocked")
                            : qsTr("Sleep and screen locking allowed"))
                    : tile.isDnd ? tile.dndStatusMessage : ""
                PunchiBalloonTooltip {
                    objectName: "controlCenterTileTooltip"
                    targetItem: tile
                    text: tile.tooltipLabel
                    visible: (tile.hovered || (tile.isDnd && tile.visualFocus))
                        && !tile.pressed && !viewport.animatingPage && tile.tooltipLabel.length > 0
                }
                TapHandler {
                    enabled: tile.isDnd || tile.isDisplay || tile.isApp || tile.isHotspot
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        if (tile.isDnd) root.entryRequested("dnd", tile)
                        else if (tile.isDisplay) root.displaySettingsRequested()
                        else if (tile.isHotspot) root.hotspotConfigRequested()
                        else if (tile.isApp) root.quickAppRemoveRequested(tile.desktopId)
                    }
                }
                Keys.onLeftPressed: event => { event.accepted = root.focusTile(position - 1, -1) }
                Keys.onRightPressed: event => { event.accepted = root.focusTile(position + 1, 1) }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Home) event.accepted = root.focusTile(0, 1)
                    else if (event.key === Qt.Key_End) event.accepted = root.focusTile(root.visibleCount - 1, -1)
                    else if ((tile.isDnd || tile.isDisplay || tile.isApp || tile.isHotspot)
                        && (event.key === Qt.Key_Menu
                            || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier))) {
                        if (tile.isDnd) root.entryRequested("dnd", tile)
                        else if (tile.isDisplay) root.displaySettingsRequested()
                        else if (tile.isHotspot) root.hotspotConfigRequested()
                        else if (tile.isApp) root.quickAppRemoveRequested(tile.desktopId)
                        event.accepted = true
                    }
                }
                onClicked: {
                    if (tile.isApp) {
                        root.quickAppLaunchRequested(tile.desktopId)
                    } else if (tile.isDisplay) {
                        root.displayOsdRequested()
                    } else if (tile.isAirplane) {
                        if (root.airplaneControl)
                            root.airplaneControl.toggle()
                    } else if (tile.isHotspot) {
                        if (root.networkControl) {
                            if (root.networkControl.hotspotActive)
                                root.networkControl.stopHotspot()
                            else if (root.networkControl.hotspotHasSavedConnection
                                    && root.networkControl.hotspotActionEnabled)
                                root.networkControl.toggleHotspot()
                            else
                                root.hotspotConfigRequested()
                        }
                    } else if (capture) {
                        root.screenCaptureRequested(modelData === "record")
                    } else if (tile.isDnd) {
                        if (root.dndControl && root.dndControl.canToggle)
                            root.dndControl.setManualEnabled(!root.dndControl.manualActive)
                    } else if (tile.isInhibit) {
                        if (root.energyControl && root.energyControl.manualInhibitionAvailable)
                            root.energyControl.setManualInhibition(!root.energyControl.manuallyInhibited)
                    } else if (tile.isStorage) {
                        root.storageDrawerRequested()
                    } else {
                        root.entryRequested(modelData, tile)
                    }
                }

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.tint(Kirigami.Theme.backgroundColor,
                        Qt.alpha(tile.accentActive ? tile.accentColor : Kirigami.Theme.textColor,
                            tile.down ? 0.20 : tile.accentActive ? 0.17 : tile.hovered ? 0.12
                            : (tile.hasDevices ? 0.08 : 0.06)))
                    border.width: 1
                    border.color: tile.visualFocus ? Kirigami.Theme.focusColor
                        : Qt.alpha(tile.accentActive ? tile.accentColor
                            : (tile.hasDevices ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor),
                            tile.accentActive ? 0.55 : (tile.hasDevices ? 0.28 : 0.12))
                }
                contentItem: Item {
                    Kirigami.Icon {
                        objectName: "controlCenterTileIcon"
                        anchors.centerIn: parent
                        width: root.tileIconSize
                        height: root.tileIconSize
                        smooth: true
                        source: tile.glyph
                        isMask: !tile.isApp
                        color: tile.accentActive ? tile.accentColor : Kirigami.Theme.textColor
                        opacity: tile.enabled ? 1.0 : 0.45
                        Accessible.ignored: true
                    }
                    Kirigami.Icon {
                        objectName: "controlCenterTileStatusMark"
                        visible: tile.statusMarkIcon.length > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 2))
                        anchors.rightMargin: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 2))
                        width: Kirigami.Units.iconSizes.small
                        height: Kirigami.Units.iconSizes.small
                        smooth: true
                        source: tile.statusMarkIcon
                        fallback: tile.statusMarkFallback
                        isMask: true
                        color: tile.dndAbsenceConfirmed
                            ? Kirigami.Theme.negativeTextColor
                            : Kirigami.Theme.textColor
                        opacity: tile.enabled ? (tile.dndAbsenceConfirmed ? 1.0 : 0.85) : 0.45
                        Accessible.ignored: true
                    }
                    MouseArea {
                        objectName: "controlCenterTileStatusMarkAction"
                        z: 3
                        visible: tile.dndAbsenceConfirmed
                        enabled: tile.dndAbsenceConfirmed
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
                        height: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton
                        preventStealing: true
                        onClicked: function(mouse) {
                            mouse.accepted = true
                            root.entryRequested("dnd", tile)
                        }
                    }
                    Rectangle {
                        objectName: "controlCenterTileBadge"
                        visible: tile.deviceCount > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        implicitWidth: Math.max(height, countLabel.implicitWidth + Kirigami.Units.smallSpacing)
                        implicitHeight: Kirigami.Units.iconSizes.small
                        radius: height / 2
                        color: Kirigami.Theme.highlightColor
                        Label {
                            id: countLabel
                            anchors.centerIn: parent
                            text: tile.deviceCount > 99 ? qsTr("99+") : String(tile.deviceCount)
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.highlightedTextColor
                            Accessible.ignored: true
                        }
                    }
                }
            }
        }

        Repeater {
            id: placeholderTiles
            model: root.emptySlotCount
            delegate: Button {
                id: addTile
                required property int index
                readonly property int slotIndex: root.visibleCount + index
                readonly property int pageIndex: Math.floor(slotIndex / root.pageSize)
                readonly property int columnIndex: slotIndex % root.pageSize

                objectName: "controlCenterTileAdd-" + index
                PunchiPointerCursor {}
                visible: pageIndex === root.currentPage || viewport.animatingPage
                activeFocusOnTab: activeFocus || (visible && pageIndex === root.currentPage)
                x: columnIndex * (root.tileWidth + root.gap)
                    + (pageIndex - viewport.visualPage) * viewport.pageStride
                y: 0
                width: root.tileWidth
                height: root.tileHeight
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                leftPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                rightPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
                hoverEnabled: true
                Accessible.name: qsTr("Add")
                PunchiBalloonTooltip {
                    objectName: "controlCenterTileAddTooltip"
                    targetItem: addTile
                    text: qsTr("Add")
                    visible: addTile.hovered && !addTile.pressed && !viewport.animatingPage
                }
                onClicked: root.quickAppPickerRequested(addTile)

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.tint(Kirigami.Theme.backgroundColor,
                        Qt.alpha(Kirigami.Theme.textColor, addTile.down ? 0.14 : addTile.hovered ? 0.09 : 0.03))
                    border.width: 1
                    border.color: addTile.visualFocus ? Kirigami.Theme.focusColor
                        : Qt.alpha(Kirigami.Theme.textColor, addTile.hovered ? 0.24 : 0.10)
                }
                contentItem: Item {
                    Kirigami.Icon {
                        objectName: "controlCenterTileAddIcon"
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.medium
                        height: Kirigami.Units.iconSizes.medium
                        smooth: true
                        source: "list-add"
                        isMask: true
                        color: Kirigami.Theme.textColor
                        opacity: 0.72
                        Accessible.ignored: true
                    }
                }
            }
        }
    }

    RowLayout {
        objectName: "controlCenterTilePages"
        Layout.alignment: Qt.AlignHCenter
        visible: root.pageCount > 1
        spacing: 0
        Repeater {
            model: root.pageCount > 1 ? root.pageCount : 0
            delegate: Button {
                id: page
                required property int index
                readonly property bool selected: index === root.currentPage
                objectName: "controlCenterTilePage-" + index
                PunchiPointerCursor {}
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.25
                Layout.preferredHeight: Kirigami.Units.gridUnit
                flat: true
                padding: 0
                Accessible.name: qsTr("Page %1 of %2").arg(index + 1).arg(root.pageCount)
                Accessible.selected: selected
                onClicked: root.currentPage = index
                contentItem: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: page.selected ? Kirigami.Units.smallSpacing * 4 : height
                        height: Kirigami.Units.smallSpacing
                        radius: height / 2
                        color: page.selected ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.36)
                    }
                }
            }
        }
    }
}
