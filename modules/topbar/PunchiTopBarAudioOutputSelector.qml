// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiAudioOutputPolicy.js" as OutputPolicy

// Reactive audio output list for the Dashboard Media dropdown. Pure view:
// receives plain device records and emits user intent signals without touching
// PipeWire, D-Bus, or settings directly.
Rectangle {
    id: root
    objectName: "audioOutputSelector"
    property var outputs: []
    property string activeId: ""
    property bool showUnavailable: false
    property string failure: ""
    property bool busy: false
    property bool embedded: false
    property bool reducedMotion: false
    readonly property real inset: embedded ? 0 : Kirigami.Units.smallSpacing
    property int maximumVisibleRows: 3
    property string heading: ""

    signal outputSelected(string outputId)
    signal soundSettingsRequested()

    readonly property var visibleOutputs: {
        const list = OutputPolicy.toList(root.outputs)
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i]
            if (!entry || !entry.id) continue
            if (root.showUnavailable || entry.available === true)
                out.push(entry)
        }
        return out
    }

    function focusSelection(): void {
        const current = root.visibleOutputs.findIndex(entry => entry.id === root.activeId)
        deviceList.currentIndex = Math.max(0, current)
        deviceList.forceLayout()
        deviceList.positionViewAtIndex(deviceList.currentIndex, ListView.Contain)
        deviceList.currentItem?.forceActiveFocus(Qt.PopupFocusReason)
    }

    implicitWidth: Kirigami.Units.gridUnit * 16
    implicitHeight: contentCol.implicitHeight + root.inset * 2
    radius: Kirigami.Units.cornerRadius * 1.5
    color: root.embedded ? "transparent" : Kirigami.Theme.backgroundColor
    border.width: root.embedded ? 0 : 1
    border.color: Kirigami.ColorUtils.linearInterpolation(
        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)

    ColumnLayout {
        id: contentCol
        anchors.fill: parent
        anchors.margins: root.inset
        spacing: Kirigami.Units.smallSpacing * 0.5

        Label {
            visible: root.heading.length > 0
            text: root.heading
            font.bold: true
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            elide: Text.ElideRight
        }

        Label {
            visible: root.visibleOutputs.length === 0
            text: qsTr("No audio output devices available")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
        }

        Label {
            objectName: "audioOutputFailure"
            Layout.fillWidth: true
            visible: !!root.failure
            text: qsTr("Could not switch outputs. Check your sound settings.")
            color: Kirigami.Theme.neutralTextColor
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
        }

        ListView {
            id: deviceList
            objectName: "audioOutputList"
            readonly property int rowHeight: Math.ceil(Math.max(Kirigami.Units.gridUnit * 2.2,
                titleMetrics.height + detailMetrics.height + Kirigami.Units.smallSpacing * 2 + 3))
            readonly property int shown: Math.min(count, Math.max(1, root.maximumVisibleRows))
            Layout.fillWidth: true
            Layout.preferredHeight: shown * rowHeight + Math.max(0, shown - 1) * spacing
            visible: count > 0
            clip: true
            reuseItems: true
            cacheBuffer: 0
            boundsBehavior: Flickable.StopAtBounds
            spacing: Kirigami.Units.smallSpacing * 0.5
            keyNavigationEnabled: true
            Accessible.role: Accessible.List
            FontMetrics { id: titleMetrics; font: Kirigami.Theme.defaultFont }
            FontMetrics { id: detailMetrics; font: Kirigami.Theme.smallFont }
            ScrollBar.vertical: PunchiVerticalScrollBar { id: deviceScroll }
            model: root.visibleOutputs
            delegate: AbstractButton {
                id: rowBtn
                required property var modelData
                required property int index
                objectName: "audioOutputOption-" + rowBtn.index
                readonly property bool selected: rowBtn.modelData.id === root.activeId
                readonly property bool duplicate: OutputPolicy.hasDuplicateFriendlyName(
                    root.outputs, rowBtn.modelData.friendlyName)
                width: Math.max(0, deviceList.width - deviceScroll.clearance)
                height: deviceList.rowHeight
                onActiveFocusChanged: if (activeFocus) deviceList.currentIndex = index
                enabled: !root.busy && rowBtn.modelData.available === true
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                leftPadding: Kirigami.Units.smallSpacing
                rightPadding: Kirigami.Units.smallSpacing
                topPadding: Kirigami.Units.smallSpacing * 0.75
                bottomPadding: Kirigami.Units.smallSpacing * 0.75
                readonly property string outputDescription: String(rowBtn.modelData.nodeDescription || "")
                Accessible.name: String(rowBtn.modelData.friendlyName || "")
                    + ", " + String(rowBtn.modelData.transportLabel || "")
                    + (rowBtn.selected ? qsTr(", active") : "")
                onClicked: root.outputSelected(String(rowBtn.modelData.id || ""))

                PunchiBalloonTooltip {
                    objectName: "audioOutputDescriptionTip"
                    targetItem: rowBtn
                    text: rowBtn.outputDescription
                    textFormat: Text.PlainText
                    visible: rowBtn.hovered && !rowBtn.pressed && text.length > 0
                }

                PunchiPointerCursor {}

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: rowBtn.selected
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                        : (rowBtn.pressed
                            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                            : (rowBtn.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent"))
                    border.width: rowBtn.visualFocus || rowBtn.selected ? 1 : 0
                    border.color: rowBtn.visualFocus
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                }

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        readonly property bool displayDevice: rowBtn.modelData.transport === "hdmi"
                            || rowBtn.modelData.iconName === "video-display"
                        source: displayDevice ? "video-display-symbolic"
                            : String(rowBtn.modelData.iconName || "audio-volume-high")
                        fallback: displayDevice ? "monitor-symbolic" : "audio-volume-high"
                        isMask: true
                        color: rowBtn.selected ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        Accessible.ignored: true
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing * 0.5
                            PunchiEntryMarqueeLabel {
                                objectName: "audioOutputOptionTitle"
                                text: rowBtn.duplicate && rowBtn.modelData.connector
                                    ? String(rowBtn.modelData.friendlyName) + " · " + String(rowBtn.modelData.connector)
                                    : String(rowBtn.modelData.friendlyName || "")
                                font.family: Kirigami.Theme.defaultFont.family
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                                font.weight: rowBtn.selected ? Font.DemiBold : Font.Normal
                                color: rowBtn.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                                hovered: rowBtn.hovered
                                focused: rowBtn.visualFocus
                                motionEnabled: !root.reducedMotion
                                maximumRestingWidth: width
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                            }
                            Label {
                                visible: Number(rowBtn.modelData.battery) >= 0
                                text: qsTr("%1%").arg(Number(rowBtn.modelData.battery))
                                textFormat: Text.PlainText
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                color: Kirigami.Theme.disabledTextColor
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing * 0.5
                            Label {
                                text: {
                                    let t = String(rowBtn.modelData.transportLabel || "")
                                    if (!rowBtn.modelData.available)
                                        t += " · " + qsTr("Disconnected")
                                    return t
                                }
                                textFormat: Text.PlainText
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                visible: rowBtn.modelData.ambiguous === true
                                radius: 3
                                color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.20)
                                implicitWidth: ambLabel.implicitWidth + 6
                                implicitHeight: ambLabel.implicitHeight + 2
                                Label {
                                    id: ambLabel
                                    anchors.centerIn: parent
                                    text: qsTr("Unverified ID")
                                    textFormat: Text.PlainText
                                    font.pointSize: 7
                                    color: Kirigami.Theme.neutralTextColor
                                }
                            }
                        }
                    }
                    Kirigami.Icon {
                        source: "dialog-ok-apply"
                        isMask: true
                        color: Kirigami.Theme.highlightColor
                        opacity: rowBtn.selected ? 1.0 : 0.0
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Accessible.ignored: true
                    }
                }
            }
        }

        Kirigami.Separator {
            visible: !!root.failure
            Layout.fillWidth: true
        }

        ToolButton {
            objectName: "audioOutputOpenSettings"
            visible: !!root.failure
            PunchiPointerCursor {}
            text: qsTr("Sound settings")
            icon.name: "settings-configure"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true
            onClicked: root.soundSettingsRequested()
        }
    }
}
