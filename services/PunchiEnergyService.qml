// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Read-only Energy and battery model backed by KDE PowerDevil and UPower.
// Unknown profiles, missing battery health and absent providers stay explicitly
// unavailable rather than being filled with placeholder values.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: root.provider !== null
        && root.provider.available === true
    readonly property bool powerDevilAvailable: root.provider !== null
        && root.provider.powerDevilAvailable === true
    readonly property bool upowerAvailable: root.provider !== null
        && root.provider.upowerAvailable === true
    readonly property bool powerProfilesDaemonAvailable: root.provider !== null
        && root.provider.powerProfilesDaemonAvailable === true
    readonly property bool powerProfilesAvailable: root.provider !== null
        && root.provider.powerProfilesAvailable === true
    readonly property bool batteriesAvailable: root.provider !== null
        && root.provider.upowerAvailable === true
        && root.provider.batteriesValid === true
    readonly property bool valid: root.batteriesAvailable || root.powerProfilesAvailable
    readonly property string lastError: root.provider !== null
        ? String(root.provider.lastError || "") : ""

    readonly property bool tlpInstalled: root.provider !== null
        && root.provider.tlpInstalled === true
    readonly property string performanceInhibitedReason: root.powerProfilesAvailable
        ? String(root.provider.performanceInhibitedReason || "") : ""
    readonly property string performanceDegradedReason: root.powerProfilesAvailable
        ? String(root.provider.performanceDegradedReason || "") : ""
    readonly property var profileHolds: root.powerProfilesAvailable
        && root.isList(root.provider.profileHolds) ? root.provider.profileHolds : []
    readonly property bool profilePending: root.powerProfilesAvailable
        && root.provider.profilePending === true
    readonly property string profileError: root.provider !== null
        ? String(root.provider.profileError || "") : ""

    readonly property var profiles: {
        if (!root.powerProfilesAvailable || !root.isList(root.provider.profileChoices))
            return []
        const list = []
        const choices = root.provider.profileChoices
        for (let i = 0; i < choices.length; ++i) {
            const id = String(choices[i] || "")
            if (!id) continue
            const known = root.isKnownProfile(id)
            list.push({
                id: id,
                known: known,
                label: known ? root.profileLabel(id) : qsTr("Unavailable"),
                inhibited: id === "performance" && root.performanceInhibitedReason !== ""
            })
        }
        return list
    }

    readonly property string activeProfile: {
        if (!root.powerProfilesAvailable) return ""
        const current = String(root.provider.currentProfile || "")
        if (!root.isKnownProfile(current)) return ""
        for (const item of root.profiles) {
            if (item.id === current) return current
        }
        return ""
    }
    readonly property bool activeProfileValid: root.activeProfile !== ""
    readonly property string activeProfileLabel: root.activeProfileValid
        ? root.profileLabel(root.activeProfile) : qsTr("Unavailable")

    readonly property string configuredProfile: root.powerProfilesAvailable
        ? String(root.provider.configuredProfile || "") : ""
    readonly property string defaultProfile: root.isKnownProfile(root.configuredProfile)
        ? root.configuredProfile : "balanced"
    readonly property bool isInDefaultProfile: !root.activeProfileValid
        || root.activeProfile === root.defaultProfile

    readonly property bool hasBatteries: root.batteriesAvailable
        && root.provider.hasBatteries === true
    readonly property bool hasInternalBatteries: root.batteriesAvailable
        && root.provider.hasInternalBatteries === true
    readonly property bool hasCumulative: root.batteriesAvailable
        && root.provider.hasCumulative === true
    readonly property bool pluggedIn: root.batteriesAvailable
        ? root.provider.pluggedIn === true : false
    readonly property bool percentKnown: root.batteriesAvailable && root.hasCumulative
        && root.provider.percentKnown === true && Number(root.provider.percent) >= 0
    readonly property int percent: root.percentKnown ? Number(root.provider.percent) : -1
    readonly property string percentText: root.percentKnown
        ? qsTr("%1%").arg(root.percent) : qsTr("Unavailable")

    readonly property string chargeState: {
        if (!root.batteriesAvailable || !root.hasCumulative) return "unknown"
        const raw = String(root.provider.chargeState || "unknown")
        if (raw === "charging" || raw === "discharging"
            || raw === "fullyCharged" || raw === "notCharging") {
            return raw
        }
        return "unknown"
    }
    readonly property string chargeStateLabel: root.chargeStateText(root.chargeState)

    readonly property bool healthKnown: root.batteriesAvailable && root.hasCumulative
        && root.provider.healthKnown === true && Number(root.provider.healthPercent) > 0
    readonly property int healthPercent: root.healthKnown
        ? Number(root.provider.healthPercent) : -1
    readonly property string healthText: root.healthKnown
        ? qsTr("%1%").arg(root.healthPercent) : qsTr("Unavailable")

    readonly property real remainingMsec: root.batteriesAvailable && root.hasCumulative
        ? Number(root.provider.remainingMsec) : -1
    readonly property int chargeStartThreshold: root.provider !== null
        ? Number(root.provider.chargeStartThreshold) : -1
    readonly property int chargeStopThreshold: root.provider !== null
        ? Number(root.provider.chargeStopThreshold) : -1
    readonly property bool hasChargeLimit: root.chargeStopThreshold > 0
        && root.chargeStopThreshold < 100
    readonly property bool conservationModeEnabled: root.provider !== null
        && root.provider.conservationModeEnabled === true

    readonly property bool lidPresent: root.available && root.provider.lidPresent === true
    readonly property bool inhibitsLidAction: root.powerDevilAvailable
        && root.provider.inhibitsLidAction === true
    readonly property bool hasAnyInhibition: root.powerDevilAvailable
        && root.provider.hasAnyInhibition === true
    readonly property var requestedInhibitions: root.powerDevilAvailable
        && root.isList(root.provider.requestedInhibitions)
        ? root.provider.requestedInhibitions : []
    readonly property bool manualInhibitionAvailable: root.provider !== null
        && root.provider.manualInhibitionAvailable === true
    readonly property bool manuallyInhibited: root.manualInhibitionAvailable
        && root.provider.manuallyInhibited === true
    readonly property string manualInhibitionApplicationId: root.manuallyInhibited && root.provider !== null
        ? String(root.provider.manualInhibitionApplicationId || "") : ""
    readonly property bool inhibitionPending: root.provider !== null
        && root.provider.inhibitionPending === true
    readonly property string inhibitionError: root.provider !== null
        ? String(root.provider.inhibitionError || "") : ""
    readonly property var activeExternalInhibitions: {
        const list = []
        const ownedId = root.manualInhibitionApplicationId
        let ownSleepConsumed = false
        let ownIdleConsumed = false
        for (let i = 0; i < root.requestedInhibitions.length; ++i) {
            const item = root.requestedInhibitions[i]
            if (!item) continue
            if (item.active === false) continue
            const appName = String(item.who !== undefined ? item.who : (item.appName || "")).trim()
            const reason = String(item.why !== undefined ? item.why : (item.reason || "")).trim()
            const rawWhat = String(item.what || "").trim().toLowerCase()
            const kind = rawWhat === "sleep" || rawWhat === "interruptsession"
                ? "sleep"
                : (rawWhat === "idle" || rawWhat === "screen" || rawWhat === "changescreensettings"
                    ? "screen" : "both")
            if (root.manuallyInhibited) {
                const matchesOwn = ownedId.length > 0
                    ? appName === ownedId
                    : (appName === "org.quickshell"
                        || appName === "org.kde.punchi-dock-quickshell"
                        || appName === "punchi-dock-quickshell")
                if (matchesOwn) {
                    if (kind === "sleep" && !ownSleepConsumed) {
                        ownSleepConsumed = true
                        continue
                    }
                    if (kind === "screen" && !ownIdleConsumed) {
                        ownIdleConsumed = true
                        continue
                    }
                    if (kind === "both" && (!ownSleepConsumed || !ownIdleConsumed)) {
                        ownSleepConsumed = true
                        ownIdleConsumed = true
                        continue
                    }
                }
            }
            list.push({
                appName: appName,
                reason: reason,
                what: kind
            })
        }
        return list
    }

    readonly property bool trayAvailable: root.available
        && (root.hasBatteries || root.hasInternalBatteries || root.powerProfilesAvailable
            || root.manualInhibitionAvailable)
    readonly property bool autoRelevant: root.trayAvailable
        && (root.manuallyInhibited
            || !root.isInDefaultProfile
            || (root.hasCumulative
                && (root.chargeState === "charging" || root.chargeState === "discharging")))

    readonly property string remainingTimeText: {
        if (root.remainingMsec <= 0) return ""
        const totalMinutes = Math.round(root.remainingMsec / 60000)
        if (totalMinutes <= 0) return ""
        const hours = Math.floor(totalMinutes / 60)
        const minutes = totalMinutes % 60
        return hours > 0 ? qsTr("%1h %2m").arg(hours).arg(minutes) : qsTr("%1m").arg(minutes)
    }

    readonly property string iconName: {
        if (!root.available || !root.valid) return "speedometer"
        if (root.manuallyInhibited)
            return "system-suspend-inhibited-symbolic"
        if (root.hasCumulative) {
            if (root.chargeState === "fullyCharged")
                return "battery-full-charged-symbolic"
            const clamped = root.percentKnown
                ? Math.max(0, Math.min(100, Math.round(root.percent / 10) * 10))
                : 100
            const padded = clamped === 0 ? "000" : (clamped < 100 ? "0" + clamped : "100")
            return root.chargeState === "charging"
                ? "battery-" + padded + "-charging-symbolic"
                : "battery-" + padded + "-symbolic"
        }
        if (root.activeProfile === "power-saver")
            return "battery-profile-powersave-symbolic"
        if (root.activeProfile === "performance")
            return "battery-profile-performance-symbolic"
        return "speedometer"
    }

    readonly property string statusText: {
        if (root.hasCumulative && root.percentKnown) {
            if (root.chargeState === "charging")
                return qsTr("%1% · Charging").arg(root.percent)
            if (root.chargeState === "fullyCharged")
                return qsTr("%1% · Fully Charged").arg(root.percent)
            if (root.chargeState === "discharging" && root.remainingTimeText !== "")
                return qsTr("%1% · %2").arg(root.percent).arg(root.remainingTimeText)
            return qsTr("%1%").arg(root.percent)
        }
        if (root.manuallyInhibited)
            return qsTr("Sleep and screen locking blocked")
        if (root.activeProfileValid)
            return root.activeProfileLabel
        return ""
    }

    readonly property var selectableProfiles: root.profiles.filter(profile => profile.known && !profile.inhibited)
    readonly property bool canStepProfile: root.selectableProfiles.length > 1
        && root.selectableProfiles.some(profile => profile.id === root.activeProfile)
    readonly property string trayTooltip: {
        const lines = [root.percentKnown ? qsTr("Battery at %1%").arg(root.percent)
            : root.hasBatteries ? qsTr("Power and battery") : qsTr("Power Management")]
        if ((root.chargeState === "charging" || root.chargeState === "discharging")
            && root.remainingTimeText.length > 0)
            lines.push(root.chargeState === "charging"
                ? qsTr("%1 until fully charged").arg(root.remainingTimeText)
                : qsTr("%1 remaining").arg(root.remainingTimeText))
        else if (root.hasCumulative && root.chargeState !== "unknown")
            lines.push(root.chargeStateLabel)
        if (root.manualInhibitionAvailable)
            lines.push(root.manuallyInhibited
                ? qsTr("Middle-click to resume automatic sleep and screen locking")
                : qsTr("Middle-click to block automatic sleep and screen locking"))
        if (root.activeProfileValid)
            lines.push(qsTr("Power Profile: %1").arg(root.activeProfileLabel))
        if (root.canStepProfile)
            lines.push(qsTr("Scroll to change the power profile"))
        return lines.join("\n")
    }

    readonly property var batteries: {
        if (!root.batteriesAvailable || !root.isList(root.provider.batteries))
            return []
        const rawList = root.provider.batteries
        let primaryCount = 0
        for (let i = 0; i < rawList.length; ++i) {
            const item = rawList[i]
            if (item && item.isPrimary === true) ++primaryCount
        }
        let primaryIndex = 0
        const projected = []
        for (let i = 0; i < rawList.length; ++i) {
            const item = rawList[i]
            if (!item) continue
            const isPrimary = item.isPrimary === true
            const powerSupply = item.powerSupply === true
            let displayName = ""
            if (isPrimary && powerSupply) {
                ++primaryIndex
                displayName = primaryCount > 1
                    ? qsTr("Battery %1").arg(primaryIndex)
                    : qsTr("Battery")
            } else {
                const vendor = String(item.vendor || "").trim()
                const model = String(item.model || "").trim()
                if (vendor && model) displayName = vendor + " " + model
                else if (model) displayName = model
                else if (vendor) displayName = vendor
                else displayName = qsTr("Battery")
            }
            const pKnown = item.percentKnown === true && Number(item.percent) >= 0
            const pVal = pKnown ? Number(item.percent) : -1
            const hKnown = item.healthKnown === true && Number(item.healthPercent) > 0
            const hVal = hKnown ? Number(item.healthPercent) : -1
            const rawState = String(item.chargeState || "unknown")
            const state = (rawState === "charging" || rawState === "discharging"
                || rawState === "fullyCharged" || rawState === "notCharging")
                ? rawState : "unknown"
            projected.push({
                path: String(item.path || ""),
                name: displayName,
                type: String(item.type || "unknown"),
                isPrimary: isPrimary,
                present: item.present === true,
                powerSupply: powerSupply,
                percent: pVal,
                percentKnown: pKnown,
                percentText: pKnown ? qsTr("%1%").arg(pVal) : qsTr("Unavailable"),
                healthPercent: hVal,
                healthKnown: hKnown,
                healthText: hKnown ? qsTr("%1%").arg(hVal) : qsTr("Unavailable"),
                chargeState: state,
                chargeStateLabel: root.chargeStateText(state)
            })
        }
        return projected
    }

    function isList(value): bool {
        return value !== null && value !== undefined
            && typeof value !== "string" && typeof value.length === "number"
    }

    function isKnownProfile(profileId: string): bool {
        return profileId === "power-saver" || profileId === "balanced"
            || profileId === "performance"
    }

    function profileLabel(profileId: string): string {
        if (profileId === "power-saver") return qsTr("Power Save")
        if (profileId === "balanced") return qsTr("Balanced")
        if (profileId === "performance") return qsTr("Performance")
        return qsTr("Unavailable")
    }

    function chargeStateText(state: string): string {
        if (state === "charging") return qsTr("Charging")
        if (state === "discharging") return qsTr("Discharging")
        if (state === "fullyCharged") return qsTr("Fully Charged")
        if (state === "notCharging") return qsTr("Not Charging")
        return qsTr("Unavailable")
    }

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }

    function setProfile(profileId: string): bool {
        if (!root.powerProfilesAvailable || root.profilePending) return false
        if (!root.isKnownProfile(profileId)) return false
        if (profileId === "performance" && root.performanceInhibitedReason !== "")
            return false
        let advertised = false
        for (const item of root.profiles) {
            if (item && item.id === profileId) {
                advertised = true
                break
            }
        }
        if (!advertised) return false
        if (typeof root.provider.setProfile !== "function") return false
        return root.provider.setProfile(profileId)
    }

    function setManualInhibition(inhibited: bool): bool {
        if (!root.manualInhibitionAvailable || root.inhibitionPending) return false
        if (typeof root.provider.setManualInhibition !== "function") return false
        return root.provider.setManualInhibition(
            inhibited, qsTr("Manually blocking automatic sleep and screen locking"))
    }

    function toggleManualInhibition(): bool {
        return root.setManualInhibition(!root.manuallyInhibited)
    }

    function stepProfile(steps: int): bool {
        if (!root.canStepProfile || steps === 0 || root.profilePending) return false
        const profiles = root.selectableProfiles
        const current = profiles.findIndex(profile => profile.id === root.activeProfile)
        if (current < 0) return false
        const next = Math.max(0, Math.min(profiles.length - 1, current + steps))
        return next !== current && root.setProfile(profiles[next].id)
    }
}
