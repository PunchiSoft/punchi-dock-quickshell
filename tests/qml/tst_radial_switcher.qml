// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../kwin/punchi_radial/contents/ui" as Radial
import "../../kwin/punchi_radial/contents/ui/RadialGeometry.js" as RadialGeometry
import "../../kwin/punchi_radial/contents/ui/RadialMotion.js" as RadialMotion

Item {
    id: root
    width: 900
    height: 900

    Component {
        id: surfaceComp
        Radial.RadialSurface {}
    }

    Component {
        id: fallbackComp
        Radial.RadialFallback {}
    }

    TestCase {
        id: test
        name: "RadialSwitcherSurface"
        when: windowShown

        function makeListModel(count, customizer): var {
            const m = Qt.createQmlObject('import QtQuick; ListModel {}', test)
            for (let i = 0; i < count; ++i) {
                const row = {
                    caption: "Window " + i,
                    icon: "utilities-terminal",
                    minimized: false,
                    closeable: true,
                    windowId: "win-" + i,
                    desktopName: "Desktop 1"
                }
                if (typeof customizer === "function")
                    customizer(row, i)
                m.append(row)
            }
            return m
        }

        function test_balancedPaginationAndRoundTripsAcrossCapacities(): void {
            const counts = [0, 1, 2, 3, 4, 8, 9, 15, 17, 43, 100, 500]
            for (const cap of [6, 8, 10]) {
                for (const n of counts) {
                    const layout = RadialGeometry.pageLayout(n, cap)
                    if (n === 0) {
                        compare(layout.pageCount, 0)
                        const p0 = RadialGeometry.pageForGlobalIndex(0, cap, 0)
                        compare(p0.count, 0)
                        compare(p0.localIndex, -1)
                        compare(RadialGeometry.globalIndexForSlot(0, cap, 0, 0), -1)
                        continue
                    }
                    verify(layout.pageCount >= 1)
                    const seen = {}
                    let totalCovered = 0
                    let minPageSize = cap + 1
                    let maxPageSize = 0
                    for (let p = 0; p < layout.pageCount; ++p) {
                        const r = RadialGeometry.pageRange(n, cap, p)
                        verify(r.count >= 1 && r.count <= cap)
                        minPageSize = Math.min(minPageSize, r.count)
                        maxPageSize = Math.max(maxPageSize, r.count)
                        for (let s = 0; s < r.count; ++s) {
                            const g = RadialGeometry.globalIndexForSlot(n, cap, p, s)
                            compare(g, r.start + s)
                            verify(!seen[g], "duplicate global index " + g)
                            seen[g] = true
                            const back = RadialGeometry.pageForGlobalIndex(n, cap, g)
                            compare(back.pageIndex, p)
                            compare(back.localIndex, s)
                            totalCovered += 1
                        }
                    }
                    compare(totalCovered, n)
                    // Balanced pages differ in size by at most 1.
                    verify(maxPageSize - minPageSize <= 1)
                }
            }

            // Explicit spec assertions for capacity 8:
            // 9 -> 5+4, 17 -> 6+6+5, 43 -> 8+7+7+7+7+7
            const sizesFor = (n) => {
                const l = RadialGeometry.pageLayout(n, 8)
                const out = []
                for (let p = 0; p < l.pageCount; ++p)
                    out.push(RadialGeometry.pageRange(n, 8, p).count)
                return out
            }
            compare(sizesFor(9), [5, 4])
            compare(sizesFor(17), [6, 6, 5])
            compare(sizesFor(43), [8, 7, 7, 7, 7, 7])
        }

        function test_hitTestingSeamsDeadZoneAndCappedDots(): void {
            const m = RadialGeometry.computeMetrics(1280, 720, 18, "normal")
            const cx = m.center
            const cy = m.center
            // Central dead zone and outside outer ring always return -1.
            compare(RadialGeometry.hitTestSector(cx, cy, cx, cy, m.innerRadius, m.outerRadius, 8), -1)
            compare(RadialGeometry.hitTestSector(cx, cy - m.outerRadius - 5, cx, cy, m.innerRadius, m.outerRadius, 8), -1)
            compare(RadialGeometry.hitTestSector(cx, cy - m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 0), -1)
            // Single window -> full ring hits slot 0 at every angle.
            compare(RadialGeometry.hitTestSector(cx, cy - m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 1), 0)
            compare(RadialGeometry.hitTestSector(cx, cy + m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 1), 0)
            // Two windows -> top semicircle (slot 0) and bottom semicircle (slot 1).
            compare(RadialGeometry.hitTestSector(cx, cy - m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 2), 0)
            compare(RadialGeometry.hitTestSector(cx, cy + m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 2), 1)
            // Eight sectors clockwise from 12 o'clock: 0=top, 2=right, 4=bottom, 6=left.
            compare(RadialGeometry.hitTestSector(cx, cy - m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 8), 0)
            compare(RadialGeometry.hitTestSector(cx + m.iconRadius, cy, cx, cy, m.innerRadius, m.outerRadius, 8), 2)
            compare(RadialGeometry.hitTestSector(cx, cy + m.iconRadius, cx, cy, m.innerRadius, m.outerRadius, 8), 4)
            compare(RadialGeometry.hitTestSector(cx - m.iconRadius, cy, cx, cy, m.innerRadius, m.outerRadius, 8), 6)

            // Capped dots: hidden for 1 page, capped at 9 for 63 pages (500 windows / 8).
            compare(RadialGeometry.visibleDots(1, 0, 9).length, 0)
            compare(RadialGeometry.visibleDots(3, 1, 9).length, 3)
            const capped = RadialGeometry.visibleDots(63, 30, 9)
            compare(capped.length, 9)
            verify(capped.some(d => d.page === 30 && d.active))

            // Metrics fit inside narrow portrait screens without clipping even at max hop.
            const portrait = RadialGeometry.computeMetrics(720, 1280, 18, "large")
            verify(portrait.canvasSide <= 720)
            verify(portrait.outerMargin >= portrait.hopDistance)
        }

        function test_destroyWithLiveDelegates(): void {
            failOnWarning(/.*updateSlotMetadata.*/)
            const model = makeListModel(24)
            for (let i = 0; i < 4; ++i) {
                const surface = createTemporaryObject(surfaceComp, root, { model: model, currentIndex: 0 })
                verify(surface !== null)
                tryVerify(() => surface.activeDelegateCount > 0)
                surface.currentIndex = 19
                surface.destroy()
                tryVerify(() => !Qt.isQtObject(surface))
            }
            model.destroy()
        }

        function test_boundedDelegatesAt500WindowsAndNegativeScreenOrigin(): void {
            const big = makeListModel(500)
            const surface = createTemporaryObject(surfaceComp, root, {
                model: big,
                currentIndex: 0,
                screenGeometry: Qt.rect(-1920, -1080, 1920, 1080),
                reducedMotion: true,
                preferences: { version: 1, size: "normal", capacity: 8, hoverAnimation: "radialHop", showPageDots: true }
            })
            verify(surface !== null)
            compare(surface.totalCount, 500)
            verify(surface.activeDelegateCount <= 8)
            verify(surface.dotsModel.length <= 9 && surface.dotsModel.length > 0)

            // Jump to last page (index 499): still strictly <= 8 delegates.
            surface.currentIndex = 499
            verify(surface.activeDelegateCount <= 8)
            compare(surface.selectedCaption, "Window 499")
            big.destroy()
        }

        function test_reorderWhileVisible(): void {
            const m = makeListModel(4, (row, i) => { row.minimized = i === 1 })
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m, currentIndex: 1, canClose: true, reducedMotion: true
            })
            verify(waitForRendering(surface))
            const layer = findChild(surface, "punchiRadialCurrentLayer")
            const closed = []
            surface.closeRequested.connect(i => closed.push(i))
            surface.forceActiveFocus()

            function matchesPage() {
                const page = surface.activePageInfo
                if (layer.instantiatedCount !== page.count || surface.selectedCaption !== m.get(surface.currentIndex).caption)
                    return false
                for (let i = 0; i < page.count; ++i) {
                    const meta = layer.slotMetadata(i)
                    const sector = findChild(layer, "punchiRadialSector-" + i)
                    const row = m.get(page.start + i)
                    if (!meta || !sector || meta.globalIndex !== page.start + i
                        || meta.windowId !== row.windowId || sector.safeWindowId !== row.windowId
                        || sector.isMinimized !== row.minimized)
                        return false
                }
                return true
            }

            tryVerify(matchesPage)
            const cx = surface.metrics.center
            const x = cx + surface.metrics.iconRadius
            mousePress(surface, x, cx, Qt.MiddleButton)
            m.move(1, 3, 1)
            mouseRelease(surface, x, cx, Qt.MiddleButton)
            tryVerify(matchesPage)
            compare(closed, [])
            m.move(3, 0, 1)
            tryVerify(matchesPage)
            for (let i = 4; i < 17; ++i)
                m.append({ caption: "Window " + i, windowId: "win-" + i,
                    icon: "utilities-terminal", minimized: false, closeable: true })
            surface.currentIndex = 9
            tryVerify(matchesPage)
            for (let j = 0; j < 10; ++j) {
                m.move(0, 9, 1)
                m.move(10, 16, 1)
                tryVerify(matchesPage)
            }
            verify(surface.activeFocus)
            keyClick(Qt.Key_Delete)
            compare(closed, [9])
            m.destroy()
        }

        function test_stationaryCursorPreservesKeyboardSelectionAndDeliberateMoveSelects(): void {
            const m = makeListModel(4)
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m,
                currentIndex: 0,
                canClose: true,
                reducedMotion: true
            })
            verify(surface !== null)
            verify(waitForRendering(surface))

            const idxEvents = []
            const actEvents = []
            surface.indexRequested.connect(i => { idxEvents.push(i); surface.currentIndex = i })
            surface.activationRequested.connect(i => actEvents.push(i))

            // Initial keyboard navigation works immediately.
            surface.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(idxEvents, [1])
            compare(surface.currentIndex, 1)

            // Stationary or jitter (<4px) hover over sector 2 (3 o'clock) must NOT steal selection.
            const cx = surface.metrics.center
            const cy = surface.metrics.center
            const r = surface.metrics.iconRadius
            mouseMove(surface, cx + r, cy)
            mouseMove(surface, cx + r + 2, cy)
            compare(surface.currentIndex, 1)

            // Deliberate pointer movement (>= 4px) transfers selection immediately to sector 1 (3 o'clock for 4 sectors).
            mouseMove(surface, cx + r, cy + 8)
            compare(surface.currentIndex, 1)
            // Move deliberately to bottom sector (slot 2 = index 2).
            mouseMove(surface, cx, cy + r)
            compare(surface.currentIndex, 2)

            // Return activates selected window.
            keyClick(Qt.Key_Return)
            compare(actEvents, [2])
            m.destroy()
        }

        function test_safeCloseDeleteMiddleClickAndMinimizedCue(): void {
            const m = makeListModel(3, (row, i) => {
                row.caption = i === 0 ? "<b>Literal HTML</b>" : ("Win " + i)
                row.minimized = (i === 1)
                row.closeable = (i !== 2)
            })
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m,
                currentIndex: 0,
                canClose: true,
                reducedMotion: true
            })
            verify(surface !== null)
            verify(waitForRendering(surface))

            // Caption rendered as plain text (never HTML-parsed), appName hidden when model lacks it.
            const titleLabel = findChild(surface, "punchiRadialTitle")
            const appLabel = findChild(surface, "punchiRadialAppName")
            compare(titleLabel.textFormat, Text.PlainText)
            compare(titleLabel.text, "<b>Literal HTML</b>")
            compare(appLabel.visible, false)

            // Minimized window (slot 1) has visible non-color badge.
            const badge1 = findChild(surface, "punchiRadialMinimizedBadge-1")
            const badge0 = findChild(surface, "punchiRadialMinimizedBadge-0")
            verify(badge1 !== null && badge1.visible)
            verify(badge0 !== null && !badge0.visible)

            const closed = []
            surface.closeRequested.connect(i => closed.push(i))

            // Delete closes closeable selected row (index 0).
            surface.forceActiveFocus()
            keyClick(Qt.Key_Delete)
            compare(closed, [0])

            // Uncloseable row (index 2) is rejected on Delete.
            surface.currentIndex = 2
            keyClick(Qt.Key_Delete)
            compare(closed, [0])

            // Middle click on sector 1 (closeable) dispatches close(1); on sector 2 (uncloseable) does nothing.
            const g1 = RadialGeometry.sectorGeometry(1, 3)
            const g2 = RadialGeometry.sectorGeometry(2, 3)
            const cx = surface.metrics.center
            const cy = surface.metrics.center
            const r = surface.metrics.iconRadius
            mouseClick(surface, cx + r * g1.ux, cy + r * g1.uy, Qt.MiddleButton)
            compare(closed, [0, 1])
            mouseClick(surface, cx + r * g2.ux, cy + r * g2.uy, Qt.MiddleButton)
            compare(closed, [0, 1])

            // When canClose === false (KCM preview), Delete and middle-click do nothing.
            surface.canClose = false
            surface.currentIndex = 0
            keyClick(Qt.Key_Delete)
            mouseClick(surface, cx + r * g1.ux, cy + r * g1.uy, Qt.MiddleButton)
            compare(closed, [0, 1])
            m.destroy()
        }

        function test_motionParityAndReducedMotion(): void {
            // Exact parity with config/PunchiMotion.js curves.
            compare(RadialMotion.ENTER_CURVE, PunchiMotion.enter)
            compare(RadialMotion.EXIT_CURVE, PunchiMotion.exit)
            compare(RadialMotion.MOVE_CURVE, PunchiMotion.move)
            compare(RadialMotion.EASE_CURVE, PunchiMotion.ease)
            compare(RadialMotion.HOP_OUTWARD_MS, 110)
            compare(RadialMotion.HOP_RETURN_MS, 115)
            compare(RadialMotion.HOP_SETTLE_MS, 170)
            compare(RadialMotion.scaledDuration(110, 150, false), 0)
            compare(RadialMotion.scaledDuration(110, 0, true), 0)
            compare(RadialMotion.scaledDuration(110, 150, true), 110)

            // Outward unit vector stays upright at all cardinal positions.
            const top = RadialGeometry.sectorGeometry(0, 4)
            const right = RadialGeometry.sectorGeometry(1, 4)
            fuzzyCompare(top.ux, 0, 0.001)
            fuzzyCompare(top.uy, -1, 0.001)
            fuzzyCompare(right.ux, 1, 0.001)
            fuzzyCompare(right.uy, 0, 0.001)

            // All 5 hover animation modes instantiate cleanly and reduced motion settles opacity to 1.0.
            const m = makeListModel(3)
            for (const mode of ["none", "individual", "pulse", "bounce", "radialHop"]) {
                const s = createTemporaryObject(surfaceComp, root, {
                    model: m,
                    currentIndex: 0,
                    reducedMotion: true,
                    preferences: { version: 1, size: "normal", capacity: 8, hoverAnimation: mode }
                })
                verify(s !== null)
                compare(s.opacity, 1.0)
                s.currentIndex = 1
                s.destroy()
            }
            m.destroy()
        }

        function test_closeButtonFallbackVisibleWithoutDecoration(): void {
            const m = makeListModel(2)
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m,
                currentIndex: 0,
                canClose: true,
                reducedMotion: true
            })
            verify(surface !== null)
            verify(waitForRendering(surface))
            surface.hoveredSlot = 0
            surface.closeHoverReady = true
            const closeBtn = findChild(surface, "punchiRadialClose-0")
            verify(closeBtn !== null)
            compare(closeBtn.visible, true)
            compare(closeBtn.usingDecoration, false)
            const fallbackBackdrop = findChild(closeBtn, "radialCloseFallbackBackdrop")
            const fallbackGlyph = findChild(closeBtn, "radialCloseFallbackGlyph")
            const decoGlyph = findChild(closeBtn, "radialCloseDecorationGlyph")
            verify(fallbackBackdrop !== null && fallbackGlyph !== null && decoGlyph !== null)
            compare(fallbackBackdrop.visible, true)
            compare(fallbackGlyph.visible, true)
            compare(decoGlyph.visible, false)
            m.destroy()
        }

        function test_r01a_missingOrEmptyWindowIdRejectedAcrossClosePaths(): void {
            const m = makeListModel(3)
            m.setProperty(0, "windowId", "")
            m.setProperty(1, "windowId", "   ")
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m,
                currentIndex: 0,
                canClose: true,
                reducedMotion: true
            })
            verify(surface !== null)
            verify(waitForRendering(surface))
            const closed = []
            surface.closeRequested.connect(idx => closed.push(idx))

            // Empty windowId on row 0: Delete must NOT dispatch.
            surface.forceActiveFocus()
            keyClick(Qt.Key_Delete)
            compare(closed.length, 0)

            // Contextual close button is suppressed when windowId is empty.
            surface.hoveredSlot = 0
            surface.closeHoverReady = true
            const btn0 = findChild(surface, "punchiRadialClose-0")
            verify(btn0 !== null)
            compare(btn0.visible, false)

            // Middle click on row 0 (empty ID) and row 1 (whitespace ID) must NOT dispatch.
            const g0 = RadialGeometry.sectorGeometry(0, 3)
            const rMid = (surface.metrics.innerRadius + surface.metrics.outerRadius) / 2
            mouseClick(surface,
                Math.round(surface.metrics.center + rMid * g0.ux),
                Math.round(surface.metrics.center + rMid * g0.uy),
                Qt.MiddleButton)
            compare(closed.length, 0)

            surface.currentIndex = 1
            keyClick(Qt.Key_Delete)
            compare(closed.length, 0)

            // Positive control: row 2 has a valid windowId and dispatches once.
            surface.currentIndex = 2
            keyClick(Qt.Key_Delete)
            compare(closed, [2])
            m.destroy()
        }

        function test_r01b_windowReplacedBetweenPressAndReleaseCancelsClose(): void {
            const m = makeListModel(3)
            const surface = createTemporaryObject(surfaceComp, root, {
                model: m,
                currentIndex: 0,
                canClose: true,
                reducedMotion: true
            })
            verify(surface !== null)
            verify(waitForRendering(surface))
            const closed = []
            surface.closeRequested.connect(idx => closed.push(idx))

            // 1. Contextual close button: press on win-0, swap row 0 to "other", release -> 0 dispatches.
            surface.hoveredSlot = 0
            surface.closeHoverReady = true
            const btn0 = findChild(surface, "punchiRadialClose-0")
            verify(btn0 !== null && btn0.visible)
            mousePress(btn0, btn0.width / 2, btn0.height / 2, Qt.LeftButton)
            compare(btn0.down, true)
            m.setProperty(0, "windowId", "other")
            mouseRelease(btn0, btn0.width / 2, btn0.height / 2, Qt.LeftButton)
            compare(closed.length, 0)

            // Positive control: without replacement, contextual close button dispatches once.
            surface.hoveredSlot = 0
            surface.closeHoverReady = true
            mouseClick(btn0, btn0.width / 2, btn0.height / 2, Qt.LeftButton)
            compare(closed, [0])

            // 2. Middle click: press on row 1 (win-1), swap row 1 to "replaced", release -> 0 new dispatches.
            const g1 = RadialGeometry.sectorGeometry(1, 3)
            const rMid = (surface.metrics.innerRadius + surface.metrics.outerRadius) / 2
            const px = Math.round(surface.metrics.center + rMid * g1.ux)
            const py = Math.round(surface.metrics.center + rMid * g1.uy)
            mousePress(surface, px, py, Qt.MiddleButton)
            m.setProperty(1, "windowId", "replaced")
            mouseRelease(surface, px, py, Qt.MiddleButton)
            compare(closed, [0])

            // Positive control: middle click without replacement dispatches once.
            mouseClick(surface, px, py, Qt.MiddleButton)
            compare(closed, [0, 1])
            m.destroy()
        }
    }
}
