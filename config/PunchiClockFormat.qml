// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiClockPresets.js" as PunchiClockPresets

// Formats the top-panel clock from an injected date and locale. The settings
// preview and the bar instantiate this object so both use the same rules. The
// service only chooses the SystemClock precision; this object never reads the
// system clock or persists a preference.
QtObject {
    id: root
    // Two spaces around the separator match the clock that existed before the
    // format preference, so an old profile looks unchanged.
    readonly property string separator: "  ·  "

    function pad2(value): string {
        return value < 10 ? "0" + value : "" + value
    }

    function isSpanish(locale): bool {
        return locale && typeof locale.name === "string"
            && locale.name.substring(0, 2) === "es"
    }

    function withYearDigits(pattern, digits): string {
        if (pattern.indexOf("yyyy") >= 0)
            return digits === 4 ? pattern : pattern.replace(/yyyy/g, "yy")
        if (pattern.indexOf("yy") >= 0)
            return digits === 2 ? pattern : pattern.replace(/yy/g, "yyyy")
        return pattern + (digits === 2 ? " yy" : " yyyy")
    }

    function abbreviatedNamedPattern(pattern): string {
        return pattern
            .replace(/dddd/g, "ddd")
            .replace(/MMMM/g, "MMM")
            .replace(/,?\s*y+\s*/g, "")
            .replace(/\s{2,}/g, " ")
            .replace(/^[\s,]+|[\s,]+$/g, "")
    }

    function timeText(date, locale, preset): string {
        if (preset === PunchiClockPresets.time24Seconds)
            return root.pad2(date.getHours()) + ":" + root.pad2(date.getMinutes())
                + ":" + root.pad2(date.getSeconds())
        if (preset === PunchiClockPresets.time24)
            return root.pad2(date.getHours()) + ":" + root.pad2(date.getMinutes())
        return date.toLocaleTimeString(locale, Locale.ShortFormat)
    }

    function dateText(date, locale, preset): string {
        if (preset === PunchiClockPresets.dateHidden)
            return ""
        if (preset === PunchiClockPresets.dateNumericShort) {
            if (root.isSpanish(locale))
                return date.toLocaleDateString(locale, "dd/MM/yy")
            return date.toLocaleDateString(locale,
                root.withYearDigits(locale.dateFormat(Locale.ShortFormat), 2))
        }
        if (preset === PunchiClockPresets.dateNumericLong) {
            if (root.isSpanish(locale))
                return date.toLocaleDateString(locale, "dd/MM/yyyy")
            return date.toLocaleDateString(locale,
                root.withYearDigits(locale.dateFormat(Locale.ShortFormat), 4))
        }
        if (preset === PunchiClockPresets.dateNamedAbbreviated) {
            if (root.isSpanish(locale))
                return date.toLocaleDateString(locale, "ddd d MMM").replace(/\./g, "")
            return date.toLocaleDateString(locale,
                root.abbreviatedNamedPattern(locale.dateFormat(Locale.LongFormat)))
        }
        if (preset === PunchiClockPresets.dateNamedShort) {
            if (root.isSpanish(locale))
                return date.toLocaleDateString(locale, "dddd dd 'de' MMMM yy")
            return date.toLocaleDateString(locale,
                root.withYearDigits(locale.dateFormat(Locale.LongFormat), 2))
        }
        if (preset === PunchiClockPresets.dateNamedLong) {
            if (root.isSpanish(locale))
                return date.toLocaleDateString(locale, "dddd dd 'de' MMMM 'de' yyyy")
            return date.toLocaleDateString(locale, Locale.LongFormat)
        }
        return date.toLocaleDateString(locale, Locale.ShortFormat)
    }

    function clockText(date, locale, timePreset, datePreset): string {
        const time = root.timeText(date, locale, timePreset)
        const datePart = root.dateText(date, locale, datePreset)
        return datePart.length > 0 ? time + root.separator + datePart : time
    }

    // Returns the three texts the bar can choose from. `brief` is empty when
    // the selected date has no shorter form; `timeOnly` is always available.
    function clockVariants(date, locale, timePreset, datePreset): var {
        const time = root.timeText(date, locale, timePreset)
        const datePart = root.dateText(date, locale, datePreset)
        const briefPreset = PunchiClockPresets.briefDatePreset(datePreset)
        const briefDate = briefPreset.length > 0
            ? root.dateText(date, locale, briefPreset) : ""
        return {
            full: datePart.length > 0 ? time + root.separator + datePart : time,
            brief: briefDate.length > 0 ? time + root.separator + briefDate : "",
            timeOnly: time,
            hasDate: datePart.length > 0
        }
    }
}
