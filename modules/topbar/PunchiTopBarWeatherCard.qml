// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// Dashboard Weather card with explicit unconfigured state, inline Open-Meteo
// city/commune search drawer, 3-day forecast summary, and direct launchers for
// KDE's native Weather applet (org.kde.plasma.weather) and Regional Settings.
PunchiTopBarSection {
    id: root
    property var weather: null
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool reducedMotion: false

    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal unitPreferenceChanged(string unit)

    objectName: "clockDashboardWeatherCard"
    padding: Kirigami.Units.mediumSpacing
    spacing: Kirigami.Units.smallSpacing

    property bool pickerExpanded: false
    property bool searchSubmitted: false

    readonly property bool configured: !!(root.weather && root.weather.configured === true)
    readonly property bool hasForecast: !!(root.weather && root.weather.hasForecast === true)
    readonly property string unitMode: root.weather && root.weather.unitMode
        ? String(root.weather.unitMode) : "system"
    readonly property var searchResults: root.weather && Array.isArray(root.weather.searchResults)
        ? root.weather.searchResults : []

    function togglePicker(): void {
        root.pickerExpanded = !root.pickerExpanded
        if (!root.pickerExpanded) {
            root.searchSubmitted = false
            if (root.weather && typeof root.weather.clearSearch === "function")
                root.weather.clearSearch()
        } else {
            Qt.callLater(function() {
                searchInput.forceActiveFocus(Qt.TabFocusReason)
            })
        }
    }

    function submitSearch(): void {
        const trimmed = searchInput.text.trim()
        if (trimmed.length < 2 || !root.weather)
            return
        root.searchSubmitted = true
        root.weather.searchLocations(trimmed)
    }

    function chooseLocation(entry: var): void {
        if (!root.weather)
            return
        root.weather.selectLocation(entry)
        root.pickerExpanded = false
        root.searchSubmitted = false
        searchInput.text = ""
    }

    onConfiguredChanged: {
        if (!root.configured)
            root.searchSubmitted = false
    }

    // 1A. Configured summary row
    RowLayout {
        id: configuredHeader
        objectName: "clockDashboardWeatherConfiguredHeader"
        visible: root.configured
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing * 1.2

        Rectangle {
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
            Layout.preferredHeight: Layout.preferredWidth
            radius: Kirigami.Units.cornerRadius * 1.5
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
            Layout.alignment: Qt.AlignVCenter

            Kirigami.Icon {
                anchors.centerIn: parent
                source: root.hasForecast ? root.weather.iconName : "weather-none-available"
                fallback: "weather-none-available"
                width: Kirigami.Units.iconSizes.medium
                height: Kirigami.Units.iconSizes.medium
                Accessible.ignored: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Label {
                    objectName: "clockDashboardWeatherTemp"
                    text: root.hasForecast
                        ? (root.weather.temperature + root.weather.unitSymbol)
                        : qsTr("—")
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize + 3
                    font.weight: Font.Bold
                    textFormat: Text.PlainText
                }

                Label {
                    objectName: "clockDashboardWeatherCondition"
                    text: root.hasForecast
                        ? root.weather.conditionLabel
                        : (root.weather && root.weather.loadingForecast
                            ? qsTr("Updating...") : qsTr("Unavailable"))
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Kirigami.Icon {
                    source: "mark-location-symbolic"
                    fallback: "mark-location"
                    implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 0.85)
                    implicitHeight: implicitWidth
                    color: Kirigami.Theme.disabledTextColor
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }

                Label {
                    objectName: "clockDashboardWeatherCity"
                    text: root.weather ? root.weather.cityName : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                ToolButton {
                    id: editLocationBtn
                    objectName: "clockDashboardWeatherEditLocation"
                    PunchiPointerCursor {}
                    icon.name: "document-edit"
                    Accessible.name: qsTr("Change weather location")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardWeatherEditTooltip"
                        targetItem: editLocationBtn
                        text: qsTr("Change location")
                        visible: editLocationBtn.hovered
                    }
                    onClicked: root.togglePicker()
                }
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Label {
                objectName: "clockDashboardWeatherHiLo"
                visible: root.hasForecast
                text: root.hasForecast
                    ? qsTr("H %1°").arg(root.weather.highTemp) : ""
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignRight
                Layout.alignment: Qt.AlignRight
                textFormat: Text.PlainText
            }
            Label {
                visible: root.hasForecast
                text: root.hasForecast
                    ? qsTr("L %1°").arg(root.weather.lowTemp) : ""
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignRight
                Layout.alignment: Qt.AlignRight
                textFormat: Text.PlainText
            }
        }

        ToolButton {
            id: refreshBtn
            objectName: "clockDashboardWeatherRefresh"
            PunchiPointerCursor {}
            icon.name: "view-refresh"
            enabled: !!(root.weather && !root.weather.loadingForecast)
            Accessible.name: qsTr("Refresh forecast")
            PunchiBalloonTooltip {
                objectName: "clockDashboardWeatherRefreshTooltip"
                targetItem: refreshBtn
                text: qsTr("Refresh")
                visible: refreshBtn.hovered
            }
            onClicked: if (root.weather) root.weather.refresh(true)
        }
    }

    // 1B. Unconfigured state with Notice A + Configure / Native KDE buttons
    ColumnLayout {
        id: unconfiguredBox
        objectName: "clockDashboardWeatherUnconfigured"
        visible: !root.configured
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "weather-few-clouds"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                Layout.alignment: Qt.AlignTop
                Accessible.ignored: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Label {
                    text: qsTr("Weather")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                Label {
                    objectName: "clockDashboardWeatherUnconfiguredNotice"
                    text: qsTr("No weather location is configured yet. Choose a city here for local forecasts, or open KDE's Weather widget or Regional Settings.")
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Button {
                id: configureBtn
                objectName: "clockDashboardWeatherConfigure"
                PunchiPointerCursor {}
                leftPadding: Kirigami.Units.smallSpacing * 1.25
                rightPadding: Kirigami.Units.smallSpacing * 1.25
                text: root.pickerExpanded ? qsTr("Hide search") : qsTr("Configure location")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: kdeWeatherBtn.visible
                    ? kdeWeatherBtn.implicitHeight : configureBtn.implicitHeight
                Accessible.name: text
                onClicked: root.togglePicker()

                contentItem: RowLayout {
                    spacing: 4
                    Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                    Kirigami.Icon {
                        source: "mark-location-symbolic"
                        fallback: "mark-location"
                        isMask: true
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        color: Kirigami.Theme.textColor
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }
                    Label {
                        text: configureBtn.text
                        font: Kirigami.Theme.defaultFont
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        Layout.maximumWidth: Math.max(0, configureBtn.width - Kirigami.Units.iconSizes.small - 18)
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                }

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: root.pickerExpanded
                        ? Qt.alpha(Kirigami.Theme.textColor, configureBtn.hovered ? 0.14 : 0.08)
                        : Qt.alpha(Kirigami.Theme.highlightColor, configureBtn.pressed
                            ? 0.30 : (configureBtn.hovered ? 0.24 : 0.16))
                    border.width: 1
                    border.color: configureBtn.visualFocus
                        ? Kirigami.Theme.focusColor
                        : (root.pickerExpanded
                            ? Qt.alpha(Kirigami.Theme.textColor, 0.18)
                            : Qt.alpha(Kirigami.Theme.highlightColor, 0.52))
                }
            }

            Button {
                id: kdeWeatherBtn
                objectName: "clockDashboardWeatherOpenKdeWidget"
                visible: root.plasmaWeatherAvailable
                PunchiPointerCursor {}
                leftPadding: Kirigami.Units.smallSpacing * 1.25
                rightPadding: Kirigami.Units.smallSpacing * 1.25
                icon.name: "weather-few-clouds"
                text: qsTr("KDE Weather")
                onClicked: root.plasmaWeatherRequested()
            }

            ToolButton {
                id: regionalBtn
                objectName: "clockDashboardWeatherRegionalButton"
                PunchiPointerCursor {}
                icon.name: "preferences-desktop-locale"
                Accessible.name: qsTr("KDE Regional Settings")
                PunchiBalloonTooltip {
                    objectName: "clockDashboardWeatherRegionalTooltip"
                    targetItem: regionalBtn
                    text: qsTr("KDE Regional Settings")
                    visible: regionalBtn.hovered
                }
                onClicked: root.regionalSettingsRequested()
            }

            ToolButton {
                id: kweatherBtn
                objectName: "clockDashboardWeatherOpenKWeather"
                visible: root.kweatherAvailable
                PunchiPointerCursor {}
                icon.name: "kweather"
                Accessible.name: qsTr("Open KWeather")
                PunchiBalloonTooltip {
                    objectName: "clockDashboardWeatherKWeatherTooltip"
                    targetItem: kweatherBtn
                    text: qsTr("Open KWeather")
                    visible: kweatherBtn.hovered
                }
                onClicked: root.kweatherRequested()
            }
        }
    }

    // Forecast error row
    RowLayout {
        objectName: "clockDashboardWeatherErrorRow"
        visible: root.configured && root.weather !== null && root.weather.forecastError !== ""
            && !root.weather.loadingForecast
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Label {
            text: qsTr("Unable to load weather forecast.")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        ToolButton {
            objectName: "clockDashboardWeatherRetry"
            PunchiPointerCursor {}
            text: qsTr("Retry")
            onClicked: if (root.weather) root.weather.refresh(true)
        }
    }

    // 2. 3-day forecast strip
    RowLayout {
        objectName: "clockDashboardWeatherForecastStrip"
        visible: root.configured && root.hasForecast && root.weather.dailyForecast.length > 0
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: root.weather ? root.weather.dailyForecast : []
            delegate: Rectangle {
                id: dayCard
                required property var modelData
                required property int index
                objectName: "clockDashboardWeatherDay-" + dayCard.index
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: dayRow.implicitHeight + Kirigami.Units.smallSpacing * 1.5
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                RowLayout {
                    id: dayRow
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: 4

                    Label {
                        text: dayCard.modelData.dayLabel
                        font.family: Kirigami.Theme.smallFont.family
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.disabledTextColor
                        textFormat: Text.PlainText
                    }

                    Kirigami.Icon {
                        source: dayCard.modelData.iconName
                        fallback: "weather-none-available"
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }

                    Label {
                        text: qsTr("%1°/%2°").arg(dayCard.modelData.highTemp).arg(dayCard.modelData.lowTemp)
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.textColor
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }

    // 3. Inline Search & Native KDE Drawer
    Item {
        id: drawerViewport
        objectName: "clockDashboardWeatherDrawer"
        Layout.fillWidth: true
        implicitHeight: root.pickerExpanded ? drawerColumn.implicitHeight : 0
        Layout.preferredHeight: implicitHeight
        opacity: root.pickerExpanded ? 1.0 : 0.0
        visible: implicitHeight > 0 || opacity > 0
        clip: true

        Behavior on implicitHeight {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.drawer
            }
        }

        Behavior on opacity {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.ease
            }
        }

        ColumnLayout {
            id: drawerColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: Kirigami.Units.smallSpacing

            MenuSeparator {
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                TextField {
                    id: searchInput
                    objectName: "clockDashboardWeatherSearchInput"
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search city or commune...")
                    Accessible.name: qsTr("Search weather location")
                    Keys.onReturnPressed: root.submitSearch()
                    Keys.onEnterPressed: root.submitSearch()
                }

                Button {
                    id: searchSubmitBtn
                    objectName: "clockDashboardWeatherSearchSubmit"
                    PunchiPointerCursor {}
                    text: qsTr("Search")
                    enabled: searchInput.text.trim().length >= 2
                        && !(root.weather && root.weather.searching)
                    onClicked: root.submitSearch()

                    contentItem: Label {
                        text: searchSubmitBtn.text
                        color: searchSubmitBtn.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }

                    background: Rectangle {
                        radius: Kirigami.Units.cornerRadius
                        color: searchSubmitBtn.enabled
                            ? Qt.alpha(Kirigami.Theme.highlightColor, searchSubmitBtn.pressed
                                ? 0.30 : (searchSubmitBtn.hovered ? 0.24 : 0.16))
                            : Qt.alpha(Kirigami.Theme.textColor, 0.05)
                        border.width: 1
                        border.color: searchSubmitBtn.visualFocus
                            ? Kirigami.Theme.focusColor
                            : (searchSubmitBtn.enabled
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.52)
                                : Qt.alpha(Kirigami.Theme.textColor, 0.10))
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Label {
                    text: qsTr("Units:")
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }

                Repeater {
                    model: [
                        { id: "system", label: qsTr("System") },
                        { id: "celsius", label: qsTr("°C") },
                        { id: "fahrenheit", label: qsTr("°F") }
                    ]
                    delegate: ToolButton {
                        id: unitBtn
                        required property var modelData
                        objectName: "clockDashboardWeatherUnit-" + modelData.id
                        PunchiPointerCursor {}
                        checkable: true
                        checked: root.unitMode === modelData.id
                        text: modelData.label
                        font: Kirigami.Theme.smallFont
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: checked
                        onClicked: root.unitPreferenceChanged(modelData.id)
                    }
                }

                Item { Layout.fillWidth: true }

                ToolButton {
                    objectName: "clockDashboardWeatherClearLocation"
                    visible: root.configured
                    PunchiPointerCursor {}
                    text: qsTr("Clear")
                    icon.name: "edit-clear"
                    onClicked: {
                        if (root.weather) root.weather.clearLocation()
                        searchInput.text = ""
                        root.searchSubmitted = false
                    }
                }
            }

            Label {
                objectName: "clockDashboardWeatherSearchStatus"
                visible: root.weather !== null && (root.weather.searching
                    || root.weather.searchError !== ""
                    || (root.searchSubmitted && root.searchResults.length === 0))
                text: {
                    if (!root.weather) return ""
                    if (root.weather.searching) return qsTr("Searching...")
                    if (root.weather.searchError !== "") return qsTr("Location search failed.")
                    return qsTr("No matching cities found.")
                }
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            ColumnLayout {
                objectName: "clockDashboardWeatherResultsList"
                visible: root.searchResults.length > 0
                Layout.fillWidth: true
                spacing: 2

                Repeater {
                    model: root.searchResults
                    delegate: ItemDelegate {
                        id: resultRow
                        required property var modelData
                        required property int index
                        objectName: "clockDashboardWeatherResult-" + resultRow.index
                        PunchiPointerCursor {}
                        Layout.fillWidth: true
                        text: modelData.displayName || modelData.name
                        icon.name: "mark-location-symbolic"
                        onClicked: root.chooseLocation(resultRow.modelData)

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            Kirigami.Icon {
                                source: "mark-location-symbolic"
                                fallback: "mark-location"
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: implicitWidth
                                Accessible.ignored: true
                            }
                            Label {
                                text: resultRow.modelData.displayName || resultRow.modelData.name
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                            Label {
                                visible: !!(resultRow.modelData.country && resultRow.modelData.country.length > 0)
                                text: resultRow.modelData.country || ""
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.disabledTextColor
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }

            Label {
                objectName: "clockDashboardWeatherDrawerNote"
                text: qsTr("KDE's Weather widget manages its own panel stations via Plasma services, while cities chosen here use Open-Meteo and follow KDE regional units.")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.configured

                ToolButton {
                    visible: root.configured && root.plasmaWeatherAvailable
                    PunchiPointerCursor {}
                    icon.name: "weather-few-clouds"
                    text: qsTr("KDE Weather")
                    onClicked: root.plasmaWeatherRequested()
                }
                ToolButton {
                    visible: root.configured
                    PunchiPointerCursor {}
                    icon.name: "preferences-desktop-locale"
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
                Item { Layout.fillWidth: true }
            }
        }
    }
}
