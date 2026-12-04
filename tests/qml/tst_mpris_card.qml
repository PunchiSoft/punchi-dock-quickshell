// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/topbar"
import "../../services"

TestCase {
    id: test
    name: "MprisCard"
    when: windowShown
    visible: true
    width: 700
    height: 600
    QtObject {
        id: player
        property bool isPlaying: true
        property bool canControl: true
        property bool canGoPrevious: true
        property bool canGoNext: true
        property bool canPause: true
        property bool canPlay: true
        property bool canSeek: true
        property bool positionSupported: true
        property bool lengthSupported: true
        property real position: 45
        property real length: 180
        property int uniqueId: 1
        property string identity: "Player"
        property string trackTitle: "Track title"
        property string trackArtist: "Artist"
        property string trackArtUrl: ""
        property int nextCalls: 0
        property int previousCalls: 0
        property int pauseCalls: 0
        function next() { nextCalls++ }
        function previous() { previousCalls++ }
        function togglePlaying() { pauseCalls++;isPlaying=!isPlaying }
    }
    QtObject {
        id: provider
        property var players: [player]
        property int seeks: 0
        property real lastSeek: -1
        property int samples: 0
        function seekTo(target,seconds) {
            if(target!==player) return false
            seeks++;lastSeek=seconds;target.position=seconds;return true
        }
        function refreshPosition(target) { samples++;target.positionChanged();return true }
    }
    PunchiMediaControlService { id: control; provider: provider }
    Component { id: fixture; PunchiTopBarMediaControl { width:380;control:control;reducedMotion:true } }
    function init(): void {
        player.isPlaying=true;player.canControl=true;player.canGoNext=true;player.canGoPrevious=true
        player.canSeek=true;player.positionSupported=true;player.lengthSupported=true
        player.position=45;player.length=180;player.uniqueId=1;player.trackArtUrl=""
        player.nextCalls=0;player.previousCalls=0;player.pauseCalls=0
        provider.players=[player];provider.seeks=0;provider.lastSeek=-1;provider.samples=0
    }
    function test_squareArtworkTransportAndCapabilities(): void {
        const card=createTemporaryObject(fixture,test)
        verify(waitForRendering(card))
        const cover=findChild(card,"topBarMediaArtwork")
        compare(cover.width,cover.height)
        compare(String(cover.source),"")
        const primaryIcon=findChild(card,"topBarMediaPrimaryIcon")
        verify(primaryIcon.visible && primaryIcon.width > 0 && primaryIcon.height > 0)
        compare(primaryIcon.source,"media-playback-pause")
        mouseClick(findChild(card,"topBarMediaNext"))
        compare(player.nextCalls,1)
        mouseClick(findChild(card,"topBarMediaPrevious"))
        compare(player.previousCalls,1)
        mouseClick(findChild(card,"topBarMediaPlayPause"))
        compare(player.pauseCalls,1)
        compare(findChild(card,"topBarMediaPlayPause").Accessible.name,"Play")
        player.canControl=false
        verify(!findChild(card,"topBarMediaNext").enabled)
        verify(!findChild(card,"topBarMediaPlayPause").enabled)
        verify(!findChild(card,"topBarMediaProgress").enabled)
    }
    function test_seekUsesNativeSecondsAndRejectsChangedTrack(): void {
        const card=createTemporaryObject(fixture,test)
        verify(waitForRendering(card))
        const slider=findChild(card,"topBarMediaProgress")
        slider.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(provider.seeks,1)
        compare(provider.lastSeek,46)
        player.position=45;provider.seeks=0
        mousePress(slider,slider.width/2,slider.height/2)
        verify(slider.pressed)
        player.uniqueId=2
        mouseMove(slider,slider.width*0.8,slider.height/2)
        mouseRelease(slider,slider.width*0.8,slider.height/2)
        compare(provider.seeks,0)
        compare(player.position,45)
        compare(control.seekTo(player,1,90),false)
        compare(control.seekTo(player,2,NaN),false)
        player.canSeek=false
        compare(control.seekTo(player,2,90),false)
    }
    function test_positionSamplingOwnsOnlyVisiblePlayingConsumers(): void {
        const card=createTemporaryObject(fixture,test)
        verify(waitForRendering(card))
        compare(control.positionOwners.length,1)
        verify(control.positionSampling.running)
        control.observePosition(card,true)
        compare(control.positionOwners.length,1)
        card.visible=false
        compare(control.positionOwners.length,0)
        verify(!control.positionSampling.running)
        card.visible=true
        verify(control.positionSampling.running)
        player.isPlaying=false
        verify(!control.positionSampling.running)
    }
    function test_reducedMotionSettlesPrimaryTransport(): void {
        const card=createTemporaryObject(fixture,test,{reducedMotion:false})
        verify(waitForRendering(card))
        player.isPlaying=false
        card.reducedMotion=true
        const surface=findChild(card,"topBarMediaPrimarySurface")
        fuzzyCompare(surface.radius,surface.height/2,0.1)
    }
    function test_unknownDurationAndUnsafeArtworkDoNotInventContent(): void {
        const card=createTemporaryObject(fixture,test)
        verify(waitForRendering(card))
        player.lengthSupported=false
        verify(!control.positionSampling.running)
        verify(!findChild(card,"topBarMediaProgress").visible)
        player.trackArtUrl="javascript:invalid"
        compare(control.artwork,"")
        compare(card.timeText(45),"0:45")
        compare(card.timeText(180),"3:00")
        provider.players=[]
        compare(control.available,false)
    }
}
