// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import "../adapters/kde"
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive offline public-holiday facade shared by the Dashboard calendar,
// standalone calendar popup, and Calendar settings section.
QtObject {
    id: root
    property bool enabled: true
    property string regionSetting: "auto"
    property string weatherCountry: ""

    readonly property PunchiHolidayAdapter adapter: PunchiHolidayAdapter {
        regionSetting: root.regionSetting
        weatherCountry: root.weatherCountry
    }
    readonly property string effectiveRegionCode: root.adapter.effectiveRegionCode
    readonly property string effectiveRegionName: root.adapter.effectiveRegionName
    readonly property var availableRegions: PunchiNativeLists.toArray(root.adapter.availableRegions)

    function isoDate(date): string {
        const y = String(date.getFullYear()).padStart(4, "0")
        const m = String(date.getMonth() + 1).padStart(2, "0")
        const d = String(date.getDate()).padStart(2, "0")
        return y + "-" + m + "-" + d
    }

    function holidaysForGrid(cells): var {
        if (!root.enabled || !cells || cells.length === 0) return ({})
        const first = cells[0]
        const last = cells[cells.length - 1]
        if (!first || !last) return ({})
        return root.adapter.holidaysForRange(root.isoDate(first), root.isoDate(last)) || ({})
    }
}
