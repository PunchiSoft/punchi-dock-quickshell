// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import QtQml.Models
import "../../components"
import "../../components/PunchiFanGeometry.js" as PunchiFanGeometry

TestCase {
    id: test
    name: "FolderFan"
    when: windowShown
    visible: true
    width: 480
    height: 700

    // Owned model and spies, so each case can freely reconfigure its arc.
    Component {
        id: fixture
        Item {
            id: host
            property alias fan: fan
            property alias contents: contentsModel
            property alias launchSpy: launchSpy
            property alias openSpy: openSpy
            ListModel { id: contentsModel }
            PunchiFanView {
                id: fan
                x: 20
                y: 20
                width: 300
                height: implicitHeight
                motionEnabled: false
                opened: true
            }
            SignalSpy { id: launchSpy; target: fan; signalName: "activateRequested" }
            SignalSpy { id: openSpy; target: fan; signalName: "openLocationRequested" }
        }
    }

    function fillModel(model: ListModel, count: int): void {
        model.clear()
        for (let index = 0; index < count; ++index) {
            model.append({
                "entryName": "Entry " + index,
                "entryIcon": "text-plain",
                "directory": false,
                "description": "",
                "entryUrl": "file:///tmp/entry-" + index
            })
        }
    }

    // Every case starts from the default fan, so one case cannot inherit the
    // edge, limit or ceiling of the one before it.
    function prepare(host: var, count: int): void {
        host.launchSpy.clear()
        host.openSpy.clear()
        host.fan.dockEdge = "bottom"
        host.fan.rowLimit = 6
        host.fan.rowArcStepDegrees = PunchiFanGeometry.rowArcStepDegrees
        host.fan.maximumContentHeight = 0
        host.fan.motionEnabled = false
        host.fan.opened = true
        fillModel(host.contents, count)
        host.fan.contents = host.contents
        tryCompare(host.fan, "entryCount", count)
        // The reserved width follows the theme font, which the scene resolves
        // while it renders, so wait for the measurement before asserting.
        tryVerify(function() { return host.fan.desiredLabelWidth > 0 })
    }

    function createFan(count: int): var {
        const host = createTemporaryObject(fixture, test)
        verify(host !== null)
        prepare(host, count)
        return host
    }

    function test_geometryFollowsTheArcLaw(): void {
        const host = createFan(5)
        const fan = host.fan
        compare(fan.dockEdge, "bottom")
        compare(fan.displayedItemCount, 5)
        compare(fan.totalRowCount, 6)
        verify(fan.actionAtStart)
        // The reserve the leaned pills need is content, not spare viewport: the
        // rows and the reserve add up to the surface.
        compare(fan.implicitHeight, fan.leadingOverhang
            + fan.totalRowCount * fan.rowHeight + fan.trailingOverhang)
        // Every row turns the way the arc opens, and the row that faces the
        // panel stands upright.
        verify(fan.leanFor(0) > fan.leanFor(1))
        verify(fan.leanFor(1) > fan.leanFor(2))
        compare(Math.abs(fan.leanFor(5)), 0)
        compare(fan.curveDirection, 1)
        verify(fan.curveFor(0) > fan.curveFor(1))
        compare(fan.curveFor(5), 0)
        compare(fan.iconsOnRight, true)
        host.destroy()
    }

    function test_envelopeReservesAPillThatLeavesItsBand(): void {
        // A pill that fits inside its row needs no reserve at all.
        const fitting = {"iconSize": 42, "iconSpacing": 5, "labelWidth": 58,
            "labelHeight": 30, "rowHeight": 56, "iconsOnRight": true}
        compare(PunchiFanGeometry.envelopeForRows(6, "bottom", fitting).leading, 0)
        compare(PunchiFanGeometry.envelopeForRows(6, "bottom", fitting).trailing, 0)
        // A tall pill on a short row leaves the band, and the reserve grows with
        // the far end of the arc, where the lean is largest.
        const leaning = {"iconSize": 40, "iconSpacing": 4, "labelWidth": 160,
            "labelHeight": 60, "rowHeight": 44, "iconsOnRight": true}
        verify(PunchiFanGeometry.envelopeForRows(6, "bottom", leaning).leading > 0)
        verify(PunchiFanGeometry.leanForIndex(0, 6, "bottom", 1.3)
            > PunchiFanGeometry.leanForIndex(1, 6, "bottom", 1.3))
        // The row that faces the panel stands upright on every edge.
        compare(Math.abs(PunchiFanGeometry.leanForIndex(5, 6, "bottom", 1.3)), 0)
        compare(Math.abs(PunchiFanGeometry.leanForIndex(0, 6, "top", 1.3)), 0)
        // The sweep settles the panel-facing row first.
        verify(PunchiFanGeometry.revealProgressForDistance(0, 0.5, 0.35)
            > PunchiFanGeometry.revealProgressForDistance(1, 0.5, 0.35))
    }

    function test_openingStretchesTheArcEvenly(): void {
        // Law: a row in flight stands on the arc at the reached share of its
        // distance, icons grow from 60 % and names wait for the last 30 %.
        const curve = PunchiFanGeometry.curveOffsetForDistance
        compare(PunchiFanGeometry.arcSlideForProgress(0.8, 1, 6, 56), 0)
        fuzzyCompare(curve(0.8, 6, 56) + PunchiFanGeometry.arcSlideForProgress(0.8, 0.5, 6, 56),
            curve(0.4, 6, 56), 0.001)
        compare(PunchiFanGeometry.iconScaleForProgress(0), 0.6)
        compare(PunchiFanGeometry.iconScaleForProgress(1), 1)
        compare(PunchiFanGeometry.labelOpacityForProgress(0.5), 0)
        compare(PunchiFanGeometry.labelOpacityForProgress(1), 1)

        // Halfway through the opening every row has the same progress, the
        // gaps between rows are half a pitch and each glyph sits on the arc.
        const host = createFan(5)
        const fan = host.fan
        fan.opened = false
        fan.motionEnabled = true
        fan.revealProgress = 0.5
        tryCompare(fan, "revealProgress", 0.5)
        const rows = []
        for (let index = 0; index < fan.displayedItemCount; ++index) {
            let row = null
            tryVerify(function() {
                row = findChild(fan, "folderFanEntry-" + index)
                return row !== null
            })
            rows.push(row)
        }
        for (let index = 0; index < rows.length; ++index) {
            const row = rows[index]
            compare(row.progress, 0.5)
            const shown = row.y + row.travelSlide * (1 - row.progress)
            if (index > 0) {
                const previous = rows[index - 1]
                fuzzyCompare(shown - (previous.y + previous.travelSlide * (1 - previous.progress)),
                    fan.rowHeight * 0.5, 0.001)
            }
            const distance = fan.distanceFor(row.visualIndex)
            fuzzyCompare(row.iconX + row.arcSlide - fan.baseIconX,
                fan.curveDirection * curve(distance * 0.5, fan.totalRowCount, fan.rowHeight), 0.001)
            compare(findChild(row, "folderFanPill").opacity, 0)
            fuzzyCompare(findChild(row, "folderFanIcon").scale, 0.8, 0.001)
        }
        host.destroy()
    }

    function test_openingAndClosingAnimateWhileShown(): void {
        // With motion on, the arc stretches out when it opens and folds back
        // while it is still shown; a hidden arc resets at once.
        const host = createFan(5)
        const fan = host.fan
        fan.opened = false
        fan.motionEnabled = true
        tryCompare(fan, "revealProgress", 0)
        fan.opened = true
        verify(fan.revealProgress < 1, "the opening is animated")
        tryCompare(fan, "revealProgress", 1)
        fan.opened = false
        verify(fan.revealProgress > 0, "the fold is animated")
        tryCompare(fan, "revealProgress", 0)
        fan.opened = true
        tryCompare(fan, "revealProgress", 1)
        fan.visible = false
        fan.opened = false
        compare(fan.revealProgress, 0)
        host.destroy()
    }

    function test_eachDirectionKeepsItsOwnDuration(): void {
        // The popup waits exactly `foldDuration`, so a fold must never borrow
        // the longer opening, nor a reopening the shorter fold.
        const host = createFan(5)
        const fan = host.fan
        fan.opened = false
        fan.motionEnabled = true
        tryCompare(fan, "revealProgress", 0)
        verify(fan.foldDuration > 0)
        // The shortest of two rounds, so a stalled frame does not decide.
        const shortest = [Infinity, Infinity]
        for (let round = 0; round < 2; ++round) {
            const elapsed = []
            for (const opens of [true, false]) {
                const started = Date.now()
                fan.opened = opens
                tryCompare(fan, "revealProgress", opens ? 1 : 0)
                elapsed.push(Date.now() - started)
            }
            verify(elapsed[0] >= fan.foldDuration * 1.4, "opening took " + elapsed[0])
            for (const way of [0, 1]) shortest[way] = Math.min(shortest[way], elapsed[way])
        }
        verify(shortest[1] < shortest[0], "fold took " + shortest[1])
        host.destroy()
    }

    function test_speedPacesBothDirections(): void {
        const host = createFan(3)
        const fan = host.fan
        fan.motionEnabled = true
        const normal = [fan.stretchDuration, fan.foldDuration]
        fan.speedPercent = 200
        compare([fan.stretchDuration, fan.foldDuration], normal.map(value => Math.round(value / 2)))
        fan.speedPercent = 50
        compare([fan.stretchDuration, fan.foldDuration], normal.map(value => value * 2))
        host.destroy()
    }

    function test_leaningLeftMirrorsTheArc(): void {
        const host = createFan(5)
        const fan = host.fan
        fan.width = Qt.binding(function() { return fan.implicitWidth })
        const width = fan.implicitWidth
        const envelope = [fan.leadingOverhang, fan.trailingOverhang]
        const rest = []
        for (let index = 0; index < fan.totalRowCount; ++index)
            rest.push([fan.iconXFor(index), fan.leanFor(index)])
        fan.rowArcStepDegrees *= -1
        compare(fan.implicitWidth, width)
        compare([fan.leadingOverhang, fan.trailingOverhang], envelope)
        compare(fan.iconsOnRight, false)
        for (let index = 0; index < fan.totalRowCount; ++index) {
            fuzzyCompare(fan.iconXFor(index), width - fan.iconSize - rest[index][0], 0.001)
            fuzzyCompare(fan.leanFor(index), -rest[index][1], 0.001)
        }
        // A side panel bends its own way whatever the sign.
        fan.dockEdge = "right"
        const sideLean = fan.leanFor(0)
        fan.rowArcStepDegrees *= -1
        compare(fan.leanFor(0), sideLean)
        compare(fan.iconsOnRight, true)
        compare(fan.curveDirection, -1)
        host.destroy()
    }

    function test_angleAndLimitShapeTheArc(): void {
        const host = createFan(20)
        const fan = host.fan
        const lean = fan.leanFor(0)
        const curve = fan.curveFor(0)
        fan.rowArcStepDegrees *= 2
        fuzzyCompare(fan.leanFor(0), lean * 2, 0.001)
        fuzzyCompare(fan.curveFor(0), curve * 2, 0.001)
        fan.rowArcStepDegrees = 0
        compare(Math.abs(fan.leanFor(0)), 0)
        compare(fan.curveFor(0), 0)
        fan.rowLimit = 12
        compare(fan.displayedItemCount, 12)
        // The band must not cut the pills a steep arc lifts out of it.
        compare(findChild(fan, "folderFanList").clip, false)
        // A steep long arc keeps its rows inside the height it was given.
        fan.rowArcStepDegrees = 3
        fan.maximumContentHeight = 500
        verify(fan.implicitHeight <= 500)
        verify(fan.displayedItemCount >= 1 && fan.displayedItemCount < 12)
        host.destroy()
    }

    function test_rowsLeaveAndEnterTheDockIcon(): void {
        const host = createFan(8)
        const fan = host.fan
        const stage = findChild(fan, "folderFanStage")
        // A dock icon below the arc and, as at a screen edge, off its axis.
        fan.originIcon = Qt.rect(fan.baseIconX + 20, fan.implicitHeight + 6, 48, 48)
        compare(stage.clip, false)
        fan.opened = false
        fan.motionEnabled = true
        tryCompare(fan, "revealProgress", 0)
        // Folded, every glyph waits behind the mouth of the icon, on its axis.
        compare(stage.clip, true)
        fuzzyCompare(stage.height, fan.mouthY, 0.001)
        for (let index = 0; index < fan.displayedItemCount; ++index) {
            const icon = findChild(findChild(fan, "folderFanEntry-" + index), "folderFanIcon")
            const centre = icon.mapToItem(fan, icon.width / 2, icon.height / 2)
            fuzzyCompare(centre.x, fan.originIcon.x + 24, 0.5)
            verify(centre.y - icon.height * icon.scale / 2 >= fan.mouthY - 0.5)
        }
        // Rows over the limit never show, although the band does not clip.
        const extra = findChild(fan, "folderFanEntry-" + fan.displayedItemCount)
        verify(extra === null || !extra.visible)
        fan.opened = true
        // tryCompare rounds, so the last frame of the flight may still be due.
        tryCompare(fan, "revealProgress", 1)
        tryCompare(stage, "clip", false)
        host.destroy()
    }

    function test_clicksLandOnTheRowThatIsDrawn(): void {
        const host = createFan(12)
        const fan = host.fan
        fan.rowLimit = 12
        // Small enough for the longest, steepest fan to fit the test window.
        fan.iconSize = 24
        fan.x = 0
        fan.y = 0
        for (const angle of [3, -3]) {
            fan.rowArcStepDegrees = angle
            fan.width = fan.implicitWidth
            verify(fan.width <= test.width && fan.implicitHeight <= test.height)
            tryVerify(function() { return findChild(fan, "folderFanEntry-11") !== null })
            for (let index = 0; index < fan.displayedItemCount; ++index) {
                const row = findChild(fan, "folderFanEntry-" + index)
                for (const name of ["folderFanPill", "folderFanIcon"]) {
                    const part = findChild(row, name)
                    for (const share of [0.1, 0.5, 0.9]) {
                        host.launchSpy.clear()
                        const spot = part.mapToItem(test, part.width * share, part.height / 2)
                        mouseClick(test, spot.x, spot.y)
                        compare(host.launchSpy.count, 1, name + index + " at " + share)
                        compare(host.launchSpy.signalArguments[0][0], index)
                    }
                }
            }
        }
        compare(host.openSpy.count, 0)
        host.destroy()
    }

    function test_listingChangesKeepTheRowsInPlace(): void {
        const host = createFan(8)
        const fan = host.fan
        const settled = function() {
            for (let index = 0; index < fan.displayedItemCount; ++index) {
                const row = findChild(fan, "folderFanEntry-" + index)
                if (!row || row.label !== host.contents.get(index).entryName) return false
                if (Math.abs(row.parent.mapToItem(fan, 0, row.y).y - fan.bandTop - index * fan.rowHeight) > 0.5)
                    return false
            }
            return true
        }
        tryVerify(settled)
        host.contents.insert(0, {"entryName": "New", "entryIcon": "text-plain", "directory": false,
            "description": "", "entryUrl": "file:///tmp/new"})
        tryVerify(settled)
        host.contents.move(0, 7, 1)
        tryVerify(settled)
        host.contents.remove(0, 6)
        tryVerify(settled)
        host.destroy()
    }

    function test_flightIsCutOnlyByTheIconMouth(): void {
        // At a screen edge the icon lies outside the popup's width.
        const host = createFan(6)
        const fan = host.fan
        const stage = findChild(fan, "folderFanStage")
        for (const offset of [-150, 150]) {
            fan.originIcon = Qt.rect(fan.baseIconX + offset, fan.implicitHeight + 6, 48, 48)
            fan.opened = false
            fan.motionEnabled = true
            for (const progress of [0, 0.25, 0.5]) {
                fan.motionEnabled = false
                fan.revealProgress = progress
                fan.motionEnabled = true
                for (let index = 0; index < fan.displayedItemCount; ++index) {
                    const icon = findChild(findChild(fan, "folderFanEntry-" + index), "folderFanIcon")
                    const left = icon.mapToItem(stage, 0, icon.height / 2).x
                    const right = icon.mapToItem(stage, icon.width, icon.height / 2).x
                    verify(left >= 0 && right <= stage.width, offset + " " + progress)
                }
            }
        }
        host.destroy()
    }

    function test_foldingRowsNoLongerAct(): void {
        const host = createFan(6)
        const fan = host.fan
        const row = findChild(fan, "folderFanEntry-3")
        const action = findChild(fan, "folderFanOpenLocation")
        fan.opened = false
        row.clicked()
        action.clicked()
        compare(host.launchSpy.count + host.openSpy.count, 0)
        fan.opened = true
        row.clicked()
        compare(host.launchSpy.count, 1)
        host.destroy()
    }

    function test_rowsBeyondTheLimitStayOutsideTheBand(): void {
        const host = createFan(3)
        const fan = host.fan
        const shownHeight = fan.implicitHeight
        prepare(host, 8)
        fan.rowLimit = 3
        compare(fan.displayedItemCount, 3)
        compare(fan.totalRowCount, 4)
        // The surface keeps the size of the rows it shows: the entries the limit
        // leaves out never grow the popup.
        compare(fan.implicitHeight, shownHeight)
        const list = findChild(fan, "folderFanList")
        verify(list !== null)
        compare(list.height, 3 * fan.rowHeight)
        // The model stays whole: the band clips the rows it does not show
        // instead of mirroring a sliced copy of the directory.
        compare(list.count, 8)
        tryVerify(function() {
            return findChild(fan, "folderFanEntry-2") !== null
        })
        host.destroy()
    }

    function test_heightCeilingShrinksTheBand(): void {
        const host = createFan(2)
        const fan = host.fan
        const ceiling = fan.implicitHeight
        prepare(host, 5)
        fan.maximumContentHeight = ceiling
        tryCompare(fan, "visibleItemRows", 2)
        verify(fan.implicitHeight <= ceiling)
        host.destroy()
    }

    function test_keyboardStepsThroughTheArcAndActivates(): void {
        const host = createFan(5)
        const fan = host.fan
        fan.requestInitialFocus()
        // The fan unfolds from the row nearest the panel: the last entry of a
        // bottom dock, because the closing row sits at the far end.
        tryVerify(function() { return fan.focusedOrder === fan.totalRowCount - 1 })
        const anchor = fan.rowAt(fan.focusedOrder)
        verify(anchor !== null)
        anchor.forceActiveFocus()
        keyClick(Qt.Key_Up)
        tryVerify(function() { return fan.focusedOrder === fan.totalRowCount - 2 })
        verify(fan.rowAt(fan.focusedOrder).activeFocus)
        keyClick(Qt.Key_Return)
        compare(host.launchSpy.count, 1)
        compare(host.launchSpy.signalArguments[0][0], 3)
        host.destroy()
    }

    function test_reducedMotionPresentsTheArcAtRest(): void {
        const host = createFan(5)
        const fan = host.fan
        compare(fan.safeRevealProgress, 1)
        let first = null
        tryVerify(function() {
            first = findChild(fan, "folderFanEntry-0")
            return first !== null
        })
        compare(first.progress, 1)
        compare(first.opacity, 1)
        compare(first.Accessible.name, "Entry 0")
        host.destroy()
    }

    function test_edgeChangesTheSideAndTheClosingRow(): void {
        const host = createFan(5)
        const fan = host.fan

        fan.dockEdge = "top"
        compare(fan.actionAtStart, false)
        compare(fan.iconsOnRight, true)
        compare(Math.abs(fan.leanFor(0)), 0)
        verify(fan.leanFor(fan.totalRowCount - 1) < 0)

        fan.dockEdge = "left"
        compare(fan.actionAtStart, true)
        compare(fan.iconsOnRight, false)
        compare(fan.baseIconX, fan.contentPadding)
        verify(fan.leanFor(0) > 0)
        verify(fan.leanFor(fan.totalRowCount - 1) < 0)

        fan.dockEdge = "right"
        compare(fan.actionAtStart, false)
        compare(fan.iconsOnRight, true)
        verify(fan.baseIconX > fan.width / 2)
        host.destroy()
    }

    function test_closingRowOpensTheContainer(): void {
        const host = createFan(5)
        const action = findChild(host.fan, "folderFanOpenLocation")
        verify(action !== null)
        verify(action.visible)
        compare(action.Accessible.name, "Open")
        mouseClick(action)
        compare(host.openSpy.count, 1)
        host.destroy()
    }

    function test_rowsOwnThePointingHandCursor(): void {
        const host = createFan(4)
        for (const name of ["folderFanEntry-0", "folderFanOpenLocation"]) {
            const row = findChild(host.fan, name)
            verify(row !== null, name)
            const handler = findChild(row, "folderFanCursor")
            verify(handler !== null, name)
            compare(handler.cursorShape, Qt.PointingHandCursor, name)
            compare(handler.enabled, row.enabled, name)
        }
        // The arc repeats the hand of the flat listings when the pointer is on a
        // row, not only when it is declared.
        const entry = findChild(host.fan, "folderFanEntry-0")
        const cursor = findChild(entry, "folderFanCursor")
        mouseMove(entry, entry.width / 2, entry.height / 2)
        tryCompare(cursor, "hovered", true)
        entry.enabled = false
        tryCompare(cursor, "enabled", false)
        tryCompare(cursor, "hovered", false)
        host.destroy()
    }
}
