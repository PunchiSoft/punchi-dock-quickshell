// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../adapters/kde"

// On-demand centered city search dialog overlay for the Dashboard weather card.
// Created by a Loader only while open and unloaded immediately on dismissal.
Kirigami.ShadowedRectangle {
    id: root
    property var weather: null
    property Item anchorItem: null
    property Item overlayBounds: parent
    property int layoutRevision: 0
    property bool configured: false
    property string unitMode: "system"
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool hostActive: true
    property bool reducedMotion: false

    signal dismissRequested(bool restoreFocus)
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal unitPreferenceChanged(string unit)

    objectName: "clockDashboardWeatherDrawer"
    readonly property bool isDarkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property real edgeMargin: Kirigami.Units.largeSpacing
    readonly property real overlayWidth: root.overlayBounds ? root.overlayBounds.width : 0
    readonly property real overlayHeight: root.overlayBounds ? root.overlayBounds.height : 0
    readonly property real padding: Kirigami.Units.largeSpacing

    readonly property bool searching: !!(root.weather && root.weather.searching === true)
    readonly property string searchError: root.weather && root.weather.searchError
        ? String(root.weather.searchError) : ""
    readonly property var rawSearchResults: root.weather && root.weather.searchResults
        && typeof root.weather.searchResults === "object"
        && typeof root.weather.searchResults.length === "number"
        ? root.weather.searchResults : []
    readonly property var searchResults: {
        if (!root.weather)
            return []
        // Reject stale replies if a provider publishes resultsQuery for an older query.
        if (root.weather.resultsQuery !== undefined
                && String(root.weather.resultsQuery || "").trim().length > 0
                && root.lastSubmittedQuery.length > 0
                && String(root.weather.resultsQuery).trim().toLowerCase() !== root.lastSubmittedQuery.toLowerCase()) {
            return []
        }
        return root.rawSearchResults
    }

    property bool searchSubmitted: false
    property bool didSearch: false
    property string lastSubmittedQuery: ""
    property int selectedResultIndex: -1

    readonly property string currentFullLocation: {
        if (!root.configured || !root.weather)
            return ""
        const loc = root.weather.location
        if (loc && typeof loc === "object") {
            const parts = []
            const name = String(loc.name || "").trim()
            const admin1 = String(loc.admin1 || "").trim()
            const country = String(loc.country || "").trim()
            if (name.length > 0) parts.push(name)
            if (admin1.length > 0 && admin1.toLowerCase() !== name.toLowerCase()) parts.push(admin1)
            if (country.length > 0 && country.toLowerCase() !== name.toLowerCase()
                    && country.toLowerCase() !== admin1.toLowerCase()) parts.push(country)
            if (parts.length > 0)
                return parts.join(" · ")
        }
        return String(root.weather.cityName || "")
    }

    function formatSecondaryLine(entry: var): string {
        if (!entry || typeof entry !== "object")
            return ""
        const name = String(entry.name || "").trim()
        const admin1 = String(entry.admin1 || "").trim()
        const country = String(entry.country || "").trim()
        const parts = []
        if (admin1.length > 0 && admin1.toLowerCase() !== name.toLowerCase())
            parts.push(admin1)
        if (country.length > 0 && country.toLowerCase() !== admin1.toLowerCase()
                && country.toLowerCase() !== name.toLowerCase())
            parts.push(country)
        return parts.join(" · ")
    }

    function formatAccessibleLocation(entry: var): string {
        if (!entry || typeof entry !== "object")
            return ""
        const name = String(entry.name || entry.displayName || "").trim()
        const sub = root.formatSecondaryLine(entry)
        return sub.length > 0 ? name + ", " + sub : name
    }

    // Centered adaptive sizing within the Dashboard overlay bounds.
    // Header, search bar, and footer stay pinned while only the results list scrolls.
    readonly property real desiredWidth: Math.max(Kirigami.Units.gridUnit * 17,
        Math.min(Kirigami.Units.gridUnit * 25, Math.round(root.overlayWidth * 0.72)))
    width: Math.max(0, Math.min(root.desiredWidth, root.overlayWidth - root.edgeMargin * 2))

    readonly property real maxCardHeight: Math.max(Kirigami.Units.gridUnit * 6,
        root.overlayHeight - root.edgeMargin * 2)
    readonly property real pinnedChromeHeight: headerRow.implicitHeight
        + searchRow.implicitHeight
        + unitsFlow.implicitHeight
        + noteLabel.implicitHeight
        + (actionsFlow.visible ? actionsFlow.implicitHeight : 0)
        + pickerColumn.spacing * (actionsFlow.visible ? 4 : 3)
        + (resultsRegion.visible ? pickerColumn.spacing : 0)
    readonly property real availableVerticalSpace: Math.max(Kirigami.Units.gridUnit * 4,
        root.maxCardHeight - root.padding * 2 - root.pinnedChromeHeight)
    readonly property real naturalHeight: root.pinnedChromeHeight
        + (resultsRegion.visible ? resultsRegion.implicitHeight : 0)
        + root.padding * 2

    height: Math.max(0, Math.min(root.naturalHeight, root.maxCardHeight))
    x: Math.round(Math.max(root.edgeMargin, (root.overlayWidth - root.width) / 2))
    y: Math.round(Math.max(root.edgeMargin, (root.overlayHeight - root.height) / 2))

    radius: Kirigami.Units.cornerRadius * 2
    color: Kirigami.Theme.backgroundColor
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.28)
    shadow.size: Kirigami.Units.largeSpacing * 2
    shadow.yOffset: Kirigami.Units.smallSpacing / 2
    shadow.color: Qt.rgba(0, 0, 0, root.isDarkTheme ? 0.55 : 0.28)
    opacity: 1.0
    clip: false

    // Prevent clicks on the drop-down surface itself from reaching the backdrop.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: function(mouse) { mouse.accepted = true }
    }

    Keys.onEscapePressed: function(event) {
        event.accepted = true
        root.dismiss(true)
    }

    Timer {
        id: searchDebounce
        interval: 350
        repeat: false
        onTriggered: root.submitSearch(false)
    }

    PunchiDecorationButtonProvider {
        id: decorationButtons
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            if (searchInput)
                searchInput.forceActiveFocus(Qt.TabFocusReason)
        })
    }

    Component.onDestruction: {
        searchDebounce.stop()
    }

    function dismiss(restoreFocus: bool): void {
        searchDebounce.stop()
        if (root.didSearch && root.weather && typeof root.weather.clearSearch === "function")
            root.weather.clearSearch()
        root.didSearch = false
        root.searchSubmitted = false
        root.selectedResultIndex = -1
        root.dismissRequested(restoreFocus)
    }

    function submitSearch(forceSubmit: bool): void {
        searchDebounce.stop()
        const trimmed = searchInput.text.trim()
        if (trimmed.length < 2 || !root.weather)
            return
        if (!forceSubmit && root.searching && trimmed.toLowerCase() === root.lastSubmittedQuery.toLowerCase())
            return
        root.selectedResultIndex = -1
        root.lastSubmittedQuery = trimmed
        root.searchSubmitted = true
        root.didSearch = true
        root.weather.searchLocations(trimmed)
    }

    function chooseLocation(entry: var): void {
        searchDebounce.stop()
        if (!root.weather || !entry)
            return
        root.didSearch = false
        root.searchSubmitted = false
        root.selectedResultIndex = -1
        root.weather.selectLocation(entry)
        root.dismissRequested(true)
    }

    function moveSelection(delta: int): void {
        const count = root.searchResults.length
        if (count <= 0)
            return
        const next = root.selectedResultIndex < 0
            ? (delta > 0 ? 0 : count - 1)
            : Math.max(0, Math.min(count - 1, root.selectedResultIndex + delta))
        root.selectedResultIndex = next
        const item = resultRepeater.itemAt(next)
        if (item && resultsFlickable.contentHeight > resultsFlickable.height) {
            const top = item.y
            const bottom = item.y + item.height
            if (top < resultsFlickable.contentY)
                resultsFlickable.contentY = top
            else if (bottom > resultsFlickable.contentY + resultsFlickable.height)
                resultsFlickable.contentY = Math.max(0, bottom - resultsFlickable.height)
        }
    }

    onSearchResultsChanged: {
        root.selectedResultIndex = -1
        if (resultsFlickable)
            resultsFlickable.contentY = 0
    }

    Flickable {
        id: pickerScroll
        objectName: "clockDashboardWeatherPickerScroll"
        anchors.fill: parent
        anchors.margins: root.padding
        contentWidth: width
        contentHeight: pickerColumn.implicitHeight
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: PunchiVerticalScrollBar {
            id: pickerScrollBar
        }

        ColumnLayout {
            id: pickerColumn
            width: Math.max(0, pickerScroll.width - pickerScrollBar.clearance)
            spacing: Kirigami.Units.smallSpacing

            // Header row: full current location (or title when unconfigured) + explicit Close button.
            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    visible: root.configured && root.currentFullLocation.length > 0
                    source: "mark-location-symbolic"
                    fallback: "mark-location"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    color: Kirigami.Theme.highlightColor
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }

                Label {
                    objectName: "clockDashboardWeatherCurrentLocation"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: (root.configured && root.currentFullLocation.length > 0)
                        ? root.currentFullLocation
                        : qsTr("Weather location")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }

                PunchiDecorationButton {
                    id: closeButton
                    objectName: "clockDashboardWeatherPickerClose"
                    Layout.alignment: Qt.AlignTop | Qt.AlignRight
                    role: "close"
                    readonly property real maxCloseDimension: Math.max(
                        Kirigami.Units.iconSizes.small,
                        Math.round(Kirigami.Units.gridUnit * 1.35))
                    readonly property real rawCloseScale: Math.max(
                        decorationButtons.buttonSize.width,
                        decorationButtons.buttonSize.height, 1)
                    readonly property real closeScale: Math.min(1, maxCloseDimension / rawCloseScale)
                    decorationImagePath: decorationButtons.pathFor("close")
                    decorationButtonSize: Qt.size(
                        Math.round(decorationButtons.buttonSize.width * closeScale),
                        Math.round(decorationButtons.buttonSize.height * closeScale))
                    fallbackIconName: "window-close"
                    activePointerStates: true
                    Accessible.name: qsTr("Close")
                    ToolTip.visible: hovered
                    ToolTip.text: qsTr("Close")
                    ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: root.dismiss(true)
                }
            }

            RowLayout {
                id: searchRow
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                TextField {
                    id: searchInput
                    objectName: "clockDashboardWeatherSearchInput"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    placeholderText: qsTr("Search city or commune...")
                    Accessible.name: qsTr("Search weather location")
                    onTextEdited: {
                        root.selectedResultIndex = -1
                        const trimmed = text.trim()
                        if (trimmed.length >= 2) {
                            searchDebounce.restart()
                        } else {
                            searchDebounce.stop()
                            root.searchSubmitted = false
                            root.lastSubmittedQuery = ""
                            if (root.didSearch && root.weather && typeof root.weather.clearSearch === "function")
                                root.weather.clearSearch()
                        }
                    }
                    Keys.onUpPressed: function(event) {
                        root.moveSelection(-1)
                        event.accepted = true
                    }
                    Keys.onDownPressed: function(event) {
                        root.moveSelection(1)
                        event.accepted = true
                    }
                    Keys.onReturnPressed: function(event) {
                        if (root.selectedResultIndex >= 0 && root.selectedResultIndex < root.searchResults.length)
                            root.chooseLocation(root.searchResults[root.selectedResultIndex])
                        else
                            root.submitSearch(true)
                        event.accepted = true
                    }
                    Keys.onEnterPressed: function(event) {
                        if (root.selectedResultIndex >= 0 && root.selectedResultIndex < root.searchResults.length)
                            root.chooseLocation(root.searchResults[root.selectedResultIndex])
                        else
                            root.submitSearch(true)
                        event.accepted = true
                    }
                    Keys.onEscapePressed: function(event) {
                        event.accepted = true
                        root.dismiss(true)
                    }
                }

                Button {
                    id: searchSubmitBtn
                    objectName: "clockDashboardWeatherSearchSubmit"
                    PunchiPointerCursor {}
                    text: qsTr("Search")
                    enabled: searchInput.text.trim().length >= 2 && !root.searching
                    Accessible.name: text
                    onClicked: root.submitSearch(true)
                }
            }

            // Bounded results & search-loading area (reusing shared PunchiBusyIndicator).
            Item {
                id: resultsRegion
                Layout.fillWidth: true
                readonly property bool hasStatusMessage: !root.searching
                    && (root.searchError !== ""
                        || (root.searchSubmitted && root.searchResults.length === 0))
                readonly property real maxResultsHeight: Math.max(
                    Kirigami.Units.gridUnit * 3.5,
                    root.availableVerticalSpace)
                readonly property real busySlotHeight: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing
                visible: root.searching || root.searchResults.length > 0 || hasStatusMessage
                implicitHeight: root.searching
                    ? busySlotHeight
                    : (root.searchResults.length > 0
                        ? Math.min(resultsList.implicitHeight, maxResultsHeight)
                        : (hasStatusMessage ? statusLabel.implicitHeight : 0))
                Layout.preferredHeight: visible ? implicitHeight : 0

                PunchiBusyIndicator {
                    id: searchBusy
                    objectName: "clockDashboardWeatherSearchBusy"
                    anchors.fill: parent
                    waiting: root.searching
                    hostActive: root.hostActive
                    reducedMotion: root.reducedMotion
                    statusText: qsTr("Searching locations")
                }

                Label {
                    id: statusLabel
                    objectName: "clockDashboardWeatherSearchStatus"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: resultsRegion.hasStatusMessage
                    text: root.searchError !== ""
                        ? qsTr("Location search failed.")
                        : qsTr("No matching cities found.")
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }

                Flickable {
                    id: resultsFlickable
                    objectName: "clockDashboardWeatherResultsViewport"
                    anchors.fill: parent
                    visible: !root.searching && root.searchResults.length > 0
                    contentWidth: width
                    contentHeight: resultsList.implicitHeight
                    clip: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: PunchiVerticalScrollBar {
                        id: resultsScrollBar
                        objectName: "clockDashboardWeatherResultsScrollBar"
                    }

                    ColumnLayout {
                        id: resultsList
                        objectName: "clockDashboardWeatherResultsList"
                        width: Math.max(0, resultsFlickable.width - resultsScrollBar.clearance)
                        spacing: 2

                        Repeater {
                            id: resultRepeater
                            model: !root.searching ? root.searchResults : []
                            delegate: ItemDelegate {
                                id: resultRow
                                required property var modelData
                                required property int index
                                readonly property string primaryName: String(modelData.name || modelData.displayName || "").trim()
                                readonly property string secondaryLine: root.formatSecondaryLine(modelData)
                                readonly property bool isKeyboardSelected: root.selectedResultIndex === resultRow.index

                                objectName: "clockDashboardWeatherResult-" + resultRow.index
                                PunchiPointerCursor {}
                                Layout.fillWidth: true
                                highlighted: resultRow.isKeyboardSelected
                                text: root.formatAccessibleLocation(modelData)
                                Accessible.name: text
                                onClicked: root.chooseLocation(resultRow.modelData)
                                Keys.onEscapePressed: function(event) {
                                    event.accepted = true
                                    root.dismiss(true)
                                }

                                contentItem: RowLayout {
                                    spacing: Kirigami.Units.smallSpacing

                                    Kirigami.Icon {
                                        source: "mark-location-symbolic"
                                        fallback: "mark-location"
                                        implicitWidth: Kirigami.Units.iconSizes.small
                                        implicitHeight: implicitWidth
                                        Layout.alignment: Qt.AlignTop
                                        Layout.topMargin: 2
                                        Accessible.ignored: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 1

                                        Label {
                                            objectName: "clockDashboardWeatherResultName-" + resultRow.index
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: resultRow.primaryName
                                            font.weight: Font.DemiBold
                                            color: Kirigami.Theme.textColor
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                        }

                                        Label {
                                            objectName: "clockDashboardWeatherResultRegion-" + resultRow.index
                                            visible: resultRow.secondaryLine.length > 0
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: resultRow.secondaryLine
                                            font: Kirigami.Theme.smallFont
                                            color: Kirigami.Theme.disabledTextColor
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Flow {
                id: unitsFlow
                Layout.fillWidth: true
                spacing: 4

                Label {
                    text: qsTr("Units:")
                    height: systemUnitBtn.implicitHeight
                    verticalAlignment: Text.AlignVCenter
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }

                ToolButton {
                    id: systemUnitBtn
                    objectName: "clockDashboardWeatherUnit-system"
                    PunchiPointerCursor {}
                    checkable: true
                    checked: root.unitMode === "system"
                    text: qsTr("System")
                    font: Kirigami.Theme.smallFont
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: checked
                    onClicked: root.unitPreferenceChanged("system")
                }

                ToolButton {
                    objectName: "clockDashboardWeatherUnit-celsius"
                    PunchiPointerCursor {}
                    checkable: true
                    checked: root.unitMode === "celsius"
                    text: qsTr("°C")
                    font: Kirigami.Theme.smallFont
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: checked
                    onClicked: root.unitPreferenceChanged("celsius")
                }

                ToolButton {
                    objectName: "clockDashboardWeatherUnit-fahrenheit"
                    PunchiPointerCursor {}
                    checkable: true
                    checked: root.unitMode === "fahrenheit"
                    text: qsTr("°F")
                    font: Kirigami.Theme.smallFont
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: checked
                    onClicked: root.unitPreferenceChanged("fahrenheit")
                }

                ToolButton {
                    objectName: "clockDashboardWeatherClearLocation"
                    visible: root.configured
                    PunchiPointerCursor {}
                    text: qsTr("Clear")
                    icon.name: "edit-clear"
                    onClicked: {
                        if (root.weather)
                            root.weather.clearLocation()
                        searchInput.text = ""
                        root.searchSubmitted = false
                        root.lastSubmittedQuery = ""
                        root.selectedResultIndex = -1
                    }
                }
            }

            Label {
                id: noteLabel
                objectName: "clockDashboardWeatherDrawerNote"
                text: qsTr("KDE's Weather widget manages its own panel stations via Plasma services, while cities chosen here use Open-Meteo and follow KDE regional units.")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            Flow {
                id: actionsFlow
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.configured

                ToolButton {
                    visible: root.configured && root.plasmaWeatherAvailable
                    PunchiPointerCursor {}
                    icon.name: "weather-few-clouds-symbolic"
                    text: qsTr("KDE Weather")
                    onClicked: root.plasmaWeatherRequested()
                }
                ToolButton {
                    visible: root.configured
                    PunchiPointerCursor {}
                    icon.name: "globe-symbolic"
                    text: qsTr("Regional Settings")
                    onClicked: root.regionalSettingsRequested()
                }
                ToolButton {
                    visible: root.configured && root.kweatherAvailable
                    PunchiPointerCursor {}
                    icon.name: "kweather"
                    text: qsTr("Open KWeather")
                    onClicked: root.kweatherRequested()
                }
            }
        }
    }
}
