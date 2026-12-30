// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami

// Shared artwork frame for the Media tab supporting three modes inside a fixed
// Kirigami.Units slot: rounded default cover, 90s cassette with animated tape
// reels, and rotating 2000s printed CD clipped with Kirigami analytic SDF.
Item {
    id: root
    property string artwork: ""
    property string album: ""
    property string artworkStyle: "rounded"
    property bool playing: false
    property bool active: true
    property bool reducedMotion: false
    property color centerCutoutColor: Kirigami.Theme.backgroundColor
    property real scaleFactor: 1.0

    readonly property bool isCassette: root.artworkStyle === "cassette"
    readonly property bool isCd: root.artworkStyle === "cd"
    readonly property bool isRounded: !root.isCassette && !root.isCd
    readonly property bool hasArtwork: cover.status === Image.Ready
    readonly property real effectiveScale: Math.max(1.0, root.scaleFactor)
    readonly property real cassetteScale: Math.min(root.effectiveScale, 1.3)
    readonly property real discSize: Math.round(Kirigami.Units.gridUnit * 4.5 * root.effectiveScale)
    readonly property real stickerWidth: Math.round(root.width - Kirigami.Units.smallSpacing * 2)
    readonly property real stickerHeight: Math.round(root.height * 0.72)

    objectName: "clockMediaArtworkContainer"
    implicitWidth: root.effectiveScale > 1.01
        ? (root.isCassette ? Math.round(Kirigami.Units.gridUnit * 6.2 * root.cassetteScale) : root.discSize)
        : Math.round(Kirigami.Units.gridUnit * 6.2)
    implicitHeight: root.isCassette
        ? Math.round(Kirigami.Units.gridUnit * 4.5 * root.cassetteScale)
        : root.discSize

    component CassetteReel: Kirigami.ShadowedRectangle {
        id: reel
        property int spinDuration: 4200
        readonly property real hubSize: Math.max(14, Math.min(tapeWindow.height - 6, Math.round(Kirigami.Units.gridUnit * 1.3)))
        Layout.preferredWidth: hubSize
        Layout.preferredHeight: hubSize
        Layout.alignment: Qt.AlignVCenter
        radius: width / 2
        color: Kirigami.Theme.neutralTextColor
        border.width: 2
        border.color: Kirigami.Theme.textColor

        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: reel.spinDuration
            loops: Animation.Infinite
            running: root.active && root.playing && !root.reducedMotion && root.isCassette
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.max(6, Math.round(parent.width * 0.45))
            height: width
            radius: width / 2
            color: Kirigami.Theme.backgroundColor
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(4, Math.round(parent.width * 0.72))
            height: 2
            color: Kirigami.Theme.backgroundColor
        }
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: Math.max(4, Math.round(parent.height * 0.72))
            color: Kirigami.Theme.backgroundColor
        }
    }

    // Cassette outer housing (mode === "cassette")
    Rectangle {
        id: cassetteHousing
        objectName: "clockMediaCassetteHousing"
        anchors.fill: parent
        visible: root.isCassette
        radius: Kirigami.Units.cornerRadius * 1.5
        color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.textColor, 0.14))
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)

        // Bottom trapezoid tape-head recess
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.5))
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(parent.width * 0.68)
            height: Math.max(4, Math.round(Kirigami.Units.smallSpacing * 1.1))
            radius: Math.max(2, Kirigami.Units.cornerRadius * 0.5)
            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
        }
    }

    // Fixed un-rotated artwork slot: only the interior disc content rotates while
    // Kirigami.ShadowedTexture clips the contour and outer rim in one SDF pass.
    Item {
        id: artSlot
        width: root.isCassette ? root.stickerWidth : root.discSize
        height: root.isCassette ? root.stickerHeight : root.discSize
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.isCassette ? Math.round(Kirigami.Units.smallSpacing) : Math.round((parent.height - height) / 2)

        Item {
            id: artContent
            anchors.fill: parent
            clip: true

            Rectangle {
                anchors.fill: parent
                color: root.isCd
                    ? Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.16))
                    : Qt.alpha(Kirigami.Theme.textColor, 0.10)
            }

            // Rotating artwork layer (only spins in CD mode; outer SDF stays pixel-locked)
            Item {
                id: artLayer
                objectName: "clockMediaArtworkLayer"
                anchors.fill: parent
                rotation: 0

                NumberAnimation on rotation {
                    id: cdSpin
                    from: 0
                    to: 360
                    duration: 9000
                    loops: Animation.Infinite
                    running: root.active && root.playing && !root.reducedMotion && root.isCd
                }

                onVisibleChanged: if (!root.isCd) rotation = 0
                Connections {
                    target: root
                    function onIsCdChanged() {
                        if (!root.isCd)
                            artLayer.rotation = 0
                    }
                }

                Image {
                    id: cover
                    objectName: "clockMediaArtwork"
                    anchors.fill: parent
                    source: root.active ? root.artwork : ""
                    sourceSize: Qt.size(
                        Math.ceil(Kirigami.Units.gridUnit * 7 * Math.max(1, Screen.devicePixelRatio)),
                        Math.ceil(Kirigami.Units.gridUnit * 7 * Math.max(1, Screen.devicePixelRatio)))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    antialiasing: true
                    visible: root.hasArtwork
                    opacity: root.isCassette ? 0.90 : 1.0
                    Accessible.ignored: true
                }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: root.isCassette ? -Math.round(Kirigami.Units.smallSpacing) : 0
                    width: Kirigami.Units.iconSizes.large
                    height: width
                    source: "audio-x-generic"
                    visible: !root.hasArtwork
                    opacity: root.isCassette ? 0.45 : 0.85
                    Accessible.ignored: true
                }

                // Subtle printed CD holographic tint & concentric groove rings inside rotating disc
                Item {
                    anchors.fill: parent
                    visible: root.isCd

                    Rectangle {
                        anchors.fill: parent
                        opacity: root.hasArtwork ? 0.24 : 0.45
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.55) }
                            GradientStop { position: 0.5; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.45) }
                        }
                    }

                    Repeater {
                        model: [0.88, 0.72, 0.54]
                        delegate: Kirigami.ShadowedRectangle {
                            required property real modelData
                            anchors.centerIn: parent
                            width: Math.round(parent.width * modelData)
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                        }
                    }
                }
            }

            // Non-rotating specular sheen inside the SDF clip so highlights stay still while disc spins
            Rectangle {
                anchors.fill: parent
                visible: root.isCd
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                    GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.03) }
                    GradientStop { position: 0.58; color: "transparent" }
                    GradientStop { position: 0.85; color: Qt.rgba(1, 1, 1, 0.03) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.10) }
                }
            }
        }

        ShaderEffectSource {
            id: artTexture
            sourceItem: artContent
            hideSource: true
            smooth: true
            mipmap: true
            textureSize: Qt.size(
                Math.max(1, Math.ceil(artSlot.width * Math.max(1, Screen.devicePixelRatio))),
                Math.max(1, Math.ceil(artSlot.height * Math.max(1, Screen.devicePixelRatio))))
        }

        Kirigami.ShadowedTexture {
            id: artSurface
            anchors.fill: parent
            source: artTexture
            color: "transparent"
            radius: root.isCd
                ? width / 2
                : (root.isCassette ? Kirigami.Units.cornerRadius : Kirigami.Units.cornerRadius * 2)
            border.width: root.isCd ? 1.5 : (root.isRounded ? 1 : 0)
            border.color: root.isCd
                ? Qt.alpha(Kirigami.Theme.textColor, 0.28)
                : Qt.alpha(Kirigami.Theme.textColor, 0.18)
        }
    }

    // Cassette top label + spinning dual-reel tape window
    Item {
        id: cassetteOverlay
        objectName: "clockMediaCassetteOverlay"
        visible: root.isCassette
        anchors.fill: artSlot

        Rectangle {
            id: labelStrip
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))
            height: Math.max(labelRow.implicitHeight + 2, Math.round(Kirigami.Units.gridUnit * 0.8))
            radius: Math.max(2, Kirigami.Units.cornerRadius * 0.5)
            color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.neutralTextColor, 0.16))
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.24)

            RowLayout {
                id: labelRow
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 4

                Label {
                    objectName: "clockMediaCassetteLabel"
                    text: root.album.length > 0 ? qsTr("SIDE A · %1").arg(root.album) : qsTr("SIDE A")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Math.max(6, Kirigami.Theme.smallFont.pointSize - 2)
                    font.weight: Font.Bold
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    textFormat: Text.PlainText
                }

                Label {
                    text: qsTr("90′")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Math.max(6, Kirigami.Theme.smallFont.pointSize - 2)
                    font.weight: Font.Bold
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
            }
        }

        Rectangle {
            id: tapeWindow
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.max(3, Math.round(Kirigami.Units.smallSpacing * 0.75))
            height: Math.round(parent.height * 0.50)
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.88)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.26)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Kirigami.Units.smallSpacing * 1.2)
                anchors.rightMargin: Math.round(Kirigami.Units.smallSpacing * 1.2)
                spacing: Kirigami.Units.smallSpacing

                CassetteReel {
                    objectName: "clockMediaCassetteLeftReel"
                    spinDuration: 4200
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(6, Math.round(tapeWindow.height * 0.46))
                    Layout.alignment: Qt.AlignVCenter
                    radius: 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                }

                CassetteReel {
                    objectName: "clockMediaCassetteRightReel"
                    spinDuration: 5000
                }
            }
        }
    }

    // Crisp SDF central acrylic ring and spindle cutout for CD mode
    Item {
        id: cdOverlay
        objectName: "clockMediaCdOverlay"
        visible: root.isCd
        anchors.fill: artSlot

        Kirigami.ShadowedRectangle {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.30)
            height: width
            radius: width / 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
            border.width: 1.5
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.36)

            Kirigami.ShadowedRectangle {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.48)
                height: width
                radius: width / 2
                color: root.centerCutoutColor
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.32)
            }
        }
    }
}
