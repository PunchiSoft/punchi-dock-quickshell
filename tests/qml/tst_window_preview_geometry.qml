// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiWindowPreviewGeometry.js" as Geometry
import "../../config"

TestCase {
    name: "WindowPreviewGeometry"
    PunchiDockMetrics { id: metrics }
    readonly property var frame: ({preferredWidth: metrics.previewPreferredWidth,
        maximumWidth: metrics.previewMaximumWidth,
        minimumWidth: metrics.previewMinimumWidth,
        minimumHeight: metrics.previewMinimumHeight})

    function test_bothAxesCentresTheFrameAboveTheIcon() {
        const start = Qt.rect(400, 400, 100, 100)
        const available = Qt.rect(0, 0, 1200, 800)
        const target = Geometry.targetRect(start, 1.5, available, "bottom", "both", frame)
        verify(target !== null)
        compare(target.width, frame.preferredWidth)
        fuzzyCompare(target.height, target.width / 1.5, 0.001)
        fuzzyCompare(target.x + target.width / 2, start.x + start.width / 2, 0.001)
        fuzzyCompare(target.y + target.height, start.y + start.height, 0.001)
        verify(target.height > start.height)
    }

    function test_widthOnlyKeepsTheIconHeight() {
        const start = Qt.rect(400, 400, 100, 100)
        const target = Geometry.targetRect(start, 1.5, Qt.rect(0, 0, 1200, 800),
            "bottom", "width", frame)
        verify(target !== null)
        compare(target.height, start.height)
        verify(target.width > start.width)
        fuzzyCompare(target.width, target.height * 1.5, 0.001)
    }

    function test_smallAvailableAreaKeepsTheIcon() {
        const start = Qt.rect(40, 400, 30, 30)
        const target = Geometry.targetRect(start, 1.5, Qt.rect(0, 0, 80, 800),
            "bottom", "both", frame)
        compare(target, null)
    }

    function test_edgeClampStaysInsideTheAvailableArea() {
        const start = Qt.rect(1100, 400, 100, 100)
        const available = Qt.rect(0, 0, 1200, 800)
        const target = Geometry.targetRect(start, 1.5, available, "bottom", "both", frame)
        verify(target !== null)
        verify(target.x >= available.x)
        verify(target.x + target.width <= available.x + available.width + 0.001)
    }

    function test_sideExtrasSumToTheFrameGrowth() {
        const start = Qt.rect(400, 400, 100, 100)
        const target = Geometry.targetRect(start, 1.5, Qt.rect(0, 0, 1200, 800),
            "bottom", "both", frame)
        const sides = Geometry.sideExtra(start, target, 1)
        fuzzyCompare(sides.left + sides.right, target.width - start.width, 0.001)
        verify(sides.left > 0 && sides.right > 0)
        const half = Geometry.sideExtra(start, target, 0.5)
        fuzzyCompare(half.left, sides.left / 2, 0.001)
        fuzzyCompare(half.right, sides.right / 2, 0.001)
    }

    function test_aspectIsBounded() {
        const start = Qt.rect(400, 400, 100, 100)
        const available = Qt.rect(0, 0, 1200, 800)
        const portrait = Geometry.targetRect(start, 0.4, available, "bottom", "both", frame)
        const wide = Geometry.targetRect(start, 5, available, "bottom", "both", frame)
        verify(portrait !== null && wide !== null)
        fuzzyCompare(portrait.height, portrait.width / 1.1, 0.001)
        fuzzyCompare(wide.height, wide.width / 2.4, 0.001)
    }

    function test_offGeometryIsValidAndReturnsNullTarget() {
        compare(Geometry.validGeometry("off"), true)
        const start = Qt.rect(400, 400, 100, 100)
        const available = Qt.rect(0, 0, 1200, 800)
        compare(Geometry.targetRect(start, 1.5, available, "bottom", "off", frame), null)
    }
}
