// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config"
import "../../modules/settings"

TestCase {
    id: test
    name: "PanelEntriesSelector"
    visible: true
    width: 900
    height: 800
    when: windowShown

    Component {
        id: settingsComponent
        PunchiShellSettings {}
    }

    Component {
        id: trayCardComponent
        PunchiSystemTraySettingsCard {}
    }

    Component {
        id: controlCenterCardComponent
        PunchiControlCenterSettingsCard {}
    }

    Component {
        id: defaultSelectorComponent
        PunchiSettingsSegmentedSelector {
            options: ["Auto", "Show"]
        }
    }

    function findByObjectName(item, name) {
        if (!item) return null
        if (item.objectName === name) return item
        const kids = item.children || []
        for (let i = 0; i < kids.length; ++i) {
            const match = findByObjectName(kids[i], name)
            if (match) return match
        }
        return null
    }

    function test_segmentedRowsKeyboardAndShowAllNotice(): void {
        const settings = createTemporaryObject(settingsComponent, test)
        const card = createTemporaryObject(trayCardComponent, test, { settings: settings, width: 760 })
        verify(waitForRendering(card))

        const ids = ["wifi", "bluetooth", "brightness", "volume", "media", "storage",
            "clipboard", "keyboard", "keylocks", "kdeconnect", "vault", "camera", "printers", "notifications", "desktopPeek"]
        let refIconX = null
        let refIconW = null
        let refIconH = null
        let refLabelX = null
        for (const id of ids) {
            const group = findByObjectName(card, "controlCenterMode-" + id)
            verify(group !== null)
            const iconSlot = findByObjectName(card, "controlCenterMode-" + id + "-icon")
            verify(iconSlot !== null && iconSlot.visible)
            compare(iconSlot.Accessible.ignored, true)
            const row = group.parent.parent
            compare(row.iconIsMask, true)
            compare(row.reserveIconSlot, true)
            const label = findByObjectName(row, "settingsRowLabel")
            verify(label !== null && label.visible)
            const ix = iconSlot.mapToItem(card, 0, 0).x
            const lx = label.mapToItem(card, 0, 0).x
            if (refIconX === null) {
                refIconX = ix
                refIconW = iconSlot.width
                refIconH = iconSlot.height
                refLabelX = lx
            } else {
                compare(ix, refIconX)
                compare(iconSlot.width, refIconW)
                compare(iconSlot.height, refIconH)
                compare(lx, refLabelX)
            }
            const opt0 = findByObjectName(card, "controlCenterMode-" + id + "-option-0")
            const opt1 = findByObjectName(card, "controlCenterMode-" + id + "-option-1")
            const opt2 = findByObjectName(card, "controlCenterMode-" + id + "-option-2")
            verify(opt0 !== null && opt1 !== null && opt2 !== null)
            verify(opt0.checked)
            compare(opt0.Accessible.role, Accessible.RadioButton)
        }

        // Default segmented row keeps full-color icon behavior for third-party tray apps.
        const defaultSelector = createTemporaryObject(defaultSelectorComponent, test)
        verify(defaultSelector !== null)
        compare(defaultSelector.iconIsMask, false)
        compare(defaultSelector.reserveIconSlot, false)

        compare(findByObjectName(card, "controlCenterMode-energy"), null)
        compare(findByObjectName(card, "controlCenterMode-dnd"), null)

        // Tab stops once per row (at the currently selected option); Right arrow moves within the row.
        const wifiOpt0 = findByObjectName(card, "controlCenterMode-wifi-option-0")
        const btOpt0 = findByObjectName(card, "controlCenterMode-bluetooth-option-0")
        wifiOpt0.forceActiveFocus(Qt.TabFocusReason)
        verify(wifiOpt0.activeFocus)
        keyClick(Qt.Key_Tab)
        verify(btOpt0.activeFocus)

        // Keyboard navigation: Right arrow moves within the group and Space selects while keeping focus.
        const storageOpt0 = findByObjectName(card, "controlCenterMode-storage-option-0")
        const storageOpt1 = findByObjectName(card, "controlCenterMode-storage-option-1")
        storageOpt0.forceActiveFocus(Qt.TabFocusReason)
        verify(storageOpt0.activeFocus)
        keyClick(Qt.Key_Right)
        verify(storageOpt1.activeFocus)
        keyClick(Qt.Key_Space)
        compare(settings.panelItemModes.storage, "shown")
        verify(storageOpt1.checked)
        verify(storageOpt1.activeFocus)

        // Show all shows approved notice while preserving editable per-entry modes.
        const notice = findByObjectName(card, "controlCenterShowAllNotice")
        verify(!notice.visible)
        const showAll = findByObjectName(card, "controlCenterShowAll")
        mouseClick(showAll)
        verify(settings.panelShowAll)
        verify(notice.visible)

        const storageOpt2 = findByObjectName(card, "controlCenterMode-storage-option-2")
        mouseClick(storageOpt2)
        compare(settings.panelItemModes.storage, "hidden")

        mouseClick(showAll)
        verify(!settings.panelShowAll)
        verify(!notice.visible)
        compare(settings.panelItemModes.storage, "hidden")
        verify(storageOpt2.checked)
    }

    function test_narrowWidthStacksSegmentedRowAndDesignPreviewSwitches(): void {
        const settings = createTemporaryObject(settingsComponent, test)
        const ccCard = createTemporaryObject(controlCenterCardComponent, test, { settings: settings, width: 760 })
        verify(waitForRendering(ccCard))

        const controlsPane = findByObjectName(ccCard, "designPreviewControlsPane")
        const mediaPane = findByObjectName(ccCard, "designPreviewMediaPane")
        const notificationsPane = findByObjectName(ccCard, "designPreviewNotificationsPane")
        const preview = findByObjectName(ccCard, "controlCenterLayoutPreview")
        const surface = findByObjectName(ccCard, "controlCenterPreviewSurface")
        verify(controlsPane !== null && mediaPane !== null && notificationsPane !== null
            && preview !== null && surface !== null)
        compare(preview.Accessible.name, "Compact design preview")
        verify(mediaPane.visible)
        verify(!notificationsPane.visible)
        verify(mediaPane.y >= controlsPane.y + controlsPane.height)
        // Compact preview stays naturally proportioned and centered rather than stretching across wide settings panes.
        verify(surface.width < preview.width)
        const compactSurfaceWidth = surface.width

        settings.controlCenterLayout = "split"
        verify(waitForRendering(ccCard))
        compare(preview.Accessible.name, "Notifications design preview")
        verify(!mediaPane.visible)
        verify(notificationsPane.visible)
        verify(notificationsPane.y >= controlsPane.y + controlsPane.height)
        compare(surface.width, compactSurfaceWidth)
        verify(surface.width <= preview.width)

        ccCard.width = 340
        verify(waitForRendering(ccCard))
        verify(!preview.effectiveSplit)
        compare(preview.Accessible.name, "Notifications design preview")
        verify(notificationsPane.y >= controlsPane.y + controlsPane.height)
        verify(surface.width <= preview.width)

        const trayCard = createTemporaryObject(trayCardComponent, test, { settings: settings, width: 760 })
        verify(waitForRendering(trayCard))
        const storageGroup = findByObjectName(trayCard, "controlCenterMode-storage")
        const row = storageGroup.parent.parent
        verify(!row.stacked)

        trayCard.width = 340
        verify(waitForRendering(trayCard))
        verify(row.stacked)
        verify(storageGroup.width <= trayCard.width)
    }
}
