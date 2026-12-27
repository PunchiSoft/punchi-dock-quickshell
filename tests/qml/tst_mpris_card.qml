// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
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
        player.trackArtUrl="http://example.invalid/cover.jpg"
        compare(control.artwork,"")
        player.trackArtUrl="qrc:/cover.png"
        compare(control.artwork,"")
        player.trackArtUrl="file://remote.invalid/cover.png"
        compare(control.artwork,"")
        player.trackArtUrl="https://example.invalid/bad\nline.png"
        compare(control.artwork,"")
        player.trackArtUrl="file:///tmp/cover.png"
        compare(control.artwork,"file:///tmp/cover.png")
        player.trackArtUrl="https://example.invalid/cover.png"
        compare(control.artwork,"https://example.invalid/cover.png")
        compare(card.timeText(45),"0:45")
        compare(card.timeText(180),"3:00")
        provider.players=[]
        compare(control.available,false)
    }
    function test_waveFollowsRealProgressAndStopsWhenNotVisible(): void {
        const card=createTemporaryObject(fixture,test,{reducedMotion:false})
        verify(waitForRendering(card))
        const track=findChild(card,"topBarMediaProgressTrack")
        const animation=findChild(card,"topBarMediaWaveAnimation")
        verify(animation !== null)
        compare(track.fraction,0.25)
        verify(track.waveActive)
        verify(animation.running)
        player.position=90
        compare(track.fraction,0.5)
        player.isPlaying=false
        verify(!track.waveActive)
        verify(!animation.running)
        player.isPlaying=true
        card.reducedMotion=true
        verify(!track.waveActive)
        card.reducedMotion=false
        verify(track.waveActive)
        verify(animation.running)
        card.visible=false
        verify(!track.waveActive)
        verify(!animation.running)
        card.visible=true
        verify(track.waveActive)
        verify(animation.running)
        player.lengthSupported=false
        verify(!track.waveActive)
    }
    Component { id: trackFixture; PunchiTopBarMediaProgressTrack { width:300;height:8 } }
    function test_waveGeometryIsBoundedAndProgressIsFinite(): void {
        const track=createTemporaryObject(trackFixture,test,{position:0.5,playing:true})
        verify(waitForRendering(track))
        const points=track.wavePoints
        const wave=findChild(track,"topBarMediaWave")
        const wavePath=findChild(track,"topBarMediaWavePath")
        verify(wave !== null && wavePath !== null)
        compare(wave.preferredRendererType,Shape.CurveRenderer)
        compare(wave.layer.enabled,false)
        verify(wavePath.path.indexOf(" C") > 0)
        verify(points.length <= 513)
        track.position=0.75
        compare(track.wavePoints,points)
        compare(wavePath.path,track.waveSvgPath)
        track.position=NaN
        compare(track.fraction,0)
        verify(!track.waveActive)
        track.position=2
        compare(track.fraction,1)
        track.width=100000
        verify(track.wavePoints.length <= 513)
        track.width=0
        compare(track.waveSvgPath,"")
        verify(!track.waveActive)
    }
    Component {
        id: entryFixture
        PunchiTopBarEntryContent {
            width:380
            entryId:"media"
            active:true
            controls: ({media:control})
        }
    }
    function test_entryLifecycleReleasesWaveAndPositionObserver(): void {
        const entry=createTemporaryObject(entryFixture,test)
        verify(waitForRendering(entry))
        let card=null
        tryVerify(function() { card=entry.loadedControl; return card !== null },2000,
            "The media entry must load its card")
        compare(control.positionOwners.length,1)
        verify(findChild(card,"topBarMediaProgressTrack").waveActive)
        entry.visible=false
        verify(!findChild(card,"topBarMediaWaveAnimation").running)
        compare(control.positionOwners.length,0)
        verify(!control.positionSampling.running)
        entry.visible=true
        verify(findChild(card,"topBarMediaWaveAnimation").running)
        compare(control.positionOwners.length,1)
        entry.active=false
        tryCompare(entry,"loadedControl",null,2000)
        compare(control.positionOwners.length,0)
        verify(!control.positionSampling.running)
        entry.active=true
        tryVerify(function() { card=entry.loadedControl; return card !== null },2000,
            "Reopening the media entry must create a current card")
        compare(control.positionOwners.length,1)
        verify(findChild(card,"topBarMediaWaveAnimation").running)
    }

    function test_wavePaintsChangingElapsedTrackPixels(): void {
        player.position=90
        const card=createTemporaryObject(fixture,test,{reducedMotion:false})
        verify(waitForRendering(card))
        const slider=findChild(card,"topBarMediaProgress")
        const track=findChild(card,"topBarMediaProgressTrack")
        verify(track.waveActive)
        const before=grabImage(card)
        const origin=track.mapToItem(card,0,0)
        const sx=before.width/card.width
        const sy=before.height/card.height
        const thumbRadius=slider.handle ? slider.handle.width/2 : 0
        const left=Math.max(0,Math.floor(origin.x*sx))
        const top=Math.max(0,Math.floor(origin.y*sy))
        const right=Math.min(before.width,
            Math.floor((origin.x+track.width*track.fraction-thumbRadius-track.height)*sx))
        const bottom=Math.min(before.height,Math.ceil((origin.y+track.height)*sy))
        verify(right > left && bottom > top)
        // Exclude the thumb and transport: only elapsed-track pixels prove motion.
        tryVerify(function() {
            const after=grabImage(card)
            for(let y=top;y<bottom;y++) for(let x=left;x<right;x++) {
                if(before.red(x,y)!==after.red(x,y) || before.green(x,y)!==after.green(x,y)
                    || before.blue(x,y)!==after.blue(x,y)) return true
            }
            return false
        },2000,"The playing wave must change rendered elapsed-track pixels")
    }

}
