// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config"
import "../../config/PunchiClockPresets.js" as PunchiClockPresets

TestCase {
    id: test
    name: "ClockFormat"
    when: windowShown

    PunchiClockFormat { id: format }
    readonly property var sampleDate: new Date(2026, 11, 3, 9, 8, 7)
    readonly property var spanish: Qt.locale("es_CL")
    readonly property var english: Qt.locale("en_US")
    readonly property var german: Qt.locale("de_DE")

    function test_timePresets(): void {
        verify(PunchiClockPresets.showsSeconds("24h-seconds"))
        verify(!PunchiClockPresets.showsSeconds("24h"))
        verify(!PunchiClockPresets.showsSeconds("system"))
        compare(format.timeText(sampleDate, spanish, "system"),
            sampleDate.toLocaleTimeString(spanish, Locale.ShortFormat))
        compare(format.timeText(sampleDate, spanish, "24h"), "09:08")
        compare(format.timeText(sampleDate, spanish, "24h-seconds"), "09:08:07")
        const midnight = new Date(2026, 11, 3, 0, 0, 0)
        compare(format.timeText(midnight, spanish, "24h-seconds"), "00:00:00")
        compare(format.timeText(sampleDate, spanish, "unknown"),
            sampleDate.toLocaleTimeString(spanish, Locale.ShortFormat))
    }

    function test_spanishDatePresetsMatchTheRequestedTemplates(): void {
        compare(format.dateText(sampleDate, spanish, "system"),
            sampleDate.toLocaleDateString(spanish, Locale.ShortFormat))
        compare(format.dateText(sampleDate, spanish, "numeric-short"), "03/12/26")
        compare(format.dateText(sampleDate, spanish, "numeric-long"), "03/12/2026")
        compare(format.dateText(sampleDate, spanish, "named-abbreviated"),
            "jue 3 dic")
        compare(format.dateText(sampleDate, spanish, "named-short"),
            "jueves 03 de diciembre 26")
        compare(format.dateText(sampleDate, spanish, "named-long"),
            "jueves 03 de diciembre de 2026")
        compare(format.dateText(sampleDate, spanish, "hidden"), "")
    }

    function test_otherLocalesKeepTheirOwnOrderAndNames(): void {
        compare(format.dateText(sampleDate, english, "numeric-short"), "12/3/26")
        compare(format.dateText(sampleDate, english, "numeric-long"), "12/3/2026")
        compare(format.dateText(sampleDate, english, "named-abbreviated"),
            "Thu, Dec 3")
        compare(format.dateText(sampleDate, english, "named-short"),
            "Thursday, December 3, 26")
        compare(format.dateText(sampleDate, english, "named-long"),
            "Thursday, December 3, 2026")
        compare(format.dateText(sampleDate, german, "numeric-short"), "03.12.26")
        compare(format.dateText(sampleDate, german, "numeric-long"), "03.12.2026")
        compare(format.dateText(sampleDate, german, "named-long"),
            "Donnerstag, 3. Dezember 2026")
    }

    function test_clockCombinesTimeAndDateOnlyWhenPresent(): void {
        compare(format.clockText(sampleDate, spanish, "24h-seconds", "named-long"),
            "09:08:07  ·  jueves 03 de diciembre de 2026")
        compare(format.clockText(sampleDate, spanish, "24h", "hidden"), "09:08")
        compare(format.clockText(sampleDate, english, "system", "hidden"),
            sampleDate.toLocaleTimeString(english, Locale.ShortFormat))
    }

    function test_variantsOfferTheBriefDateAndTimeOnly(): void {
        const named = format.clockVariants(sampleDate, spanish, "24h-seconds", "named-long")
        compare(named.full, "09:08:07  ·  jueves 03 de diciembre de 2026")
        compare(named.brief, "09:08:07  ·  jueves 03 de diciembre 26")
        compare(named.timeOnly, "09:08:07")
        compare(named.hasDate, true)

        const namedShort = format.clockVariants(sampleDate, spanish, "24h", "named-short")
        compare(namedShort.full, "09:08  ·  jueves 03 de diciembre 26")
        compare(namedShort.brief, "09:08  ·  jue 3 dic")

        const namedAbbrev = format.clockVariants(sampleDate, spanish, "24h", "named-abbreviated")
        compare(namedAbbrev.full, "09:08  ·  jue 3 dic")
        compare(namedAbbrev.brief, "09:08  ·  03/12/26")

        const numericLong = format.clockVariants(sampleDate, spanish, "24h", "numeric-long")
        compare(numericLong.full, "09:08  ·  03/12/2026")
        compare(numericLong.brief, "09:08  ·  03/12/26")

        const numericShort = format.clockVariants(sampleDate, spanish, "24h", "numeric-short")
        compare(numericShort.brief, "")

        const system = format.clockVariants(sampleDate, spanish, "system", "system")
        compare(system.brief, "")
        compare(system.hasDate, true)

        const hidden = format.clockVariants(sampleDate, spanish, "24h-seconds", "hidden")
        compare(hidden.full, "09:08:07")
        compare(hidden.brief, "")
        compare(hidden.hasDate, false)
    }
}
