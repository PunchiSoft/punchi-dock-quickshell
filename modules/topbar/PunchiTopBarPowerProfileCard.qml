// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiPowerProfileColors.js" as PowerProfileColors

// Dashboard card exposing KDE Plasma power profiles (Power Saver / Balanced /
// Performance) along with the live KGlobalAccel cycle-profile shortcut keycaps.
PunchiTopBarSection {
    id: root
    property var energy: null
    property string shortcutText: ""
    property bool colorEnabled: true
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    property bool compactIconsOnly: false
    property bool reducedMotion: false

    signal settingsRequested()

    objectName: "clockDashboardPowerCard"
    padding: Kirigami.Units.mediumSpacing
    spacing: Kirigami.Units.smallSpacing
    color: root.cardTinted
        ? Qt.alpha(root.activeAccentColor, 0.12)
        : Qt.alpha(Kirigami.Theme.alternateBackgroundColor, 0.55)
    border.color: root.cardTinted
        ? Qt.alpha(root.activeAccentColor, 0.35)
        : Qt.alpha(Kirigami.Theme.textColor, 0.07)

    readonly property var profiles: root.energy && root.energy.powerProfilesAvailable
        && Array.isArray(root.energy.profiles)
        ? root.energy.profiles : []
    readonly property string activeProfile: root.energy && root.energy.activeProfile
        ? String(root.energy.activeProfile) : ""
    readonly property int activeIndex: {
        for (let i = 0; i < root.profiles.length; ++i) {
            if (root.profiles[i] && root.profiles[i].id === root.activeProfile)
                return i
        }
        return -1
    }
    readonly property string activeProfileLabel: root.activeIndex >= 0
        && root.profiles[root.activeIndex] && root.profiles[root.activeIndex].label
        ? String(root.profiles[root.activeIndex].label) : ""
    readonly property string activeColorId: PowerProfileColors.colorIdForProfile(
        root.activeProfile, root.colorEnabled,
        root.powerSaverColor, root.balancedColor, root.performanceColor)
    readonly property bool activeTinted: PowerProfileColors.hasTint(root.activeColorId)
    readonly property bool cardTinted: root.colorEnabled && root.activeIndex >= 0
    readonly property color activeAccentColor: PowerProfileColors.resolveThemeColor(
        root.activeColorId, Kirigami.Theme)

    function iconForProfile(profileId: string): string {
        if (profileId === "power-saver")
            return "battery-profile-powersave-symbolic"
        if (profileId === "performance")
            return "battery-profile-performance-symbolic"
        return "battery-profile-balanced-symbolic"
    }

    onActiveProfileChanged: {
        if (root.visible && root.shortcutText.length > 0 && !root.reducedMotion)
            shortcutCaps.triggerPulse()
    }

    RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        readonly property real availableHeaderWidth: Math.max(0,
            headerRow.width
            - headerIcon.Layout.preferredWidth
            - (shortcutBadgeWrap.visible ? shortcutBadgeWrap.implicitWidth + headerRow.spacing : 0)
            - powerSettingsBtn.implicitWidth
            - headerRow.spacing * 2)
        readonly property string fullCompactHeaderText: qsTr("Power profile · %1").arg(root.activeProfileLabel)
        readonly property bool fullCompactHeaderFits: !root.compactIconsOnly
            || root.activeProfileLabel.length === 0
            || headerMetrics.advanceWidth(headerRow.fullCompactHeaderText) <= headerRow.availableHeaderWidth

        FontMetrics {
            id: headerMetrics
            font.family: Kirigami.Theme.smallFont.family
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
        }

        Kirigami.Icon {
            id: headerIcon
            objectName: "clockDashboardPowerHeaderIcon"
            source: root.iconForProfile(root.activeProfile)
            fallback: root.activeProfile === "balanced" || root.activeIndex < 0 ? "speedometer" : ""
            isMask: true
            color: root.activeIndex >= 0
                ? (root.activeTinted ? root.activeAccentColor : Kirigami.Theme.textColor)
                : Kirigami.Theme.disabledTextColor
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Layout.alignment: Qt.AlignVCenter
            Accessible.ignored: true
        }

        Label {
            id: powerHeaderLabel
            objectName: "clockDashboardPowerHeaderLabel"
            text: root.compactIconsOnly && root.activeProfileLabel.length > 0
                ? (headerRow.fullCompactHeaderFits
                    ? headerRow.fullCompactHeaderText
                    : root.activeProfileLabel)
                : qsTr("Power profile")
            font.family: Kirigami.Theme.smallFont.family
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
            textFormat: Text.PlainText
            Accessible.name: root.compactIconsOnly && root.activeProfileLabel.length > 0
                ? qsTr("Power profile: %1").arg(root.activeProfileLabel)
                : text

            HoverHandler {
                id: headerLabelHover
            }

            PunchiBalloonTooltip {
                objectName: "clockDashboardPowerHeaderTooltip"
                targetItem: powerHeaderLabel
                text: root.compactIconsOnly && root.activeProfileLabel.length > 0
                    ? qsTr("Power profile: %1").arg(root.activeProfileLabel)
                    : powerHeaderLabel.text
                textFormat: Text.PlainText
                visible: headerLabelHover.hovered
                    && root.compactIconsOnly
                    && root.activeProfileLabel.length > 0
                    && (!headerRow.fullCompactHeaderFits || powerHeaderLabel.truncated)
            }
        }

        Item {
            id: shortcutBadgeWrap
            visible: root.shortcutText.length > 0
            implicitWidth: shortcutCaps.implicitWidth
            implicitHeight: shortcutCaps.implicitHeight
            Layout.alignment: Qt.AlignVCenter

            PunchiShortcutKeycaps {
                id: shortcutCaps
                shortcutText: root.shortcutText
                shortcutObjectName: "clockDashboardPowerShortcut"
                activeEnabled: !!(root.energy && root.energy.powerProfilesAvailable)
            }

            HoverHandler {
                id: shortcutHover
            }

            PunchiBalloonTooltip {
                objectName: "clockDashboardPowerShortcutTooltip"
                targetItem: shortcutBadgeWrap
                text: qsTr("KDE shortcut: %1").arg(root.shortcutText)
                visible: shortcutHover.hovered && root.shortcutText.length > 0
            }
        }

        ToolButton {
            id: powerSettingsBtn
            objectName: "clockDashboardPowerSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            Accessible.name: qsTr("Power Management settings")
            PunchiBalloonTooltip {
                objectName: "clockDashboardPowerSettingsTooltip"
                targetItem: powerSettingsBtn
                text: qsTr("Power Management settings")
                visible: powerSettingsBtn.hovered
            }
            onClicked: root.settingsRequested()
        }
    }

    Rectangle {
        id: selectorShell
        objectName: "clockDashboardPowerSelector"
        visible: root.profiles.length > 0
        Layout.fillWidth: true
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.9, selectorRow.implicitHeight + 4)
        radius: Kirigami.Units.cornerRadius * 1.3
        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        readonly property real segmentWidth: root.profiles.length > 0
            ? Math.max(0, (selectorShell.width - 4) / root.profiles.length) : 0
        readonly property Item activeButton: {
            void(root.profiles)
            void(selectorRow.width)
            void(segmentRepeater.count)
            return root.activeIndex >= 0 && root.activeIndex < segmentRepeater.count
                ? segmentRepeater.itemAt(root.activeIndex) : null
        }

        Rectangle {
            id: selectorThumb
            objectName: "clockDashboardPowerThumb"
            visible: root.activeIndex >= 0 && width > 0
            y: selectorShell.activeButton
                ? selectorRow.y + selectorShell.activeButton.y : 2
            x: selectorShell.activeButton
                ? selectorRow.x + selectorShell.activeButton.x
                : 2 + Math.max(0, root.activeIndex) * selectorShell.segmentWidth
            width: selectorShell.activeButton && selectorShell.activeButton.width > 0
                ? selectorShell.activeButton.width : selectorShell.segmentWidth
            height: selectorShell.activeButton && selectorShell.activeButton.height > 0
                ? selectorShell.activeButton.height : Math.max(0, selectorShell.height - 4)
            radius: Math.max(2, Kirigami.Units.cornerRadius)
            color: Qt.alpha(root.activeAccentColor, root.activeTinted ? 0.20 : 0.12)
            border.width: 1
            border.color: Qt.alpha(root.activeAccentColor, root.activeTinted ? 0.60 : 0.32)

            Behavior on x {
                enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
                NumberAnimation {
                    duration: Kirigami.Units.shortDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: PunchiMotion.move
                }
            }
        }

        RowLayout {
            id: selectorRow
            anchors.fill: parent
            anchors.margins: 2
            spacing: 0

            Repeater {
                id: segmentRepeater
                model: root.profiles
                delegate: ToolButton {
                    id: segmentBtn
                    required property var modelData
                    readonly property bool isCurrent: root.activeProfile === modelData.id
                    objectName: "clockDashboardPowerProfile-" + modelData.id
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    leftPadding: 4
                    rightPadding: 4
                    topPadding: 2
                    bottomPadding: 2
                    checkable: true
                    checked: isCurrent
                    enabled: !!(root.energy && !root.energy.profilePending
                        && modelData.known && !modelData.inhibited)
                    hoverEnabled: true
                    text: modelData.label
                    icon.name: root.iconForProfile(modelData.id)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: isCurrent
                    onClicked: if (root.energy) root.energy.setProfile(modelData.id)

                    contentItem: RowLayout {
                        spacing: 3
                        Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                        Kirigami.Icon {
                            objectName: "clockDashboardPowerProfileIcon-" + segmentBtn.modelData.id
                            source: segmentBtn.icon.name
                            fallback: segmentBtn.modelData.id === "balanced" ? "speedometer" : ""
                            isMask: true
                            implicitWidth: root.compactIconsOnly
                                ? Kirigami.Units.iconSizes.small
                                : Math.round(Kirigami.Units.iconSizes.small * 0.85)
                            implicitHeight: implicitWidth
                            color: segmentBtn.isCurrent
                                ? root.activeAccentColor
                                : (segmentBtn.enabled ? Kirigami.Theme.disabledTextColor
                                    : Qt.alpha(Kirigami.Theme.disabledTextColor, 0.5))
                            Layout.alignment: Qt.AlignVCenter
                            Accessible.ignored: true
                        }
                        Label {
                            objectName: "clockDashboardPowerProfileLabel-" + segmentBtn.modelData.id
                            visible: !root.compactIconsOnly
                            text: segmentBtn.text
                            font.family: Kirigami.Theme.smallFont.family
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.weight: segmentBtn.isCurrent ? Font.DemiBold : Font.Normal
                            color: segmentBtn.isCurrent
                                ? Kirigami.Theme.textColor
                                : (segmentBtn.hovered && segmentBtn.enabled
                                    ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            Layout.maximumWidth: Math.max(0, segmentBtn.width - Kirigami.Units.iconSizes.small - 6)
                            Layout.alignment: Qt.AlignVCenter
                        }
                        Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                    }

                    PunchiBalloonTooltip {
                        objectName: "clockDashboardPowerProfileTooltip-" + segmentBtn.modelData.id
                        targetItem: segmentBtn
                        text: segmentBtn.modelData.label
                        visible: segmentBtn.hovered
                    }

                    background: Rectangle {
                        radius: Math.max(2, Kirigami.Units.cornerRadius)
                        color: "transparent"
                        border.width: segmentBtn.visualFocus ? 1 : 0
                        border.color: Kirigami.Theme.focusColor
                    }
                }
            }
        }
    }

    Label {
        objectName: "clockDashboardPowerUnavailable"
        visible: root.profiles.length === 0
        text: root.energy && root.energy.tlpInstalled
            ? qsTr("Power profiles are unavailable while TLP is installed.")
            : qsTr("Power profiles unavailable")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        textFormat: Text.PlainText
    }

    Label {
        objectName: "clockDashboardPowerNote"
        readonly property string noteText: root.energy
            ? (root.energy.profileError !== ""
                ? root.energy.profileError
                : (root.energy.performanceInhibitedReason !== ""
                    ? qsTr("Performance mode unavailable: %1").arg(root.energy.performanceInhibitedReason)
                    : (root.energy.performanceDegradedReason !== ""
                        ? qsTr("Performance mode degraded: %1").arg(root.energy.performanceDegradedReason)
                        : "")))
            : ""
        visible: noteText.length > 0 && root.profiles.length > 0
        text: noteText
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.neutralTextColor
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        textFormat: Text.PlainText
    }
}
