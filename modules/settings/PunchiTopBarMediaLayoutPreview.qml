// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Lightweight static schematic preview of the Dashboard Media player layout
// (Classic vs Side artwork) reflecting the active artwork style (Rounded,
// 90s Cassette, 2000s CD) and Plasma theme. Zero timers or animations.
ColumnLayout {
    id: root
    objectName: "dashboardMediaLayoutPreview"

    property string mediaLayout: "classic"
    property string artworkStyle: "rounded"
    property string layoutLabel: ""
    property string artworkLabel: ""
    property bool spectrumEnabled: true
    property bool spectrumMulticolor: true

    readonly property bool sideArtwork: root.mediaLayout === "sideArtwork"
    readonly property bool isCassette: root.artworkStyle === "cassette"
    readonly property bool isCd: root.artworkStyle === "cd"

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color ink: Kirigami.Theme.textColor

    RowLayout {
        Layout.fillWidth: true
        Label {
            text: qsTr("Preview")
            font: Kirigami.Theme.smallFont
        }
        Label {
            objectName: "dashboardMediaLayoutPreviewBadge"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            horizontalAlignment: Text.AlignRight
            text: [root.layoutLabel, root.artworkLabel].filter(value => value.length > 0).join(" · ")
            font: Kirigami.Theme.smallFont
            color: Qt.alpha(root.ink, 0.72)
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: player.implicitHeight + 2 * Kirigami.Units.largeSpacing
        radius: Kirigami.Units.cornerRadius * 1.5
        color: Qt.alpha(root.accent, 0.055)
        border.color: Qt.alpha(root.ink, 0.1)

        Rectangle {
            id: player
            anchors.centerIn: parent
            width: Math.min(parent.width - 2 * padding, Kirigami.Units.gridUnit * 21)
            readonly property int padding: Kirigami.Units.largeSpacing
            implicitHeight: grid.implicitHeight + 2 * padding
            radius: Kirigami.Units.cornerRadius * 1.5
            color: Kirigami.Theme.backgroundColor
            border.color: Qt.alpha(root.ink, 0.16)
            Accessible.ignored: true

            GridLayout {
                id: grid
                anchors.fill: parent
                anchors.margins: player.padding
                columns: 2
                columnSpacing: player.padding
                rowSpacing: Kirigami.Units.smallSpacing

                Canvas {
                    id: art
                    objectName: "dashboardMediaLayoutPreviewArtwork"
                    Layout.row: 0
                    Layout.column: 0
                    Layout.rowSpan: root.sideArtwork ? 2 : 1
                    Layout.alignment: Qt.AlignVCenter
                    readonly property int size: Math.round(Math.min(Math.max(220, player.width) * (root.sideArtwork ? 0.32 : 0.18),
                        Kirigami.Units.gridUnit * (root.sideArtwork ? 4.5 : 2.5)))
                    implicitWidth: root.isCassette ? Math.round(size * 1.18) : size
                    implicitHeight: root.isCassette ? Math.round(implicitWidth / 1.38) : size
                    readonly property string styleName: root.artworkStyle
                    readonly property color tint: root.accent
                    onStyleNameChanged: requestPaint()
                    onTintChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.save()
                        ctx.beginPath()
                        if (root.isCd) ctx.arc(width/2, height/2, width/2, 0, 2*Math.PI)
                        else ctx.roundedRect(0, 0, width, height, width/10, width/10)
                        ctx.clip()
                        const sky = ctx.createLinearGradient(0, 0, width*0.25, height)
                        sky.addColorStop(0, Qt.darker(tint, 1.6))
                        sky.addColorStop(0.5, Qt.lighter(tint, 1.5))
                        sky.addColorStop(0.78, "#ffc599")
                        ctx.fillStyle = sky
                        ctx.fillRect(0, 0, width, height)
                        function circle(x, y, radius, color) {
                            ctx.fillStyle = color
                            ctx.beginPath()
                            ctx.arc(x, y, radius, 0, 2*Math.PI)
                            ctx.fill()
                        }
                        circle(width*0.68, height*0.34, height*0.15, "#ffe7b6")
                        for (let i = 0; i < 3; ++i) {
                            ctx.beginPath()
                            ctx.moveTo(0, height)
                            for (let x = 0; x <= 12; ++x)
                                ctx.lineTo(width*x/12, height*(0.53 + 0.13*i + 0.09*Math.sin(x*0.7+i*2)))
                            ctx.lineTo(width, height)
                            ctx.fillStyle = Qt.darker(tint, 1.25 + i*0.75)
                            ctx.fill()
                        }
                        if (root.isCd) {
                            circle(width/2, height/2, width*0.17, "#99ffffff")
                            ctx.globalCompositeOperation = "destination-out"
                            circle(width/2, height/2, width*0.075, "white")
                        } else if (root.isCassette) {
                            ctx.fillStyle = "#da121725"
                            ctx.fillRect(0, height*0.32, width, height*0.40)
                            for (const x of [0.27, 0.73]) {
                                circle(width*x, height*0.52, height*0.126, "#f1ede4")
                                circle(width*x, height*0.52, height*0.066, "#262535")
                            }
                        }
                        ctx.restore()
                    }
                }

                ColumnLayout {
                    Layout.row: 0
                    Layout.column: 1
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        text: "Midnight Coast"
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: "Luna Norte"
                        font: Kirigami.Theme.smallFont
                        color: Qt.alpha(root.ink, 0.72)
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    objectName: "dashboardMediaLayoutPreviewControls"
                    Layout.row: 1
                    Layout.column: root.sideArtwork ? 1 : 0
                    Layout.columnSpan: root.sideArtwork ? 1 : 2
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Kirigami.Units.smallSpacing

                    Item {
                        id: spectrum
                        objectName: "dashboardMediaLayoutPreviewSpectrum"
                        visible: root.spectrumEnabled
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        readonly property int bars: Math.max(1, Math.floor(width / 5))
                        implicitHeight: Kirigami.Units.gridUnit
                        Repeater {
                            model: spectrum.bars
                            Rectangle {
                                required property int index
                                readonly property real t: index / spectrum.bars
                                x: index * (width + 1)
                                width: Math.max(0, (spectrum.width + 1) / spectrum.bars - 1)
                                height: spectrum.implicitHeight * (0.16 + 0.84 * Math.abs(
                                    Math.sin(t*12) * Math.cos(index*1.9)))
                                y: spectrum.implicitHeight - height
                                radius: width / 2
                                color: root.spectrumMulticolor
                                    ? Qt.hsla(0.60 - t * 0.59, 0.60, 0.48, 0.86) : root.accent
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 3
                        radius: height/2
                        color: Qt.alpha(root.ink, 0.17)
                        Rectangle {
                            width: parent.width * 0.42
                            height: parent.height
                            radius: height/2
                            color: root.accent
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: player.padding
                        Repeater {
                            model: ["media-skip-backward", "media-playback-pause", "media-skip-forward"]
                            Rectangle {
                                id: key
                                required property string modelData
                                required property int index
                                implicitHeight: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing
                                implicitWidth: index === 1 ? implicitHeight * 1.6 : implicitHeight
                                radius: height/2
                                color: index === 1 ? root.accent : "transparent"
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: Kirigami.Units.iconSizes.small
                                    height: width
                                    source: key.modelData
                                    color: key.index === 1 ? Kirigami.Theme.highlightedTextColor : root.ink
                                    isMask: true
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
