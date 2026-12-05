// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtTest
import "../../modules/menu"

TestCase {
    id: test
    name: "PunchiMenuSearchField"
    when: windowShown
    visible: true
    width: 420
    height: 120

    Component {
        id: fixture
        PunchiMenuSearchField {
            width: 360
            height: 40
        }
    }

    function clearOf(field) {
        return findChild(field, "menuSearchClear")
    }

    function test_clearAffordanceIsIconOnly() {
        const field = createTemporaryObject(fixture, test)
        verify(field !== null)
        field.text = "gpt"
        const clear = clearOf(field)
        verify(clear !== null)
        compare(clear.visible, true)
        // The control owns one glyph; the style must not paint its label.
        compare(clear.display, Controls.AbstractButton.IconOnly)
        compare(clear.Accessible.name, qsTr("Clear search"))
        // The old label was wider than the control and the desktop style drew it
        // outside the button, which is what leaked into the search pill.
        const content = clear.contentItem
        if (content !== null) {
            const available = clear.width - clear.leftPadding - clear.rightPadding
            verify(content.implicitWidth <= available)
        }
    }

    function test_clearAffordanceAsksItsOwnerToClear() {
        const field = createTemporaryObject(fixture, test)
        verify(field !== null)
        field.text = "gpt"
        let cleared = 0
        field.cleared.connect(function() { cleared += 1 })
        const clear = clearOf(field)
        verify(clear !== null)
        mouseClick(clear)
        compare(cleared, 1)
    }

    function test_clearAffordanceIsHiddenWithoutText() {
        const field = createTemporaryObject(fixture, test)
        verify(field !== null)
        const clear = clearOf(field)
        verify(clear !== null)
        compare(clear.visible, false)
    }

    function test_searchAndClearGlyphsUseMaskTintingAndRestingOutline() {
        const field = createTemporaryObject(fixture, test)
        verify(field !== null)
        field.text = "kate"
        const searchGlyph = findChild(field, "menuSearchGlyph")
        const clearGlyph = findChild(field, "menuSearchClearGlyph")
        const background = findChild(field, "menuSearchFieldBackground")
        verify(searchGlyph !== null)
        verify(clearGlyph !== null)
        verify(background !== null)
        compare(searchGlyph.isMask, true)
        compare(clearGlyph.isMask, true)
        compare(background.border.width, 1)
        field.frameless = true
        compare(background.border.width, 0)
    }
}
