// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive weather state coordinator backing the Dashboard Weather card and
// optional Top Bar clock capsule pill. Never starts network requests until the
// user selects a location or searches explicitly.
QtObject {
    id: root
    property var provider: null
    property var settings: null
    readonly property real cacheTtlMs: 20 * 60 * 1000

    property string _lastFetchKey: ""
    property string _pendingFetchKey: ""
    property string _resolvedFetchKey: ""
    property real _lastFetchAtMs: 0
    property bool _refreshQueued: false

    readonly property var location: {
        const raw = root.settings ? root.settings.topBarWeatherLocation : null
        if (!raw || typeof raw !== "object" || raw.configured !== true) {
            return {
                configured: false,
                name: "",
                admin1: "",
                country: "",
                displayName: "",
                latitude: 0,
                longitude: 0
            }
        }
        const lat = Number(raw.latitude)
        const lon = Number(raw.longitude)
        const name = String(raw.name || "").trim()
        const valid = name.length > 0 && Number.isFinite(lat) && Number.isFinite(lon)
            && lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180
        return {
            configured: valid,
            name: valid ? name : "",
            admin1: valid ? String(raw.admin1 || "").trim() : "",
            country: valid ? String(raw.country || "").trim() : "",
            displayName: valid ? (String(raw.displayName || "").trim() || name) : "",
            latitude: valid ? lat : 0,
            longitude: valid ? lon : 0
        }
    }

    readonly property bool configured: root.location.configured === true
    readonly property string cityName: root.location.displayName
    readonly property string unitMode: root.settings && root.settings.topBarWeatherUnit
        ? String(root.settings.topBarWeatherUnit) : "system"
    readonly property bool defaultCelsius: root.provider && root.provider.defaultCelsius !== undefined
        ? root.provider.defaultCelsius === true
        : (Qt.locale().measurementSystem !== Locale.ImperialUSSystem)
    readonly property bool useCelsius: root.unitMode === "celsius"
        ? true
        : (root.unitMode === "fahrenheit" ? false : root.defaultCelsius)
    readonly property string unitSymbol: root.useCelsius ? "°C" : "°F"

    readonly property string _currentFetchKey: root.configured
        ? (root.location.latitude.toFixed(4) + "," + root.location.longitude.toFixed(4)
            + ":" + (root.useCelsius ? "c" : "f"))
        : ""

    readonly property bool providerAvailable: root.provider !== null
    readonly property bool searching: !!(root.provider && root.provider.searching === true)
    readonly property var searchResults: root.provider
        ? root.toArray(root.provider.searchResults) : []
    readonly property string searchError: root.provider ? String(root.provider.searchError || "") : ""
    readonly property bool loadingForecast: !!(root.provider && root.provider.loadingForecast === true)
    readonly property string forecastError: root.provider ? String(root.provider.forecastError || "") : ""

    readonly property var rawForecast: root.configured && root.provider && root.provider.forecast
        && root.provider.forecast.valid === true
        ? root.provider.forecast : null

    readonly property string forecastKey: root.rawForecast && root.rawForecast.fetchKey
        ? String(root.rawForecast.fetchKey) : ""
    readonly property bool _forecastMatchesCurrentKey: {
        if (root.rawForecast === null || root._currentFetchKey.length === 0)
            return false
        if (root.forecastKey.length > 0)
            return root.forecastKey === root._currentFetchKey
        if (root._resolvedFetchKey.length > 0)
            return root._resolvedFetchKey === root._currentFetchKey
        return true
    }

    readonly property bool hasForecast: root.rawForecast !== null && root._forecastMatchesCurrentKey
    readonly property int temperature: root.hasForecast ? Number(root.rawForecast.temperature) : 0
    readonly property int highTemp: root.hasForecast ? Number(root.rawForecast.highTemp) : 0
    readonly property int lowTemp: root.hasForecast ? Number(root.rawForecast.lowTemp) : 0
    readonly property string iconName: root.hasForecast
        ? String(root.rawForecast.iconName || "weather-none-available") : "weather-none-available"
    readonly property string conditionKey: root.hasForecast
        ? String(root.rawForecast.conditionKey || "unknown") : "unknown"
    readonly property string conditionLabel: root.conditionText(root.conditionKey)

    readonly property var dailyForecast: {
        const list = root.hasForecast ? root.toArray(root.rawForecast.daily) : []
        if (list.length === 0)
            return []
        const out = []
        for (let i = 0; i < list.length && out.length < 3; ++i) {
            const item = list[i]
            if (!item) continue
            out.push({
                dayLabel: root.shortDayLabel(Number(item.dayOfWeek)),
                iconName: String(item.iconName || "weather-none-available"),
                conditionLabel: root.conditionText(String(item.conditionKey || "unknown")),
                highTemp: Number(item.highTemp),
                lowTemp: Number(item.lowTemp)
            })
        }
        return out
    }

    Component.onCompleted: {
        if (root.rawForecast !== null && root.forecastKey.length === 0 && root._currentFetchKey.length > 0)
            root._resolvedFetchKey = root._currentFetchKey
    }

    onRawForecastChanged: {
        if (root.rawForecast === null) {
            root._resolvedFetchKey = ""
            return
        }
        if (root.forecastKey.length > 0) {
            root._resolvedFetchKey = root.forecastKey
        } else {
            root._resolvedFetchKey = root._pendingFetchKey.length > 0
                ? root._pendingFetchKey : root._currentFetchKey
        }
    }

    on_CurrentFetchKeyChanged: {
        if (!root.configured) {
            root._lastFetchKey = ""
            root._pendingFetchKey = ""
            root._resolvedFetchKey = ""
            root._lastFetchAtMs = 0
            if (root.provider && typeof root.provider.clearForecast === "function")
                root.provider.clearForecast()
            return
        }
        if (root._currentFetchKey !== root._lastFetchKey)
            root.queueRefresh(true)
    }

    onProviderChanged: {
        if (root.configured && root.provider && root._currentFetchKey !== root._lastFetchKey)
            root.queueRefresh(true)
    }

    // QVariantList properties exposed from C++ are QML sequence objects whose
    // Array.isArray() is false in Qt 6; copy indexed sequences into JS arrays.
    function toArray(value: var): var {
        if (!value || typeof value !== "object")
            return []
        if (Array.isArray(value))
            return value
        if (typeof value.length !== "number" || value.length <= 0)
            return []
        const out = []
        for (let i = 0; i < value.length; ++i)
            out.push(value[i])
        return out
    }

    function queueRefresh(force: bool): void {
        if (root._refreshQueued && !force) return
        root._refreshQueued = true
        Qt.callLater(function() {
            root._refreshQueued = false
            root.refresh(force)
        })
    }

    function refresh(force: bool): void {
        if (!root.configured || !root.provider || typeof root.provider.fetchForecast !== "function")
            return
        const nowMs = Date.now()
        if (!force && root.hasForecast && root._lastFetchKey === root._currentFetchKey
                && root._lastFetchAtMs > 0 && (nowMs - root._lastFetchAtMs) < root.cacheTtlMs) {
            return
        }
        root._lastFetchKey = root._currentFetchKey
        root._pendingFetchKey = root._currentFetchKey
        root._lastFetchAtMs = nowMs
        root.provider.fetchForecast(root.location.latitude, root.location.longitude, root.useCelsius)
    }

    function searchLocations(query: string): void {
        if (!root.provider || typeof root.provider.searchLocations !== "function")
            return
        root.provider.searchLocations(query)
    }

    function clearSearch(): void {
        if (root.provider && typeof root.provider.clearSearch === "function")
            root.provider.clearSearch()
    }

    function selectLocation(entry: var): void {
        if (!root.settings || !entry || typeof entry !== "object")
            return
        const name = String(entry.name || "").trim()
        const admin1 = String(entry.admin1 || "").trim()
        const country = String(entry.country || "").trim()
        const displayName = String(entry.displayName || "").trim()
        const lat = Number(entry.latitude)
        const lon = Number(entry.longitude)
        if (name.length === 0 || !Number.isFinite(lat) || !Number.isFinite(lon)
                || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
            return
        }
        root.settings.topBarWeatherLocation = {
            configured: true,
            name: name,
            admin1: admin1,
            country: country,
            displayName: displayName.length > 0 ? displayName : name,
            latitude: lat,
            longitude: lon
        }
        root.clearSearch()
        root._lastFetchKey = ""
        root._lastFetchAtMs = 0
        root.refresh(true)
    }

    function clearLocation(): void {
        if (root.settings) {
            root.settings.topBarWeatherLocation = {
                configured: false,
                name: "",
                admin1: "",
                country: "",
                displayName: "",
                latitude: 0,
                longitude: 0
            }
        }
        root._lastFetchKey = ""
        root._pendingFetchKey = ""
        root._resolvedFetchKey = ""
        root._lastFetchAtMs = 0
        root.clearSearch()
        if (root.provider && typeof root.provider.clearForecast === "function")
            root.provider.clearForecast()
    }

    function conditionText(key: string): string {
        switch (key) {
        case "clear": return qsTr("Clear sky")
        case "partly-cloudy": return qsTr("Partly cloudy")
        case "cloudy": return qsTr("Overcast")
        case "fog": return qsTr("Fog")
        case "drizzle": return qsTr("Drizzle")
        case "rain": return qsTr("Rain")
        case "snow": return qsTr("Snow")
        case "thunderstorm": return qsTr("Thunderstorm")
        default: return qsTr("Unavailable")
        }
    }

    function shortDayLabel(dayOfWeek: int): string {
        if (dayOfWeek < 1 || dayOfWeek > 7) return "—"
        const localeDay = dayOfWeek === 7 ? Locale.Sunday : dayOfWeek
        const raw = Qt.locale().dayName(localeDay, Locale.ShortFormat)
        return raw && raw.length > 0 ? raw : "—"
    }
}
