// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../components"

TestCase {
    id: test
    name: "PunchiDockTileIcon"
    when: windowShown
    visible: true
    width: 160
    height: 160

    Component {
        id: tileFixture
        PunchiDockTile {
            width: 64
            height: 64
            title: "Demo"
            iconName: "application-x-executable"
        }
    }

    function test_themeIconStaysActiveWithoutIconSource() {
        const tile = createTemporaryObject(tileFixture, test)
        verify(tile !== null)
        const bitmap = findChild(tile, "launcher-bitmap-icon")
        const theme = findChild(tile, "launcher-theme-icon")
        verify(bitmap !== null && theme !== null)
        compare(bitmap.visible, false)
        compare(theme.visible, true)
    }

    function test_bitmapSourceRendersAndFallsBackOnError() {
        // 1x1 valid PNG data URI.
        const validPng = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"
        const tile = createTemporaryObject(tileFixture, test, {iconSource: validPng})
        verify(tile !== null)
        const bitmap = findChild(tile, "launcher-bitmap-icon")
        const theme = findChild(tile, "launcher-theme-icon")
        tryCompare(bitmap, "status", Image.Ready)
        compare(bitmap.visible, true)
        compare(theme.visible, false)

        // Broken bitmap falls back cleanly to Kirigami.Icon.
        tile.iconSource = "image://punchi-app-icon/icon-0000000000000000"
        tryCompare(bitmap, "visible", false)
        compare(theme.visible, true)
    }
}
