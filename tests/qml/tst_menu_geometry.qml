// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../../config/PunchiMenuGeometry.js" as Geometry

// Pure geometry contract of the menu chrome gutter. The fullscreen surface is a
// Quickshell window and is not created offscreen, so this test owns the units,
// the bounds and the screen adaptation that keep the corner control equidistant
// from the top and the side edge.
TestCase {
    id: test
    name: "MenuGeometry"
    when: windowShown
    readonly property int gu: Kirigami.Units.gridUnit

    function test_smallSurfaceUsesTheMinimumUnitGutter(): void {
        // 1366x768 and 1440x900 both sit below the proportional range.
        compare(Geometry.chromeGutter(1366, 768, test.gu), 2 * test.gu)
        compare(Geometry.chromeGutter(1440, 900, test.gu), 2 * test.gu)
    }

    function test_gutterGrowsWithTheShorterAxis(): void {
        const reference = Geometry.chromeGutter(1920, 1080, test.gu)
        verify(reference > 2 * test.gu)
        verify(reference < 3 * test.gu)
        verify(Geometry.chromeGutter(2560, 1440, test.gu) > reference)
        // A portrait surface follows its shorter dimension, not its height.
        compare(Geometry.chromeGutter(1080, 1920, test.gu), reference)
        compare(Geometry.chromeGutter(1920, 1080, test.gu), reference)
    }

    function test_gutterStaysInsideThemeUnits(): void {
        compare(Geometry.chromeGutter(3840, 2160, test.gu), 3 * test.gu)
        compare(Geometry.chromeGutter(7680, 4320, test.gu), 3 * test.gu)
        // Not measured yet or absent input: the theme floor, never a pixel value.
        compare(Geometry.chromeGutter(0, 0, test.gu), 2 * test.gu)
        compare(Geometry.chromeGutter(NaN, NaN, test.gu), 2 * test.gu)
        compare(Geometry.chromeGutter(1920, 1080, 0), 0)
    }
}
