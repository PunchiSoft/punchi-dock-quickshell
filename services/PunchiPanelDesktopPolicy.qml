// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Panel-only virtual desktop and activity visibility. Unknown KDE state keeps
// the bar visible, matching the dock policy.
QtObject {
    id: root
    required property var settings
    required property var runningApplications
    readonly property bool available: root.runningApplications !== null
        && root.runningApplications !== undefined && root.runningApplications.available === true
    readonly property string currentDesktopId: {
        if (!root.available) return ""
        for (const desktop of root.runningApplications.virtualDesktops || [])
            if (desktop && desktop.current === true) return String(desktop.id)
        return ""
    }
    readonly property string currentActivityId: {
        if (!root.available) return ""
        for (const activity of root.runningApplications.activities || [])
            if (activity && activity.current === true) return String(activity.id)
        return ""
    }
    readonly property bool desktopAllowed: {
        if (!root.available || root.settings.topBarDesktopMode !== "selected") return true
        if (root.currentDesktopId.length === 0) return true
        return (root.settings.topBarSelectedDesktops || []).indexOf(root.currentDesktopId) >= 0
    }
    readonly property bool activityAllowed: {
        if (!root.available || root.settings.topBarActivityMode !== "selected") return true
        if (root.currentActivityId.length === 0) return true
        return (root.settings.topBarSelectedActivities || []).indexOf(root.currentActivityId) >= 0
    }
    readonly property bool allowed: desktopAllowed && activityAllowed
}
