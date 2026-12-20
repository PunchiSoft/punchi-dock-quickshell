// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiPanelItems.js" as Items
import "../../config"

TestCase {
    name: "PanelItems"
    Component { id: fixture; PunchiShellSettings {} }
    function test_placementDoesNotMeanFeatureExclusion() {
        verify(Items.inPanel({wifi: "shown"}, false, "wifi", false))
        verify(!Items.inPanel({wifi: "hidden"}, false, "wifi", true))
        verify(!Items.inPanel({}, false, "wifi", false))
        verify(Items.inPanel({}, false, "wifi", true))
        verify(Items.inPanel({wifi: "hidden"}, true, "wifi", false))
        verify(!Items.valid({wifi: "disabled"}))
        verify(Items.valid({notifications: "shown"}))
        verify(Items.valid({keyboard: "shown"}))
        verify(Items.inPanel({keyboard: "shown"}, false, "keyboard", false))
        verify(!Items.inPanel({keyboard: "hidden"}, false, "keyboard", true))
        verify(Items.valid({kdeconnect: "shown"}))
        verify(Items.inPanel({kdeconnect: "shown"}, false, "kdeconnect", false))
        verify(!Items.inPanel({kdeconnect: "hidden"}, false, "kdeconnect", true))
        verify(Items.valid({vault: "shown"}))
        verify(Items.inPanel({vault: "shown"}, false, "vault", false))
        verify(!Items.inPanel({vault: "hidden"}, false, "vault", true))
        verify(Items.valid({camera: "shown"}))
        verify(Items.inPanel({camera: "shown"}, false, "camera", false))
        verify(!Items.inPanel({camera: "hidden"}, false, "camera", true))
        verify(Items.valid({printers: "shown"}))
        verify(Items.inPanel({printers: "shown"}, false, "printers", false))
        verify(!Items.inPanel({printers: "hidden"}, false, "printers", true))
        verify(Items.valid({keylocks: "shown"}))
        verify(Items.inPanel({keylocks: "shown"}, false, "keylocks", false))
        verify(!Items.inPanel({keylocks: "hidden"}, false, "keylocks", true))
        verify(Items.valid({dnd: "shown", wifi: "hidden"}))
        verify(!Items.inPanel({dnd: "shown"}, true, "dnd", true))
    }
    function test_legacyMigrationAndSnapshot() {
        const settings = createTemporaryObject(fixture, this)
        verify(settings.restore({version: 22, controlCenterItemModes: {wifi: "shown", dnd: "disabled"},
            controlCenterShowAll: true}))
        compare(settings.panelItemModes.wifi, "shown")
        compare(settings.panelItemModes.dnd, "hidden")
        compare(settings.panelShowAll, true)
        const restored = createTemporaryObject(fixture, this)
        verify(restored.restore(settings.snapshot()))
        compare(restored.panelItemModes.dnd, "hidden")
        compare(restored.panelShowAll, true)
    }
    function test_draft23PinPreferenceIsPreservedAsData() {
        const settings = createTemporaryObject(fixture, this)
        verify(settings.restore({version: 23, controlCenterKeepOpen: true, edgeMargin: 17}))
        compare(settings.snapshot().controlCenterKeepOpen, true)
        compare(settings.edgeMargin, 17)
    }
    function test_symbolicNamesKeepTheNativeSuffixOnce() {
        compare(Items.symbolicIcon("device-notifier"), "device-notifier-symbolic")
        compare(Items.symbolicIcon("device-notifier-symbolic"), "device-notifier-symbolic")
    }
    function test_exclusiveAutoAppliesOnlyToVisibleContextualEntries() {
        const result=Items.centreOmissions({},Items.ids)
        verify(result.media)
        for(const id of ["wifi","bluetooth","brightness","volume","dnd","storage","clipboard","energy"]) verify(!result[id])
        compare(Object.keys(Items.centreOmissions({},[])).length,0)
        verify(!Items.centreOmissions({media:"shown"},["media"]).media)
        verify(!Items.centreOmissions({media:"hidden"},["media"]).media)
    }
    function test_boundedCapacity() {
        compare(Items.capacity(39, 32, 8), 0)
        compare(Items.capacity(40, 32, 8), 1)
        compare(Items.capacity(80, 32, 8), 2)
        compare(Items.capacity(-1, 32, 8), 0)
    }
}
