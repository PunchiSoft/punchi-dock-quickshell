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
    property bool hostActive: true
    property bool reducedMotion: false
    property bool verticalCompact: false
    property bool pickerOpen: false

    signal pickerToggleRequested(Item anchor)
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal unitPreferenceChanged(string unit)

    objectName: "clockDashboardWeatherCard"
    padding: Kirigami.Units.mediumSpacing
    spacing: Kirigami.Units.smallSpacing

    readonly property bool configured: !!(root.weather && root.weather.configured === true)
    readonly property bool hasForecast: !!(root.weather && root.weather.hasForecast === true)
    readonly property bool waitingForForecast: root.configured
        && !!(root.weather && root.weather.loadingForecast === true)
        && !root.hasForecast
    readonly property string unitMode: root.weather && root.weather.unitMode
        ? String(root.weather.unitMode) : "system"
    readonly property string atmosphereKind: {
        if (!root.configured || !root.hasForecast)
            return "none"
        const icon = root.weather && root.weather.iconName ? String(root.weather.iconName) : ""
        const key = root.weather && root.weather.conditionKey ? String(root.weather.conditionKey) : ""
        const night = icon.indexOf("-night") >= 0
        if (key === "clear" || icon.indexOf("weather-clear") >= 0)
            return night ? "clear-night" : "clear-day"
        if (key === "partly-cloudy" || icon.indexOf("few-clouds") >= 0)
            return night ? "clear-night" : "partly-cloudy-day"
        if (key === "thunderstorm" || icon.indexOf("storm") >= 0)
            return "storm"
        if (key === "snow" || icon.indexOf("snow") >= 0)
            return "snow"
        if (key === "rain" || key === "drizzle" || icon.indexOf("rain") >= 0 || icon.indexOf("showers") >= 0)
            return "rain"
        if (key === "cloudy" || key === "fog" || icon.indexOf("clouds") >= 0
                || icon.indexOf("overcast") >= 0 || icon.indexOf("fog") >= 0)
            return "cloudy"
        return "none"
    }
    readonly property bool darkThemeSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5

    function atmosphereTopColor(kind: string, isDark: bool): color {
        switch (kind) {
        case "clear-day": return Qt.alpha("#f59e0b", isDark ? 0.16 : 0.14)
        case "clear-night": return Qt.alpha("#6366f1", isDark ? 0.22 : 0.14)
        case "partly-cloudy-day": return Qt.alpha("#38bdf8", isDark ? 0.15 : 0.14)
        case "cloudy": return Qt.alpha("#94a3b8", isDark ? 0.16 : 0.14)
        case "rain": return Qt.alpha("#0ea5e9", isDark ? 0.18 : 0.15)
        case "storm": return Qt.alpha("#8b5cf6", isDark ? 0.20 : 0.15)
        case "snow": return Qt.alpha("#bae6fd", isDark ? 0.18 : 0.22)
        default: return "transparent"
        }
    }

    function atmosphereBottomColor(kind: string, isDark: bool): color {
        switch (kind) {
        case "clear-day": return Qt.alpha("#38bdf8", isDark ? 0.08 : 0.06)
        case "clear-night": return Qt.alpha("#1e293b", isDark ? 0.24 : 0.08)
        case "partly-cloudy-day": return Qt.alpha("#94a3b8", isDark ? 0.08 : 0.06)
        case "cloudy": return Qt.alpha(Kirigami.Theme.alternateBackgroundColor, isDark ? 0.24 : 0.10)
        case "rain": return Qt.alpha("#334155", isDark ? 0.22 : 0.10)
        case "storm": return Qt.alpha("#1e1b4b", isDark ? 0.24 : 0.10)
        case "snow": return Qt.alpha("#e0f2fe", isDark ? 0.08 : 0.14)
        default: return "transparent"
        }
    }

    backgroundOverlay: Component {
        Rectangle {
            objectName: "clockDashboardWeatherAtmosphere"
            radius: Math.max(0, root.radius - 1)
            clip: true
            color: "transparent"
            Accessible.ignored: true

            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: root.atmosphereTopColor(root.atmosphereKind, root.darkThemeSurface)
                    Behavior on color {
                        enabled: !root.reducedMotion
                        ColorAnimation {
                            duration: root.reducedMotion ? 0 : Kirigami.Units.longDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: PunchiMotion.ease
                        }
                    }
                }
                GradientStop {
                    position: 1.0
                    color: root.atmosphereBottomColor(root.atmosphereKind, root.darkThemeSurface)
                    Behavior on color {
                        enabled: !root.reducedMotion
                        ColorAnimation {
                            duration: root.reducedMotion ? 0 : Kirigami.Units.longDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: PunchiMotion.ease
                        }
                    }
                }
            }

            Kirigami.Icon {
                objectName: "clockDashboardWeatherWatermark"
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Math.round(Kirigami.Units.smallSpacing * 0.5)
                anchors.rightMargin: Kirigami.Units.smallSpacing
                source: root.hasForecast && root.weather.iconName
                    ? root.weather.iconName : "weather-none-available"
                fallback: "weather-none-available"
                implicitWidth: Math.round(Kirigami.Units.iconSizes.huge * 1.1)
                implicitHeight: implicitWidth
                opacity: root.atmosphereKind !== "none" && !root.pickerOpen ? 0.12 : 0.0
                Accessible.ignored: true
                Behavior on opacity {
                    enabled: !root.reducedMotion
                    NumberAnimation {
                        duration: root.reducedMotion ? 0 : Kirigami.Units.longDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: PunchiMotion.ease
                    }
                }
            }
        }
    }

    function focusTrigger(preferredAnchor: Item): void {
        if (preferredAnchor && preferredAnchor.visible && preferredAnchor.enabled) {
            preferredAnchor.forceActiveFocus(Qt.TabFocusReason)
            return
        }
        if (root.configured) {
            const target = root.verticalCompact ? compactEditLocationBtn : editLocationBtn
            if (target && target.visible)
                target.forceActiveFocus(Qt.TabFocusReason)
        } else if (configureBtn && configureBtn.visible) {
            configureBtn.forceActiveFocus(Qt.TabFocusReason)
        }
    }

    // 1A. Configured weather header + bounded forecast body + centered busy slot
    ColumnLayout {
        id: configuredHeader
        objectName: "clockDashboardWeatherConfiguredHeader"
        visible: root.configured
        Layout.fillWidth: true
        Layout.fillHeight: root.verticalCompact
        spacing: Kirigami.Units.smallSpacing

        // Compact mode title header (stays visible during forecast load).
        RowLayout {
            visible: root.verticalCompact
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
                text: qsTr("Weather")
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
        }

        // Non-compact city & controls bar (always reachable even while forecast loads).
        RowLayout {
            visible: !root.verticalCompact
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
                onClicked: root.pickerToggleRequested(editLocationBtn)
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

        // Bounded forecast body: shows matching forecast content or one centered
        // BusyIndicator while awaiting the first matching response.
        Item {
            id: weatherBody
            objectName: "clockDashboardWeatherBody"
            Layout.fillWidth: true
            Layout.fillHeight: root.verticalCompact
            implicitHeight: Math.max(forecastBodyColumn.implicitHeight,
                root.waitingForForecast ? Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing * 2 : 0)

            ColumnLayout {
                id: forecastBodyColumn
                anchors.fill: parent
                visible: !root.waitingForForecast
                spacing: Kirigami.Units.smallSpacing

                Item {
                    visible: root.verticalCompact
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.smallSpacing
                }

                Label {
                    id: heroTempLabel
                    visible: root.verticalCompact
                    text: root.hasForecast
                        ? (root.weather.temperature + root.weather.unitSymbol)
                        : qsTr("—")
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize + 34
                    font.weight: Font.Normal
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }

                RowLayout {
                    Layout.fillWidth: !root.verticalCompact
                    Layout.alignment: root.verticalCompact ? Qt.AlignHCenter : Qt.AlignLeft
                    spacing: Kirigami.Units.smallSpacing * 1.2

                    Rectangle {
                        visible: !root.verticalCompact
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
                            height: width
                            Accessible.ignored: true
                        }
                    }

                    Kirigami.Icon {
                        visible: root.verticalCompact
                        source: root.hasForecast ? root.weather.iconName : "weather-none-available"
                        fallback: "weather-none-available"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.large
                        Layout.preferredHeight: Kirigami.Units.iconSizes.large
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: !root.verticalCompact
                        Layout.maximumWidth: root.verticalCompact ? Kirigami.Units.gridUnit * 8 : Number.POSITIVE_INFINITY
                        Layout.minimumWidth: 0
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            Label {
                                objectName: "clockDashboardWeatherTemp"
                                visible: !root.verticalCompact
                                text: heroTempLabel.text
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize + 3
                                font.weight: Font.Bold
                                textFormat: Text.PlainText
                            }

                            Label {
                                objectName: "clockDashboardWeatherCondition"
                                text: root.hasForecast
                                    ? root.weather.conditionLabel
                                    : qsTr("Unavailable")
                                font: Kirigami.Theme.smallFont
                                color: root.verticalCompact ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                                horizontalAlignment: Text.AlignLeft
                                wrapMode: root.verticalCompact ? Text.Wrap : Text.NoWrap
                                maximumLineCount: root.verticalCompact ? 2 : 1
                                elide: Text.ElideRight
                                Layout.fillWidth: !root.verticalCompact
                                textFormat: Text.PlainText
                            }
                        }

                        Label {
                            visible: root.verticalCompact && root.hasForecast
                            text: root.hasForecast
                                ? qsTr("H %1° · L %2°").arg(root.weather.highTemp).arg(root.weather.lowTemp)
                                : ""
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.disabledTextColor
                            horizontalAlignment: Text.AlignLeft
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    ColumnLayout {
                        visible: !root.verticalCompact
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
                }

                Item {
                    visible: root.verticalCompact
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.smallSpacing
                }

                // 3-day forecast strip
                RowLayout {
                    objectName: "clockDashboardWeatherForecastStrip"
                    visible: root.hasForecast && root.weather
                        && root.weather.dailyForecast && root.weather.dailyForecast.length > 0
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: root.hasForecast && root.weather && root.weather.dailyForecast
                            ? root.weather.dailyForecast : []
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

                            GridLayout {
                                id: dayRow
                                anchors.fill: parent
                                anchors.margins: root.verticalCompact ? 3 : Kirigami.Units.smallSpacing
                                columns: root.verticalCompact ? 1 : 3
                                columnSpacing: 4
                                rowSpacing: 2

                                Label {
                                    text: dayCard.modelData.dayLabel
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    font.weight: Font.DemiBold
                                    color: Kirigami.Theme.disabledTextColor
                                    horizontalAlignment: root.verticalCompact ? Text.AlignHCenter : Text.AlignLeft
                                    Layout.fillWidth: root.verticalCompact
                                    textFormat: Text.PlainText
                                }

                                Kirigami.Icon {
                                    source: dayCard.modelData.iconName
                                    fallback: "weather-none-available"
                                    implicitWidth: Kirigami.Units.iconSizes.small
                                    implicitHeight: implicitWidth
                                    Layout.alignment: root.verticalCompact ? Qt.AlignHCenter : Qt.AlignVCenter
                                    Accessible.ignored: true
                                }

                                Label {
                                    text: qsTr("%1°/%2°").arg(dayCard.modelData.highTemp).arg(dayCard.modelData.lowTemp)
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: root.verticalCompact
                                        ? Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                        : Kirigami.Theme.smallFont.pointSize
                                    color: Kirigami.Theme.textColor
                                    Layout.fillWidth: true
                                    horizontalAlignment: root.verticalCompact ? Text.AlignHCenter : Text.AlignRight
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }

            PunchiBusyIndicator {
                id: weatherBusy
                objectName: "clockDashboardWeatherBusy"
                anchors.fill: parent
                waiting: root.waitingForForecast
                hostActive: root.hostActive
                reducedMotion: root.reducedMotion
                statusText: qsTr("Loading weather forecast")
            }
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

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Button {
                id: configureBtn
                objectName: "clockDashboardWeatherConfigure"
                PunchiPointerCursor {}
                icon.name: "mark-location-symbolic"
                text: root.pickerOpen ? qsTr("Hide search") : qsTr("Configure")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Accessible.name: text
                onClicked: root.pickerToggleRequested(configureBtn)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Button {
                    id: kdeWeatherBtn
                    objectName: "clockDashboardWeatherOpenKdeWidget"
                    visible: root.plasmaWeatherAvailable
                    PunchiPointerCursor {}
                    icon.name: "weather-few-clouds-symbolic"
                    text: qsTr("KDE Weather")
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Accessible.name: text
                    onClicked: root.plasmaWeatherRequested()
                }

                Item {
                    visible: !kdeWeatherBtn.visible
                    Layout.fillWidth: true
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

                ToolButton {
                    id: regionalBtn
                    objectName: "clockDashboardWeatherRegionalButton"
                    PunchiPointerCursor {}
                    icon.name: "globe-symbolic"
                    Accessible.name: qsTr("KDE Regional Settings")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardWeatherRegionalTooltip"
                        targetItem: regionalBtn
                        text: qsTr("KDE Regional Settings")
                        visible: regionalBtn.hovered
                    }
                    onClicked: root.regionalSettingsRequested()
                }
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
            Layout.minimumWidth: 0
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

    // 2B. Vertical compact footer (location + refresh + edit)
    RowLayout {
        visible: root.configured && root.verticalCompact
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(implicitHeight, Kirigami.Units.gridUnit * 1.9)
        spacing: 2

        Label {
            text: root.weather ? root.weather.cityName : ""
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            elide: Text.ElideRight
            Layout.fillWidth: true
            textFormat: Text.PlainText
        }

        ToolButton {
            PunchiPointerCursor {}
            icon.name: "view-refresh"
            enabled: !!(root.weather && !root.weather.loadingForecast)
            Accessible.name: qsTr("Refresh forecast")
            onClicked: if (root.weather) root.weather.refresh(true)
        }

        ToolButton {
            id: compactEditLocationBtn
            objectName: "clockDashboardWeatherEditLocationCompact"
            PunchiPointerCursor {}
            icon.name: "document-edit"
            Accessible.name: qsTr("Change weather location")
            onClicked: root.pickerToggleRequested(compactEditLocationBtn)
        }
    }
}
