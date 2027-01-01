// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtTest
import org.kde.kirigami as Kirigami
import "../../modules/settings"

TestCase {
    id: test
    name: "RadialModeChooser"
    when: windowShown

    Window {
        id: host
        width: 820
        height: 700
        color: Kirigami.Theme.backgroundColor
        property string mode: "fixed"
        property int writes: 0
        PunchiRadialModeChooser {
            id: chooser
            x: 8
            y: 8
            width: host.width - 16
            ringMode: host.mode
            onRingModeRequested: function(next) {
                host.mode = next
                host.writes += 1
            }
        }
    }

    function init(): void {
        host.width = 820
        host.height = 700
        chooser.width = Qt.binding(function() { return host.width - 16 })
        host.mode = "fixed"
        host.writes = 0
        chooser.motionEnabled = false
        chooser.capacity = 8
        chooser.hoverAnimation = "radialHop"
        host.show()
        tryCompare(host, "visible", true)
        tryVerify(function() { return chooser.width > 400 && chooser.visible })
    }

    function cleanup(): void {
        host.hide()
    }

    function tile(name: string): var {
        const item = findChild(host.contentItem, name)
        verify(item !== null, name)
        return item
    }

    function reveal(item: var): void {
        tryVerify(function() { return item.width > 40 && item.height > 20 && item.visible })
    }

    function test_pointerSelectsDraftAndReservedDoesNothing(): void {
        const orbit = tile("radialModeOrbit")
        const reserved = tile("radialModeReserved")
        const fixed = tile("radialModeFixed")
        reveal(orbit)
        compare(orbit.selected, false)
        mouseClick(orbit)
        compare(host.mode, "rotating")
        compare(host.writes, 1)
        compare(orbit.selected, true)
        mouseClick(orbit)
        compare(host.writes, 1)
        compare(reserved.activeFocusOnTab, false)
        mouseClick(reserved)
        compare(host.mode, "rotating")
        compare(host.writes, 1)
        compare(reserved.activeFocus, false)
        mouseClick(fixed)
        compare(host.mode, "fixed")
        compare(host.writes, 2)
    }

    function test_hoverAndReplayDoNotChangeTheDraft(): void {
        const orbit = tile("radialModeOrbit")
        reveal(orbit)
        mouseMove(orbit, 12, 12)
        compare(orbit.hovered, true)
        compare(orbit.activeFocus, false)
        compare(host.mode, "fixed")
        compare(host.writes, 0)
        tile("radialModeReplay").clicked()
        compare(host.mode, "fixed")
        compare(host.writes, 0)
    }

    function test_keyboardSelectsTheOtherTile(): void {
        const fixed = tile("radialModeFixed")
        const orbit = tile("radialModeOrbit")
        reveal(fixed)
        fixed.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(fixed, "activeFocus", true)
        compare(host.mode, "fixed")
        keyClick(Qt.Key_Right)
        tryCompare(orbit, "activeFocus", true)
        keyClick(Qt.Key_Space)
        compare(host.mode, "rotating")
        compare(host.writes, 1)
        compare(orbit.Accessible.role, Accessible.RadioButton)
        compare(orbit.Accessible.checked, true)
        verify(String(orbit.Accessible.description).length > 0)
    }

    function test_descriptionFollowsTheDraft(): void {
        const description = tile("radialModeDescription")
        compare(description.text, chooser.fixedHelp)
        host.mode = "rotating"
        compare(description.text, chooser.orbitHelp)
        compare(chooser.orbitHelp, "The ring rotates with the keyboard or the mouse wheel. The pointer holds the ring still.")
        compare(chooser.fixedHelp, "Windows stay in place while the selection changes.")
    }

    function test_columnsFollowContentWidth(): void {
        const grid = tile("radialModeGrid")
        chooser.width = 766
        tryVerify(function() { return grid.width >= 620 && grid.columns === 3 }, 2000,
            "wide grid " + grid.width + " cols " + grid.columns)
        chooser.width = 520
        tryVerify(function() { return grid.width >= 400 && grid.width < 620 && grid.columns === 2 }, 2000,
            "mid grid " + grid.width + " cols " + grid.columns)
        chooser.width = 360
        tryVerify(function() { return grid.width > 0 && grid.width < 400 && grid.columns === 1 }, 2000,
            "narrow grid " + grid.width + " cols " + grid.columns)
        compare(chooser.columnsFor(766), 3)
        compare(chooser.columnsFor(550), 2)
        compare(chooser.columnsFor(418), 1)
        chooser.width = 766
        tryVerify(function() { return tile("radialModeReserved").width > 80 })
    }

    function test_reducedMotionStaysStill(): void {
        const orbit = tile("radialModeOrbit")
        chooser.motionEnabled = false
        orbit.play()
        compare(orbit.step, 0)
        compare(host.mode, "fixed")
    }

    function test_sampleIconsHaveDistinctFallbacks(): void {
        const orbit = tile("radialModeOrbit")
        const seen = []
        for (let index = 0; index < orbit.sampleFallbacks.length; ++index) {
            const name = String(orbit.sampleFallbacks[index])
            verify(name.length > 0)
            verify(seen.indexOf(name) < 0)
            seen.push(name)
        }
        const glyph = findChild(orbit, "radialSampleIcon0")
        verify(glyph !== null)
        compare(glyph.Accessible.ignored, true)
        tryVerify(function() { return glyph.valid || String(glyph.fallback).length > 0 }, 2000)
    }
}
