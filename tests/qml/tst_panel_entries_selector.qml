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
        id: cardComponent
        PunchiControlCenterSettingsCard {}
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
        const card = createTemporaryObject(cardComponent, test, { settings: settings, width: 760 })
        verify(waitForRendering(card))

        const ids = ["wifi", "bluetooth", "brightness", "volume", "media", "storage", "clipboard", "notifications", "desktopPeek"]
        for (const id of ids) {
            const group = findByObjectName(card, "controlCenterMode-" + id)
            verify(group !== null)
            const opt0 = findByObjectName(card, "controlCenterMode-" + id + "-option-0")
            const opt1 = findByObjectName(card, "controlCenterMode-" + id + "-option-1")
            const opt2 = findByObjectName(card, "controlCenterMode-" + id + "-option-2")
            verify(opt0 !== null && opt1 !== null && opt2 !== null)
            verify(opt0.checked)
            compare(opt0.Accessible.role, Accessible.RadioButton)
        }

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
        const card = createTemporaryObject(cardComponent, test, { settings: settings, width: 760 })
        verify(waitForRendering(card))

        const controlsPane = findByObjectName(card, "designPreviewControlsPane")
        const mediaPane = findByObjectName(card, "designPreviewMediaPane")
        const preview = findByObjectName(card, "controlCenterLayoutPreview")
        const surface = findByObjectName(card, "controlCenterPreviewSurface")
        verify(controlsPane !== null && mediaPane !== null && preview !== null && surface !== null)
        compare(preview.Accessible.name, "Compact design preview")
        verify(mediaPane.y >= controlsPane.y + controlsPane.height)
        // Compact preview stays naturally proportioned and centered rather than stretching across wide settings panes.
        verify(surface.width < preview.width)
        const compactSurfaceWidth = surface.width

        settings.controlCenterLayout = "split"
        verify(waitForRendering(card))
        compare(preview.Accessible.name, "Split design preview")
        verify(mediaPane.x >= controlsPane.x + controlsPane.width)
        verify(surface.width > compactSurfaceWidth)
        verify(surface.width <= preview.width)

        const storageGroup = findByObjectName(card, "controlCenterMode-storage")
        const row = storageGroup.parent.parent
        verify(!row.stacked)

        card.width = 340
        verify(waitForRendering(card))
        verify(row.stacked)
        verify(storageGroup.width <= card.width)
        verify(!preview.effectiveSplit)
        compare(preview.Accessible.name, "Split design preview (stacked in narrow space)")
        verify(mediaPane.y >= controlsPane.y + controlsPane.height)
        verify(surface.width <= preview.width)
    }
}
