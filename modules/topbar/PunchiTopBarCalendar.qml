// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Monthly calendar of the clock popup. The viewed month starts at the current
// month when the popup opens and stays put while it remains open, even when the
// clock crosses midnight. Week start, weekday names and date text follow the
// system locale. The grid is a plain Qt Quick layout over Calendar-scale dates
// so its day data is explicit and testable.
ColumnLayout {
    id: root
    property date now: new Date()
    property var locale: Qt.locale()
    property bool compact: false
    property bool fillHeight: false
    property var holidayService: null
    property var holidays: ({})
    property int displayedYear: root.now.getFullYear()
    property int displayedMonth: root.now.getMonth()
    objectName: "topBarCalendar"
    readonly property int cellWidth: Math.floor(Kirigami.Units.gridUnit * (root.compact ? 1.75 : 2.2))
    readonly property int cellHeight: Math.round(Kirigami.Units.gridUnit * (root.compact ? 1.4 : 1.7))
    readonly property int weekColumnWidth: Math.floor(Kirigami.Units.gridUnit * (root.compact ? 1.45 : 1.7))
    readonly property int weekGap: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.5))
    readonly property int daysGridWidth: root.cellWidth * 7
    readonly property int calendarWidth: root.weekColumnWidth + root.weekGap + root.daysGridWidth
    // Qt::DayOfWeek is 1..7 with Monday first; JavaScript Date.getDay() is
    // 0..6 with Sunday first.
    readonly property int firstWeekday: root.locale.firstDayOfWeek % 7
    readonly property date firstOfMonth: new Date(root.displayedYear, root.displayedMonth, 1)
    readonly property int leadingDays: (root.firstOfMonth.getDay() - root.firstWeekday + 7) % 7
    readonly property var cells: {
        const result = []
        const start = new Date(root.displayedYear, root.displayedMonth, 1 - root.leadingDays)
        for (let index = 0; index < 42; ++index)
            result.push(new Date(start.getFullYear(), start.getMonth(),
                start.getDate() + index))
        return result
    }
    readonly property var effectiveHolidays: root.holidayService
        ? root.holidayService.holidaysForGrid(root.cells)
        : (root.holidays || ({}))
    spacing: Kirigami.Units.smallSpacing
    function isoDate(date): string {
        const y = String(date.getFullYear()).padStart(4, "0")
        const m = String(date.getMonth() + 1).padStart(2, "0")
        const d = String(date.getDate()).padStart(2, "0")
        return y + "-" + m + "-" + d
    }
    function holidaysForDate(date): var {
        const map = root.effectiveHolidays
        if (!map) return []
        const list = map[root.isoDate(date)]
        return list && list.length > 0 ? list : []
    }
    function focusFirst(): void { previous.forceActiveFocus(Qt.PopupFocusReason) }
    function openCurrentMonth(): void {
        root.displayedYear = root.now.getFullYear()
        root.displayedMonth = root.now.getMonth()
    }
    function showPreviousMonth(): void {
        if (root.displayedMonth === 0) {
            root.displayedMonth = 11
            root.displayedYear -= 1
        } else {
            root.displayedMonth -= 1
        }
    }
    function showNextMonth(): void {
        if (root.displayedMonth === 11) {
            root.displayedMonth = 0
            root.displayedYear += 1
        } else {
            root.displayedMonth += 1
        }
    }
    function isToday(date): bool {
        return date.getFullYear() === root.now.getFullYear()
            && date.getMonth() === root.now.getMonth()
            && date.getDate() === root.now.getDate()
    }
    // ISO-8601 week number calculated in UTC to avoid daylight-saving shifts.
    function isoWeekNumber(date): int {
        const utcDate = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()))
        const isoDay = utcDate.getUTCDay() || 7
        utcDate.setUTCDate(utcDate.getUTCDate() + 4 - isoDay)
        const yearStart = new Date(Date.UTC(utcDate.getUTCFullYear(), 0, 1))
        return Math.ceil((((utcDate - yearStart) / 86400000) + 1) / 7)
    }
    function rowHasToday(rowIndex): bool {
        const start = rowIndex * 7
        for (let offset = 0; offset < 7; ++offset) {
            if (root.isToday(root.cells[start + offset]))
                return true
        }
        return false
    }
    RowLayout {
        Layout.fillWidth: true
        ToolButton {
            id: previous
            objectName: "topBarCalendarPrevious"
            PunchiPointerCursor {}
            icon.name: "go-previous"
            Accessible.name: qsTr("Previous month")
            onClicked: root.showPreviousMonth()
        }
        Label {
            objectName: "topBarCalendarMonth"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: new Date(root.displayedYear, root.displayedMonth, 1)
                .toLocaleDateString(root.locale, "MMMM yyyy")
            textFormat: Text.PlainText
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
        }
        ToolButton {
            id: next
            objectName: "topBarCalendarNext"
            PunchiPointerCursor {}
            icon.name: "go-next"
            Accessible.name: qsTr("Next month")
            onClicked: root.showNextMonth()
        }
    }
    Rectangle {
        objectName: "topBarCalendarWeekdayStrip"
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: root.calendarWidth
        implicitHeight: root.cellHeight
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        RowLayout {
            anchors.fill: parent
            spacing: root.weekGap

            Label {
                objectName: "topBarCalendarWeekHeader"
                Layout.preferredWidth: root.weekColumnWidth
                Layout.preferredHeight: root.cellHeight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: qsTr("Wk")
                textFormat: Text.PlainText
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                font.weight: Font.DemiBold
                color: Qt.alpha(Kirigami.Theme.textColor, 0.72)
                elide: Text.ElideRight
            }

            DayOfWeekRow {
                locale: root.locale
                Layout.preferredWidth: root.daysGridWidth
                Layout.preferredHeight: root.cellHeight
            }
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: root.calendarWidth
        spacing: root.weekGap

        Rectangle {
            Layout.preferredWidth: root.weekColumnWidth
            implicitHeight: weekColumn.implicitHeight
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            Column {
                id: weekColumn
                objectName: "topBarCalendarWeekColumn"
                width: parent.width
                spacing: 0
                Repeater {
                    model: 6
                    delegate: Item {
                        id: weekItem
                        required property int index
                        // Column 3 (middle of the 7-day row) always shares the row's canonical ISO week
                        // regardless of whether the user's locale starts on Sunday or Monday.
                        readonly property int weekNumber: root.isoWeekNumber(root.cells[index * 7 + 3])
                        readonly property bool hasCurrentWeek: root.rowHasToday(index)
                        width: root.weekColumnWidth
                        height: root.cellHeight
                        Rectangle {
                            visible: weekItem.hasCurrentWeek
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 2
                            anchors.rightMargin: 2
                            height: Math.round(parent.height * 0.78)
                            radius: Math.max(2, Kirigami.Units.cornerRadius - 1)
                            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                            Accessible.ignored: true
                        }
                        Label {
                            objectName: "topBarCalendarWeekNumber-" + weekItem.index
                            anchors.centerIn: parent
                            text: weekItem.weekNumber
                            textFormat: Text.PlainText
                            font.family: Kirigami.Theme.smallFont.family
                            font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                            font.weight: weekItem.hasCurrentWeek ? Font.Bold : Font.DemiBold
                            color: weekItem.hasCurrentWeek
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.68)
                        }
                    }
                }
            }
        }

        Grid {
            id: grid
            objectName: "topBarCalendarGrid"
            Layout.preferredWidth: root.daysGridWidth
            columns: 7
            spacing: 0
            Repeater {
                model: 42
                delegate: Item {
                    id: cellItem
                    required property int index
                    readonly property date cellDate: root.cells[index]
                    readonly property bool inMonth: cellDate.getMonth() === root.displayedMonth
                        && cellDate.getFullYear() === root.displayedYear
                    readonly property bool today: root.isToday(cellDate)
                    readonly property var dayHolidays: root.holidaysForDate(cellDate)
                    readonly property bool isHoliday: dayHolidays.length > 0
                    readonly property string holidayText: isHoliday ? dayHolidays.join("\n") : ""
                    objectName: "topBarCalendarDay-" + cellItem.index
                    implicitWidth: root.cellWidth
                    implicitHeight: root.cellHeight
                    Accessible.description: cellItem.isHoliday ? cellItem.dayHolidays.join(", ") : ""
                    Rectangle {
                        objectName: "topBarCalendarDayRing-" + cellItem.index
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height)
                        height: width
                        radius: width / 2
                        color: cellItem.today ? Kirigami.Theme.highlightColor : "transparent"
                        border.width: cellItem.today && cellItem.isHoliday ? 2 : 0
                        border.color: Kirigami.Theme.negativeTextColor
                        Accessible.ignored: true
                    }
                    Label {
                        objectName: "topBarCalendarDayLabel-" + cellItem.index
                        anchors.centerIn: parent
                        text: cellItem.cellDate.getDate()
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: cellItem.today ? Kirigami.Theme.highlightedTextColor
                            : cellItem.isHoliday
                                ? (cellItem.inMonth
                                    ? Kirigami.Theme.negativeTextColor
                                    : Qt.alpha(Kirigami.Theme.negativeTextColor, 0.55))
                                : cellItem.inMonth
                                    ? Kirigami.Theme.textColor
                                    : Kirigami.Theme.disabledTextColor
                    }
                    HoverHandler {
                        id: holidayHover
                        enabled: cellItem.isHoliday
                    }
                    PunchiBalloonTooltip {
                        objectName: "topBarCalendarHolidayTooltip-" + cellItem.index
                        targetItem: cellItem
                        text: cellItem.holidayText
                        textFormat: Text.PlainText
                        visible: cellItem.isHoliday && holidayHover.hovered
                    }
                }
            }
        }
    }
    Item {
        visible: root.fillHeight
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    Button {
        objectName: "topBarCalendarToday"
        PunchiPointerCursor {}
        Layout.fillWidth: true
        text: qsTr("Today")
        Accessible.name: text
        onClicked: root.openCurrentMonth()
    }
}
