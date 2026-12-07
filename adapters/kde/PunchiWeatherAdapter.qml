// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Weather client boundary wrapping Native.WeatherClient (Open-Meteo HTTPS).
// Performs network requests only when active and explicitly asked to search or
// fetch a validated location.
QtObject {
    id: root
    property bool active: false
    readonly property Native.WeatherClient client: Native.WeatherClient {
        active: root.active
    }
    readonly property bool defaultCelsius: root.client.defaultCelsius
    readonly property bool searching: root.client.searching
    readonly property var searchResults: root.client.searchResults
    readonly property string searchError: root.client.searchError
    readonly property bool loadingForecast: root.client.loadingForecast
    readonly property var forecast: root.client.forecast
    readonly property string forecastError: root.client.forecastError
    readonly property real lastFetchedMs: root.client.lastFetchedMs

    function searchLocations(query: string): void {
        root.client.searchLocations(query)
    }
    function clearSearch(): void {
        root.client.clearSearch()
    }
    function fetchForecast(latitude: real, longitude: real, celsius: bool): void {
        root.client.fetchForecast(latitude, longitude, celsius)
    }
    function clearForecast(): void {
        root.client.clearForecast()
    }
}
