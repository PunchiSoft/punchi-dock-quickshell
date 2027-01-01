// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../config"
import "../../services"
import "../../modules/topbar"
import "../../modules/settings"
import "../../config/PunchiProfileDocument.js" as ProfileDocument

TestCase {
    id: test
    name: "DashboardMediaLayoutVariant"
    when: windowShown
    visible: true
    width: 600
    height: 400

    Component { id: settingsFixture; PunchiShellSettings {} }
    Component {
        id: editFixture
        PunchiSettingsEditService {
            settings: PunchiShellSettings {}
        }
    }
    Component {
        id: fakeMediaControlFixture
        QtObject {
            property bool available: true
            property bool playing: true
            property string playerName: "Spotify"
            property string playerIconName: "spotify"
            property int playerCount: 1
            property int activePlayerIndex: 0
            property bool canOpenApp: true
            property string title: "Killing In The Name"
            property string artist: "Rage Against The Machine"
            property string album: "Rage Against The Machine"
            property string artwork: ""
            property string statusText: "Playing"
            property bool positionSupported: true
            property real position: 142
            property real length: 313
            property bool canSeek: true
            property bool canPrevious: true
            property bool canPlayPause: true
            property bool canNext: true
            property bool shuffleSupported: false
            property bool loopSupported: false
            property var player: ({})
            property string trackKey: "track-1"
            function observePosition(owner, active) {}
            function dispatch(cmd) {}
            function seekTo(p, t, pos) {}
        }
    }
    Component {
        id: mediaTabFixture
        PunchiTopBarClockMedia {
            width: 520
            reducedMotion: true
        }
    }
    Component {
        id: dashboardCardFixture
        PunchiDashboardSettingsCard {
            settings: PunchiShellSettings {}
        }
    }

    function test_persistenceDefaultLegacyAndRoundTrip() {
        const s = createTemporaryObject(settingsFixture, test)
        compare(s.topBarClockMediaLayout, "classic")

        s.topBarClockMediaLayout = "sideArtwork"
        compare(s.topBarClockMediaLayout, "sideArtwork")

        // Invalid value resets safely to default "classic".
        s.topBarClockMediaLayout = "invalid-layout"
        compare(s.topBarClockMediaLayout, "classic")

        // ProfileDocument round-trip & validation.
        s.topBarClockMediaLayout = "sideArtwork"
        const parsed = ProfileDocument.parse(ProfileDocument.serialize(s.snapshot()))
        verify(parsed.ok)
        compare(parsed.profile.topBarClockMediaLayout, "sideArtwork")

        const bad = JSON.parse(JSON.stringify(s.snapshot()))
        bad.topBarClockMediaLayout = "grid"
        compare(ProfileDocument.validate(bad), "invalid-field")

        // Legacy profile without field restores "classic".
        const legacy = createTemporaryObject(settingsFixture, test)
        legacy.topBarClockMediaLayout = "sideArtwork"
        verify(legacy.restore({ version: 24 }))
        compare(legacy.topBarClockMediaLayout, "classic")

        // Draft edit service Apply / Cancel / Reset.
        const editor = createTemporaryObject(editFixture, test)
        editor.begin()
        editor.draft.topBarClockMediaLayout = "sideArtwork"
        verify(editor.dirty)
        editor.cancel()
        compare(editor.settings.topBarClockMediaLayout, "classic")

        editor.begin()
        editor.draft.topBarClockMediaLayout = "sideArtwork"
        editor.apply()
        compare(editor.settings.topBarClockMediaLayout, "sideArtwork")

        editor.settings.reset()
        compare(editor.settings.topBarClockMediaLayout, "classic")
    }

    function test_mediaTabClassicVsSideArtworkAndFallbacks() {
        const ctrl = createTemporaryObject(fakeMediaControlFixture, test)
        const media = createTemporaryObject(mediaTabFixture, test, {
            control: ctrl,
            mediaLayout: "classic",
            artworkStyle: "cd"
        })
        const art = findChild(media, "clockMediaArtworkContainer")
        verify(art !== null)

        // Classic mode keeps scaleFactor 1.0 and sideArtworkActive false.
        compare(media.sideArtworkActive, false)
        const classicHeight = art.implicitHeight

        // Switching to sideArtwork scales CD/Rounded artwork up and activates side-by-side grid.
        media.mediaLayout = "sideArtwork"
        compare(media.sideArtworkActive, true)
        verify(art.implicitHeight > classicHeight)
        compare(art.implicitWidth, art.implicitHeight)

        // Cassette preserves landscape aspect ratio in sideArtwork mode.
        media.artworkStyle = "cassette"
        verify(art.implicitWidth > art.implicitHeight)

        // Narrow balloon (< 420 px) falls back to stacked layout automatically.
        media.width = 360
        compare(media.sideArtworkActive, false)
        ctrl.shuffleSupported = true
        ctrl.loopSupported = true
        for (const w of [419, 420, 421]) {
            media.width = w
            compare(media.sideArtworkActive, w >= 420)
            verify(waitForRendering(media))
            const controls = findChild(media, "clockMediaControlsColumn")
            const row = findChild(media, "clockMediaShuffle").parent
            verify(row.width <= controls.width)
        }
        media.width = 520
        compare(media.sideArtworkActive, true)

        // Empty state (no player) preserves sideArtwork geometry so PunchiSound
        // and transport controls never jump or collapse when playback stops.
        ctrl.available = false
        compare(media.sideArtworkActive, true)
        verify(waitForRendering(media))
        const idleControls = findChild(media, "clockMediaControlsColumn")
        const idleTransport = findChild(media, "clockMediaTransportRow")
        verify(idleControls.x > art.x + art.width * 0.5)
        verify(idleTransport.width >= idleControls.width - 1)
    }

    function test_settingsCardSelectorAndStaticPreview() {
        const card = createTemporaryObject(dashboardCardFixture, test)
        const layoutCombo = findChild(card, "dashboardMediaLayout")
        const preview = findChild(card, "dashboardMediaLayoutPreview")
        const previewArt = findChild(card, "dashboardMediaLayoutPreviewArtwork")
        verify(layoutCombo !== null && preview !== null && previewArt !== null)

        compare(layoutCombo.currentIndex, 0)
        compare(preview.sideArtwork, false)
        const classicPreviewH = previewArt.implicitHeight

        layoutCombo.activated(1)
        compare(card.settings.topBarClockMediaLayout, "sideArtwork")
        compare(preview.sideArtwork, true)
        verify(previewArt.implicitHeight > classicPreviewH)

        // Cassette preview keeps landscape aspect ratio.
        card.settings.topBarClockMediaArtworkStyle = "cassette"
        verify(previewArt.implicitWidth > previewArt.implicitHeight)
        const spectrum = findChild(preview, "dashboardMediaLayoutPreviewSpectrum")
        card.settings.topBarClockMediaSpectrumEnabled = false
        verify(!spectrum.visible)
        card.settings.topBarClockMediaSpectrumEnabled = true
        verify(spectrum.visible)
        card.settings.topBarClockMediaArtworkStyle = "cd"
        compare(previewArt.implicitWidth, previewArt.implicitHeight)
    }
}
