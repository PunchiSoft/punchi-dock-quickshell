// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// Shared notification icon primitive used by PunchiNotificationPopupCard and
// PunchiNotificationHistoryContent. Shows real app icons directly, falls back
// to a clean theme-derived initial monogram for apps without an icon (e.g. web
// apps), and keeps the underlying Kirigami.Icon with accurate isMask metadata
// so symbolic fallbacks, RTL mirroring, and existing tests stay intact.
Item {
    id: root
    property string appIcon: ""
    property bool appIconIsFile: false
    property string appName: ""
    property string iconObjectName: ""
    property int iconSize: Kirigami.Units.iconSizes.medium
    property bool monogramEnabled: true

    readonly property string trimmedIcon: String(root.appIcon || "").trim()
    readonly property bool hasAppIcon: root.trimmedIcon.length > 0
    readonly property bool iconIsSymbolic: !root.hasAppIcon
        || (!root.appIconIsFile && root.trimmedIcon.endsWith("-symbolic"))
    readonly property string trimmedAppName: String(root.appName || "").trim()
    readonly property string monogramText: {
        if (!root.monogramEnabled || root.hasAppIcon || root.trimmedAppName.length === 0)
            return ""
        const first = Array.from(root.trimmedAppName)[0] || ""
        const isDigit = first.length === 1 && first >= "0" && first <= "9"
        const isLetter = first.toLocaleUpperCase() !== first.toLocaleLowerCase()
        if (!isDigit && !isLetter)
            return ""
        return first.toLocaleUpperCase()
    }
    readonly property bool showingMonogram: root.monogramText.length > 0

    readonly property color monogramAccent: {
        const key = root.trimmedAppName.toLowerCase()
        let hash = 0
        for (let i = 0; i < key.length; ++i)
            hash = ((hash * 31) + key.charCodeAt(i)) | 0
        const palette = [
            Kirigami.Theme.highlightColor,
            Kirigami.Theme.positiveTextColor,
            Kirigami.Theme.neutralTextColor,
            Kirigami.Theme.activeTextColor,
            Kirigami.Theme.visitedLinkColor
        ]
        return palette[Math.abs(hash) % palette.length]
    }

    implicitWidth: root.iconSize
    implicitHeight: root.iconSize
    Accessible.ignored: true

    Kirigami.Icon {
        id: iconGlyph
        objectName: root.iconObjectName
        anchors.fill: parent
        visible: !root.showingMonogram
        source: root.hasAppIcon ? root.trimmedIcon : "notifications-symbolic"
        fallback: "notifications-symbolic"
        isMask: root.iconIsSymbolic
        color: Kirigami.Theme.textColor
        Accessible.ignored: true
    }

    Rectangle {
        id: monogramBadge
        objectName: root.iconObjectName.length > 0 ? root.iconObjectName + "-monogram" : ""
        anchors.fill: parent
        visible: root.showingMonogram
        radius: Math.max(Kirigami.Units.cornerRadius, Math.round(root.iconSize * 0.28))
        color: Kirigami.ColorUtils.linearInterpolation(
            Kirigami.Theme.backgroundColor, root.monogramAccent, 0.22)
        border.width: 1
        border.color: Kirigami.ColorUtils.linearInterpolation(
            Kirigami.Theme.backgroundColor, root.monogramAccent, 0.36)
        Accessible.ignored: true

        Label {
            anchors.centerIn: parent
            text: root.monogramText
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: Math.max(12, Math.round(root.iconSize * 0.48))
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
            Accessible.ignored: true
        }
    }
}
