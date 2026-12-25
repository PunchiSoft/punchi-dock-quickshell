// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/topbar"
import "../../services"

TestCase {
    id: test
    name: "AudioDetail"
    when: windowShown
    width: 900
    height: 768
    visible: true
    QtObject { id: outputA; property int volume: 26214; property bool muted: false }
    QtObject { id: outputB; property int volume: 65536; property bool muted: false }
    QtObject { id: inputA; property int volume: 13107; property bool muted: false }
    QtObject { id: appA; property int volume: 72090; property bool muted: false }
    ListModel { id: outputModel; dynamicRoles: true }
    ListModel { id: inputModel; dynamicRoles: true }
    ListModel { id: playbackModel; dynamicRoles: true }
    ListModel { id: recordingModel; dynamicRoles: true }
    QtObject {
        id: audioPreferences
        property bool osdVisible: true
        property bool osdWritable: true
        property bool boostEnabled: false
        property bool boostWritable: true
        function setOsdVisible(value) { osdVisible=value; return true }
        function setBoostEnabled(value) { boostEnabled=value; return true }
    }
    QtObject {
        id: audioProvider
        property bool available: true
        property var outputs: outputModel
        property var inputs: inputModel
        property var playback: playbackModel
        property var recording: recordingModel
        property real normalVolume: 65536
        property real maximumVolume: 98304
        property bool acceptWrites: true
        property var defaultTarget: null
        property var optionTarget: null
        property bool micTestAvailable: true
        property var micTestTarget: null
        property bool micTestRecording: false
        property bool micTestPlaying: false
        property bool micTestHasRecording: false
        property real micTestLevel: 0
        property string micTestError: ""
        property int micClearCount: 0
        function contains(target) { return [outputA,outputB,inputA,appA].indexOf(target)>=0 }
        function setVolume(target,value) { if (!acceptWrites || !contains(target)) return false;target.volume=value;return true }
        function setMuted(target,value) { if (!contains(target)) return false;target.muted=value;return true }
        function setDefault(target) { if (!contains(target)) return false;defaultTarget=target;return true }
        function openOptions(target,kind,anchor) { if (!contains(target)||!anchor) return false;optionTarget=target;return true }
        function startMicTest(target) {
            if (!micTestAvailable || target !== inputA) return false
            micTestTarget = target; micTestPlaying = false; micTestRecording = true; micTestHasRecording = false; micTestError = ""
            return true
        }
        function stopMicTest() {
            if (!micTestRecording) return false
            micTestRecording = false; micTestHasRecording = true
            return true
        }
        function playMicTest() {
            if (!micTestHasRecording || micTestRecording) return false
            micTestPlaying = true
            return true
        }
        function stopMicTestPlayback() {
            if (!micTestPlaying) return false
            micTestPlaying = false
            return true
        }
        function clearMicTest() {
            micClearCount++
            micTestTarget = null; micTestRecording = false; micTestPlaying = false; micTestHasRecording = false; micTestLevel = 0; micTestError = ""
            return true
        }
    }
    PunchiAudioMixerService { id: mixerControl; provider: audioProvider; preferences: audioPreferences }
    QtObject {
        id: compactProvider
        property bool available: true
        property bool ready: true
        property string nodeId: "output-1"
        property string description: "Output"
        property real volume: 0.4
        property bool muted: false
        property string formFactor: ""
        property string deviceIconName: ""
        function setVolume(value) { volume=value;return true }
        function setMuted(value) { muted=value;return true }
    }
    PunchiAudioControlService { id: compactControl; provider: compactProvider; preferences: audioPreferences }
    Component { id: compactFixture; PunchiTopBarVolumeControl { width:450;control:compactControl } }
    Component {
        id: fixture
        PunchiTopBarAudioDetail { width:450;height:implicitHeight;control:mixerControl;active:true }
    }
    function init(): void {
        outputModel.clear();inputModel.clear();playbackModel.clear();recordingModel.clear()
        outputModel.append({Description:"Analog output",PulseObject:outputA})
        outputModel.append({Description:"HDMI output",PulseObject:outputB})
        inputModel.append({Description:"Internal microphone",PulseObject:inputA})
        playbackModel.append({Name:"Browser",PulseObject:appA})
        outputA.volume=26214;outputA.muted=false
        outputB.volume=65536;inputA.volume=13107;appA.volume=72090
        audioProvider.available=true;audioProvider.acceptWrites=true;audioProvider.defaultTarget=null;audioProvider.optionTarget=null
        audioProvider.micTestAvailable=true;audioProvider.micTestTarget=null;audioProvider.micTestRecording=false
        audioProvider.micTestPlaying=false;audioProvider.micTestHasRecording=false;audioProvider.micTestLevel=0;audioProvider.micTestError=""
        audioProvider.micClearCount=0
        audioPreferences.osdVisible=true;audioPreferences.osdWritable=true
        audioPreferences.boostEnabled=false;audioPreferences.boostWritable=true
    }
    function row(view,kind,index): var {
        const list=findChild(view,"audioObjectList-"+kind)
        verify(list !== null)
        let result=null
        tryVerify(function(){result=list.itemAtIndex(index);return result!==null})
        return result
    }
    function test_devicesAndApplicationsRouteToTheirOwnNativeObjects(): void {
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const first=row(view,0,0)
        const second=row(view,0,1)
        const microphone=row(view,1,0)
        mouseClick(findChild(first,"audioMuteButton"))
        compare(outputA.muted,true)
        compare(inputA.muted,false)
        mouseClick(findChild(second,"audioDefaultButton"))
        compare(audioProvider.defaultTarget,outputB)
        mouseClick(findChild(microphone,"audioOptionsButton"))
        compare(audioProvider.optionTarget,inputA)
        const slider=findChild(first,"audioObjectVolumeSlider")
        slider.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(outputA.volume,Math.round(41*65536/100))
        compare(outputB.volume,65536)
        mouseClick(findChild(view,"audioApplicationsTab"))
        const application=row(view,2,0)
        compare(application.percent,110)
        mouseClick(findChild(application,"audioMuteButton"))
        compare(appA.muted,true)
        compare(outputB.muted,false)
        compare(findChild(view,"audioObjectList-2").count,1)
    }
    function test_tabSwitchKeepsDetailGeometryStable(): void {
        playbackModel.clear()
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const tabs=findChild(view,"audioDetailTabs")
        const boost=findChild(view,"audioRaiseMaximumVolume")
        const originalHeight=view.height
        const tabsY=tabs.y
        const boostY=boost.y
        mouseClick(findChild(view,"audioApplicationsTab"))
        verify(waitForRendering(view))
        compare(view.height,originalHeight)
        compare(tabs.y,tabsY,"Switching to an empty Applications tab must keep TabBar anchored at the top")
        compare(boost.y,boostY,"Switching to an empty Applications tab must keep Raise maximum volume anchored at the bottom")
    }
    function test_osdEyeAndBoostFollowPreferences(): void {
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const eye=findChild(view,"audioOsdToggle")
        compare(eye.icon.name,"view-visible")
        mouseClick(eye)
        compare(audioPreferences.osdVisible,false)
        compare(eye.icon.name,"view-hidden")
        audioPreferences.osdVisible=true
        compare(eye.icon.name,"view-visible")
        audioPreferences.osdWritable=false
        verify(!eye.enabled)
        mouseClick(findChild(view,"audioRaiseMaximumVolume"))
        compare(audioPreferences.boostEnabled,true)
        compare(mixerControl.maximumPercent,150)
        audioPreferences.boostWritable=false
        verify(!findChild(view,"audioRaiseMaximumVolume").enabled)
    }
    function test_listsStayVirtualizedAndReleaseOnClose(): void {
        outputModel.clear()
        for(let index=0;index<1000;index++) outputModel.append({Description:"Output "+index,PulseObject:outputA})
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const list=findChild(view,"audioObjectList-0")
        compare(list.count,1000)
        verify(list.contentItem.children.length<=32,"Native audio rows must stay bounded by the viewport")
        list.positionViewAtEnd()
        row(view,0,999)
        verify(list.contentItem.children.length<=32)
        view.active=false
        tryCompare(list,"count",0)
    }
    function test_compactAndDetailShareTheOsdPreference(): void {
        const compact=createTemporaryObject(compactFixture,test)
        verify(waitForRendering(compact))
        const eye=findChild(compact,"topBarVolumeOsd")
        verify(eye.visible && eye.enabled)
        mouseClick(eye)
        compare(audioPreferences.osdVisible,false)
        const detail=createTemporaryObject(fixture,test)
        verify(waitForRendering(detail))
        compare(findChild(detail,"audioOsdToggle").icon.name,"view-hidden")
        mouseClick(findChild(detail,"audioOsdToggle"))
        compare(eye.icon.name,"view-visible")
    }
    function test_dynamicHeadphoneAndMuteIcons(): void {
        compactProvider.muted = false
        compactProvider.volume = 0.7
        compactProvider.formFactor = ""
        compactProvider.deviceIconName = "audio-card-analog"
        compare(compactControl.iconName, "audio-volume-high")
        compactProvider.formFactor = "headphone"
        compare(compactControl.iconName, "audio-headphones")
        compactProvider.formFactor = "headset"
        compare(compactControl.iconName, "audio-headset")
        compactProvider.muted = true
        compare(compactControl.iconName, "audio-volume-muted")
        compactProvider.muted = false
        compactProvider.formFactor = ""
        compactProvider.deviceIconName = "audio-headphones-bluetooth"
        compare(compactControl.iconName, "audio-headphones")
        compactProvider.deviceIconName = ""
    }
    function test_emptyModelsExposeStatusAndRecoverReactively(): void {
        outputModel.clear();inputModel.clear();playbackModel.clear()
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const content=findChild(view,"audioDetailContent")
        const status=findChild(view,"audioEmptyStatus")
        verify(status.visible)
        compare(status.icon.name,"edit-none")
        compare(status.text,"No output or input devices found")
        fuzzyCompare(status.y + status.height / 2, content.height / 2, 2)
        mouseClick(findChild(view,"audioApplicationsTab"))
        verify(waitForRendering(view))
        compare(status.text,"No applications playing or recording audio")
        fuzzyCompare(status.y + status.height / 2, content.height / 2, 2)
        playbackModel.append({Name:"Browser",PulseObject:appA})
        row(view,2,0)
        verify(!status.visible)
    }
    function test_rejectedVolumeIntentRestoresConfirmedValue(): void {
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const slider=findChild(row(view,0,0),"audioObjectVolumeSlider")
        audioProvider.acceptWrites=false
        slider.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(outputA.volume,26214)
        compare(slider.value,40)
    }
    function test_dragDoesNotTransferToARecycledTarget(): void {
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const item=row(view,0,0)
        const slider=findChild(item,"audioObjectVolumeSlider")
        mousePress(slider,slider.width/2,slider.height/2)
        verify(slider.pressed)
        item.audioObject=inputA
        mouseMove(slider,slider.width*0.8,slider.height/2)
        mouseRelease(slider,slider.width*0.8,slider.height/2)
        compare(inputA.volume,13107)
        compare(slider.value,20)
    }
    function test_invalidAndUnavailableWritesAreRejected(): void {
        compare(mixerControl.setPercent(null,50),false)
        compare(mixerControl.setPercent(outputA,NaN),false)
        audioProvider.available=false
        compare(mixerControl.setPercent(outputA,50),false)
        compare(mixerControl.setDefault(outputA),false)
    }
    function test_unavailableProviderKeepsGeometryAndRecovers(): void {
        const view=createTemporaryObject(fixture,test)
        verify(waitForRendering(view))
        const tabs=findChild(view,"audioDetailTabs")
        const boost=findChild(view,"audioRaiseMaximumVolume")
        const unavailable=findChild(view,"audioUnavailableStatus")
        const empty=findChild(view,"audioEmptyStatus")
        const tabY=tabs.y
        const boostY=boost.y
        audioProvider.available=false
        verify(waitForRendering(view))
        verify(unavailable.visible)
        verify(!empty.visible)
        compare(tabs.y,tabY)
        compare(boost.y,boostY)
        audioProvider.available=true
        verify(waitForRendering(view))
        verify(!unavailable.visible)
        verify(!empty.visible)
        row(view,0,0)
        compare(tabs.y,tabY)
        compare(boost.y,boostY)
    }
    function test_microphoneTestLifecycleAndCleanup(): void {
        const view = createTemporaryObject(fixture, test)
        verify(waitForRendering(view))
        const panel = findChild(view, "audioMicTestPanel")
        verify(panel !== null)
        verify(!panel.visible, "Microphone test strip stays hidden until explicitly activated")
        const outputRow = row(view, 0, 0)
        const outputMicButton = findChild(outputRow, "audioMicTestButton")
        verify(outputMicButton === null || !outputMicButton.visible, "Output rows never expose a microphone test button")
        const inputRow = row(view, 1, 0)
        const micButton = findChild(inputRow, "audioMicTestButton")
        verify(micButton !== null && micButton.visible)
        mouseClick(micButton)
        verify(audioProvider.micTestRecording)
        compare(audioProvider.micTestTarget, inputA)
        verify(panel.visible)
        verify(waitForRendering(view))
        audioProvider.micTestLevel = 0.72
        const levelBar = findChild(view, "audioMicTestLevel")
        compare(levelBar.value, 0.72)
        const playButton = findChild(view, "audioMicTestPlayButton")
        verify(!playButton.enabled)
        const recordButton = findChild(view, "audioMicTestRecordButton")
        tryVerify(() => recordButton.visible && recordButton.width > 0 && recordButton.height > 0)
        mouseClick(recordButton)
        verify(!audioProvider.micTestRecording)
        verify(audioProvider.micTestHasRecording)
        verify(playButton.enabled)
        tryVerify(() => playButton.visible && playButton.width > 0 && playButton.height > 0)
        mouseClick(playButton)
        verify(audioProvider.micTestPlaying)
        mouseClick(playButton)
        verify(!audioProvider.micTestPlaying)
        audioProvider.micTestError = "Synthetic mic failure"
        const errorLabel = findChild(view, "audioMicTestErrorLabel")
        verify(errorLabel.visible)
        compare(errorLabel.text, "Synthetic mic failure")
        // Switching tabs or deactivating the view releases any owned mic test state.
        const clearsBeforeTab = audioProvider.micClearCount
        mouseClick(findChild(view, "audioApplicationsTab"))
        verify(audioProvider.micClearCount > clearsBeforeTab)
        verify(!panel.visible)
        mouseClick(findChild(view, "audioDevicesTab"))
        verify(waitForRendering(view))
        const restartedMicButton = findChild(row(view, 1, 0), "audioMicTestButton")
        verify(restartedMicButton !== null && restartedMicButton.visible)
        mouseClick(restartedMicButton)
        verify(audioProvider.micTestRecording)
        const clearsBeforeDeactivate = audioProvider.micClearCount
        view.active = false
        verify(audioProvider.micClearCount > clearsBeforeDeactivate)
        verify(!audioProvider.micTestRecording)
    }
    function test_scrollbarReservesRightClearanceAndTwoByTwoListsFitWithoutOverlap(): void {
        outputModel.clear()
        inputModel.clear()
        outputModel.append({Description: "Ryzen HD Audio Controller Estereo analogico", PulseObject: outputA})
        outputModel.append({Description: "GA107 High Definition Audio Controller Estereo digital (HDMI)", PulseObject: outputB})
        inputModel.append({Description: "Ryzen HD Audio Controller Estereo analogico", PulseObject: inputA})
        inputModel.append({Description: "HONOR CHOICE Earbuds X8i", PulseObject: inputA})
        outputB.volume = 65536
        audioPreferences.boostEnabled = true

        const view = createTemporaryObject(fixture, test)
        verify(waitForRendering(view))
        const outputList = findChild(view, "audioObjectList-0")
        const inputList = findChild(view, "audioObjectList-1")
        verify(outputList !== null && inputList !== null)
        // Standard 2+2 device layout fits both sliders without clipping or scrollbars.
        compare(outputList.scrollBarNeeded, false)
        compare(inputList.scrollBarNeeded, false)
        const secondInput = row(view, 1, 1)
        const secondSlider = findChild(secondInput, "audioObjectVolumeSlider")
        const sliderBottom = secondSlider.mapToItem(inputList, 0, secondSlider.height).y
        verify(sliderBottom <= inputList.height + 1,
            "Second input slider must fit cleanly inside inputList viewport")

        // When outputs scroll, ScrollBar.vertical clearance keeps Options button and % label unobstructed.
        for (let index = 0; index < 10; ++index)
            outputModel.append({Description: "Extra HDMI Output Device " + index, PulseObject: outputB})
        verify(waitForRendering(view))
        tryCompare(outputList, "scrollBarNeeded", true)
        verify(outputList.scrollBarClearance > 0)
        const firstOutput = row(view, 0, 0)
        const optsButton = findChild(firstOutput, "audioOptionsButton")
        const percentLabel = findChild(firstOutput, "audioPercentLabel")
        verify(optsButton !== null && percentLabel !== null)
        const optsRight = optsButton.mapToItem(outputList, optsButton.width, 0).x
        const pctRight = percentLabel.mapToItem(outputList, percentLabel.width, 0).x
        verify(optsRight <= outputList.width - outputList.scrollBarClearance + 1,
            "Options button must stay left of the vertical scrollbar clearance")
        verify(pctRight <= outputList.width - outputList.scrollBarClearance + 1,
            "Percentage label must stay left of the vertical scrollbar clearance")
        const vbar = findChild(outputList, "audioScrollBar-0")
        verify(vbar !== null)
        if (vbar.visible && vbar.width > 0) {
            verify(optsRight <= vbar.x + 1, "Options button must not collide with ScrollBar.vertical")
            verify(pctRight <= vbar.x + 1, "Percentage label must not collide with ScrollBar.vertical")
        }
        mouseClick(optsButton)
        compare(audioProvider.optionTarget, outputA)
    }

}
