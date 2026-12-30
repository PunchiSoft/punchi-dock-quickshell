// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Labeled settings row with a responsive segmented radio-button group that
// stacks below the label in narrow windows or enlarged text.
ItemDelegate {
    id: root
    property var options: []
    property int currentIndex: 0
    property string controlObjectName: ""
    property string iconSource: ""
    property string iconFallback: "application-x-executable"
    property bool iconIsMask: false
    property bool reserveIconSlot: false
    property bool mutedOverride: false
    property bool showSeparator: true
    property string toolTipText: ""
    signal activated(int index)

    readonly property bool hasIcon: root.iconSource.length > 0
    readonly property bool isBitmapIcon: root.iconSource.startsWith("data:")
        || root.iconSource.startsWith("file:")
        || root.iconSource.startsWith("/")
    readonly property bool stacked: root.availableWidth > 0
        && root.availableWidth < (labelRow.implicitWidth + groupBox.implicitWidth + Kirigami.Units.largeSpacing)
    readonly property color hairlineColor: Qt.rgba(Kirigami.Theme.textColor.r,
        Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.16)

    objectName: "settingsSegmentedRow"
    hoverEnabled: false
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 2.4,
        implicitContentHeight + topPadding + bottomPadding)

    ButtonGroup {
        id: segmentGroup
        exclusive: true
    }

    contentItem: GridLayout {
        columns: root.stacked ? 1 : 2
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        RowLayout {
            id: labelRow
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: Kirigami.Units.smallSpacing

            Item {
                objectName: root.controlObjectName ? root.controlObjectName + "-icon" : ""
                visible: root.hasIcon || root.reserveIconSlot
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true

                Image {
                    id: bitmapIcon
                    anchors.fill: parent
                    visible: root.hasIcon && root.isBitmapIcon
                        && (status === Image.Ready || status === Image.Loading)
                    source: root.hasIcon && root.isBitmapIcon ? root.iconSource : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    cache: !root.iconSource.startsWith("data:")
                    sourceSize: root.iconSource.startsWith("data:")
                        ? Qt.size(-1, -1)
                        : Qt.size(Kirigami.Units.iconSizes.smallMedium * 2,
                            Kirigami.Units.iconSizes.smallMedium * 2)
                    asynchronous: true
                }

                Kirigami.Icon {
                    anchors.fill: parent
                    visible: root.hasIcon && !bitmapIcon.visible
                    source: root.hasIcon && !root.isBitmapIcon ? root.iconSource : root.iconFallback
                    fallback: root.iconFallback
                    isMask: root.iconIsMask
                    color: root.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                }
            }

            Label {
                id: labelItem
                objectName: "settingsRowLabel"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font: root.font
                color: root.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
            }
        }

        Rectangle {
            id: groupBox
            objectName: root.controlObjectName
            readonly property int currentIndex: root.currentIndex
            Layout.fillWidth: root.stacked
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: segmentRow.implicitWidth + 4
            implicitHeight: segmentRow.implicitHeight + 4
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
            opacity: root.mutedOverride ? 0.72 : 1.0
            Accessible.role: Accessible.Grouping
            Accessible.name: root.text
            ToolTip.text: root.toolTipText
            ToolTip.visible: root.toolTipText.length > 0 && (groupHover.hovered || groupBox.activeFocus)
            HoverHandler {
                id: groupHover
                blocking: false
            }

            RowLayout {
                id: segmentRow
                anchors.fill: parent
                anchors.margins: 2
                spacing: 2

                Repeater {
                    id: segmentRepeater
                    model: root.options
                    delegate: Button {
                        id: segBtn
                        required property string modelData
                        required property int index
                        readonly property bool focusVisible: segBtn.activeFocus && segBtn.Window.active

                        objectName: root.controlObjectName
                            ? root.controlObjectName + "-option-" + segBtn.index : ""
                        ButtonGroup.group: segmentGroup
                        checkable: true
                        checked: segBtn.index === root.currentIndex
                        focusPolicy: segBtn.checked ? Qt.StrongFocus : Qt.ClickFocus
                        hoverEnabled: true
                        Layout.fillWidth: root.stacked
                        padding: Kirigami.Units.smallSpacing
                        leftPadding: Kirigami.Units.mediumSpacing
                        rightPadding: Kirigami.Units.mediumSpacing
                        font: Kirigami.Theme.smallFont
                        text: segBtn.modelData
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: root.text + ": " + segBtn.modelData
                        Accessible.checked: segBtn.checked
                        onClicked: root.activated(segBtn.index)

                        Keys.onLeftPressed: event => {
                            const prev = segBtn.index > 0 ? segmentRepeater.itemAt(segBtn.index - 1) : null
                            if (prev) {
                                prev.forceActiveFocus(Qt.TabFocusReason)
                                event.accepted = true
                            } else {
                                event.accepted = false
                            }
                        }
                        Keys.onRightPressed: event => {
                            const next = segBtn.index + 1 < segmentRepeater.count
                                ? segmentRepeater.itemAt(segBtn.index + 1) : null
                            if (next) {
                                next.forceActiveFocus(Qt.TabFocusReason)
                                event.accepted = true
                            } else {
                                event.accepted = false
                            }
                        }

                        contentItem: Label {
                            text: segBtn.text
                            font: segBtn.font
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: root.stacked ? Text.WordWrap : Text.NoWrap
                            color: !segBtn.enabled
                                ? Kirigami.Theme.disabledTextColor
                                : Kirigami.Theme.textColor
                        }

                        background: Rectangle {
                            radius: Math.max(2, Kirigami.Units.cornerRadius - 1)
                            color: segBtn.checked
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                                : (segBtn.hovered
                                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.10)
                                    : "transparent")
                            border.width: segBtn.focusVisible ? 2 : (segBtn.checked ? 1 : 0)
                            border.color: Kirigami.Theme.highlightColor
                        }
                    }
                }
            }
        }
    }

    background: Item {
        Rectangle {
            objectName: "settingsRowSeparator"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.leftPadding
            anchors.rightMargin: root.rightPadding
            height: 1
            visible: root.showSeparator
            color: root.hairlineColor
        }
    }
}
