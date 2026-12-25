// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Offline KF6::Holidays boundary for calendar public holidays.
QtObject {
    id: root
    property string regionSetting: "auto"
    property string weatherCountry: ""
    readonly property Native.HolidayProvider backend: Native.HolidayProvider {
        regionSetting: root.regionSetting
        weatherCountry: root.weatherCountry
    }
    readonly property string effectiveRegionCode: backend.effectiveRegionCode
    readonly property string effectiveRegionName: backend.effectiveRegionName
    readonly property var availableRegions: backend.availableRegions
    function holidaysForRange(startIso: string, endIso: string): var {
        return backend.holidaysForRange(startIso, endIso)
    }
}
