// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../../config/PunchiControlCenterGeometry.js" as Geometry

// Pure geometry contract of the control-centre size modes. The popup itself is
// exercised by tst_topbar_controls; this test owns the profile fractions,
// clamping, Auto selection and custom range.
TestCase {
    id: test
    name: "ControlCenterGeometry"
    when: windowShown
    readonly property int gu: Kirigami.Units.gridUnit
    readonly property real chrome: Kirigami.Units.largeSpacing + Kirigami.Units.largeSpacing * 2
    readonly property real gap: Kirigami.Units.smallSpacing

    function resolve(mode, custom, scale, width, below) {
        return Geometry.resolve(mode, custom, scale, width, below, test.gu, test.chrome, test.gap)
    }
    function test_splitFitsOnlyWhenBothColumnsFit(): void {
        const wide = Geometry.resolve("medium", false, 100, 1920, 1000,
            test.gu, test.chrome, test.gap, "split", test.gap)
        verify(wide.split)
        compare(wide.primaryWidth, 21 * test.gu)
        const threshold = wide.popupWidth
        const exact = Geometry.resolve("medium", false, 100, threshold, 1000,
            test.gu, test.chrome, test.gap, "split", test.gap)
        verify(exact.split)
        const narrow = Geometry.resolve("medium", false, 100, threshold - 1, 1000,
            test.gu, test.chrome, test.gap, "split", test.gap)
        compare(narrow.split, false)
        verify(narrow.popupWidth <= threshold - 1)
        const compact = resolve("medium", false, 100, 1920, 1000)
        compare(compact.split, false)
        compare(compact.popupWidth, wide.primaryWidth)
    }

    function test_modesAndProfiles(): void {
        compare(Geometry.modes.length, 5)
        for (const mode of Geometry.modes)
            verify(Geometry.validMode(mode))
        verify(!Geometry.validMode("custom"))
        verify(!Geometry.validMode("huge"))
        compare(Geometry.effectiveMode("auto", false), "auto")
        compare(Geometry.effectiveMode("large", true), "custom")
        compare(Geometry.effectiveMode("invalid", false), "auto")
        compare(Geometry.profiles.small.widthUnits, 17)
        compare(Geometry.profiles.small.maximumHeightUnits, 16)
        compare(Geometry.profiles.medium.widthUnits, 21)
        compare(Geometry.profiles.medium.maximumHeightUnits, 24)
        compare(Geometry.profiles.large.widthUnits, 26)
        compare(Geometry.profiles.large.maximumHeightUnits, 32)
        compare(Geometry.profiles.full.widthUnits, 21)
        compare(Geometry.profiles.custom.widthUnits, 21)
        fuzzyCompare(Geometry.auto.widthFraction, 1 / 3, 0.0001)
        fuzzyCompare(Geometry.auto.heightFraction, 2 / 3, 0.0001)
        compare(Geometry.scaleRange.minimum, 75)
        compare(Geometry.scaleRange.maximum, 150)
    }
    function test_workAreaCountsEachReserveOnce(): void {
        const area = Geometry.workArea(1920, 1080, 56, 56, 80, 0)
        compare(area.x, 56)
        compare(area.y, 0)
        compare(area.width, 1808)
        compare(area.height, 1000)
        const top = Geometry.workArea(1920, 1080, 0, 0, 0, 48)
        compare(top.y, 48)
        compare(top.height, 1032)
        const clamped = Geometry.workArea(100, 100, 80, 80, 80, 20)
        compare(clamped.width, 0)
        compare(clamped.height, 0)
    }
    function test_smallMediumLargeWidthHeightAndColumns(): void {
        const small = resolve("small", false, 100, 1920, 1000)
        compare(small.mode, "small")
        compare(small.resolvedMode, "small")
        fuzzyCompare(small.popupWidth, 17 * test.gu, 0.01)
        fuzzyCompare(small.maximumContentHeight, 16 * test.gu, 0.01)
        verify(small.singleColumn)
        verify(!small.fillHeight)

        const medium = resolve("medium", false, 100, 1920, 1000)
        fuzzyCompare(medium.popupWidth, 21 * test.gu, 0.01)
        fuzzyCompare(medium.maximumContentHeight, 24 * test.gu, 0.01)
        verify(!medium.singleColumn)

        const large = resolve("large", false, 100, 1920, 1000)
        fuzzyCompare(large.popupWidth, 26 * test.gu, 0.01)
        fuzzyCompare(large.maximumContentHeight, 32 * test.gu, 0.01)
        verify(!large.singleColumn)
    }
    function test_customRangeAndBaseWidth(): void {
        compare(Geometry.clampScale(74), 75)
        compare(Geometry.clampScale(151), 150)
        compare(Geometry.clampScale(100), 100)
        const low = resolve("medium", true, 75, 1920, 1000)
        const base = resolve("medium", true, 100, 1920, 1000)
        const high = resolve("medium", true, 150, 1920, 1000)
        compare(low.mode, "custom")
        fuzzyCompare(low.popupWidth, 21 * test.gu * 0.75, 0.01)
        fuzzyCompare(base.popupWidth, 21 * test.gu, 0.01)
        fuzzyCompare(high.popupWidth, 21 * test.gu * 1.5, 0.01)
        fuzzyCompare(base.maximumContentHeight, 1000 - test.gap - test.chrome, 0.01)
        verify(!base.fillHeight)
        verify(!base.singleColumn)
        // The stored profile remains selectable when Custom is turned off.
        compare(base.resolvedMode, "custom")
    }
    function test_autoChoosesLargestThatFits(): void {
        const wide = resolve("auto", false, 100, 1920, 1000)
        compare(wide.resolvedMode, "large")
        fuzzyCompare(wide.popupWidth, 26 * test.gu, 0.01)
        const normal = resolve("auto", false, 100, 1280, 700)
        compare(normal.resolvedMode, "medium")
        const narrow = resolve("auto", false, 100, 760, 600)
        compare(narrow.resolvedMode, "small")
        verify(narrow.singleColumn)
        // The Auto width threshold is one third of the available width.
        verify(26 * test.gu > 760 / 3)
        verify(17 * test.gu > 760 / 3)
    }
    function test_autoFallbackUsesRealSpaceOnLowScreen(): void {
        const low = resolve("auto", false, 100, 1920, 200)
        compare(low.resolvedMode, "small")
        fuzzyCompare(low.popupWidth, 17 * test.gu, 0.01)
        fuzzyCompare(low.maximumContentHeight, 200 - test.gap - test.chrome, 0.01)
        verify(low.maximumContentHeight < 16 * test.gu)
        verify(low.singleColumn)
        // Width is clamped to the real interior, never expanded to fill it.
        const tiny = resolve("auto", false, 100, 200, 200)
        fuzzyCompare(tiny.popupWidth, 200, 0.01)
        const smallTiny = resolve("small", false, 100, 200, 200)
        fuzzyCompare(smallTiny.popupWidth, 200, 0.01)
        const mediumTiny = resolve("medium", false, 100, 200, 200)
        fuzzyCompare(mediumTiny.popupWidth, 200, 0.01)
        const largeTiny = resolve("large", false, 100, 200, 200)
        fuzzyCompare(largeTiny.popupWidth, 200, 0.01)
    }
    function test_fullHeightFillsAndKeepsScrollFloor(): void {
        const full = resolve("full", false, 100, 1920, 600)
        compare(full.mode, "full")
        fuzzyCompare(full.popupWidth, 21 * test.gu, 0.01)
        fuzzyCompare(full.maximumContentHeight, 600 - test.gap - test.chrome, 0.01)
        verify(full.fillHeight)
        verify(!full.singleColumn)
        const noRoom = resolve("full", false, 100, 1920, 10)
        compare(noRoom.maximumContentHeight, 0)
        verify(noRoom.fillHeight)
    }
}
