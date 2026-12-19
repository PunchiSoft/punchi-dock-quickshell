// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Printers and print jobs status balloon: lists configured CUPS printers,
// active jobs with Cancel controls, and launchers for KDE Print Queue / Settings.
ColumnLayout {
    id: root
    property var control: null
    property bool active: false
    objectName: "topBarPrintersControl"
    spacing: Kirigami.Units.smallSpacing

    readonly property bool available: !!(root.control && root.control.available)
    readonly property bool printing: !!(root.control && root.control.printing)
    readonly property bool hasError: !!(root.control && root.control.hasError)
    readonly property var printers: root.control && Array.isArray(root.control.printers)
        ? root.control.printers : []
    readonly property var jobs: root.control && Array.isArray(root.control.jobs)
        ? root.control.jobs : []
    readonly property string lastError: root.control && root.control.lastError
        ? String(root.control.lastError) : ""

    function focusFirst(): void {
        if (refreshBtn.visible && refreshBtn.enabled)
            refreshBtn.forceActiveFocus(Qt.PopupFocusReason)
    }

    onActiveChanged: {
        if (root.active && root.control && typeof root.control.refresh === "function")
            root.control.refresh()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: root.hasError ? "printer-error-symbolic" : "printer-symbolic"
            fallback: "printer"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: root.hasError
                ? Kirigami.Theme.negativeTextColor
                : (root.printing ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor)
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: qsTr("Printers")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Rectangle {
            objectName: "topBarPrintersStatusBadge"
            visible: root.available && (root.jobs.length > 0 || root.hasError)
            radius: height / 2
            implicitHeight: badgeLabel.implicitHeight + Kirigami.Units.smallSpacing
            implicitWidth: badgeLabel.implicitWidth + Kirigami.Units.mediumSpacing * 2
            color: root.hasError
                ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.18)
                : Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
            border.width: 1
            border.color: root.hasError
                ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.45)
                : Qt.alpha(Kirigami.Theme.highlightColor, 0.45)

            Label {
                id: badgeLabel
                anchors.centerIn: parent
                text: root.jobs.length > 0
                    ? qsTr("%n job(s)", "", root.jobs.length)
                    : qsTr("Attention")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: root.hasError ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
                textFormat: Text.PlainText
            }
        }

        ToolButton {
            id: refreshBtn
            objectName: "topBarPrintersRefresh"
            PunchiPointerCursor {}
            visible: root.available
            display: AbstractButton.IconOnly
            icon.name: "view-refresh-symbolic"
            Accessible.name: qsTr("Refresh printers")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Refresh printers")
            onClicked: if (root.control && typeof root.control.refresh === "function") root.control.refresh()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Label {
        objectName: "topBarPrintersError"
        visible: root.lastError.length > 0
        Layout.fillWidth: true
        text: root.lastError
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.negativeTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    Label {
        objectName: "topBarPrintersEmpty"
        visible: !root.available || root.printers.length === 0
        Layout.fillWidth: true
        text: root.available
            ? qsTr("No printers configured.")
            : qsTr("CUPS printing service is unavailable.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    ColumnLayout {
        objectName: "topBarPrintersList"
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available && root.printers.length > 0

        Repeater {
            model: root.printers
            delegate: Rectangle {
                id: printerRow
                required property var modelData
                required property int index
                readonly property bool rowError: printerRow.modelData.hasError === true
                objectName: "topBarPrinterRow-" + printerRow.index
                Layout.fillWidth: true
                implicitHeight: printerRowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                border.width: 1
                border.color: printerRow.rowError
                    ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.35)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.12)

                RowLayout {
                    id: printerRowLayout
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: printerRow.rowError ? "printer-error-symbolic" : "printer-symbolic"
                        fallback: "printer"
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        isMask: true
                        color: printerRow.rowError
                            ? Kirigami.Theme.negativeTextColor
                            : Kirigami.Theme.textColor
                        Accessible.ignored: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Label {
                            Layout.fillWidth: true
                            text: String(printerRow.modelData.displayName || printerRow.modelData.name || "")
                            font.weight: printerRow.modelData.isDefault ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        Label {
                            Layout.fillWidth: true
                            text: {
                                const parts = []
                                const st = String(printerRow.modelData.stateText || "")
                                if (st.length > 0) parts.push(st)
                                const loc = String(printerRow.modelData.location || "")
                                if (loc.length > 0) parts.push(loc)
                                const rsn = String(printerRow.modelData.stateReasons || "")
                                if (rsn.length > 0) parts.push(rsn)
                                return parts.join(" · ")
                            }
                            font: Kirigami.Theme.smallFont
                            color: printerRow.rowError
                                ? Kirigami.Theme.negativeTextColor
                                : Kirigami.Theme.disabledTextColor
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        objectName: "topBarPrintJobsSection"
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available && root.jobs.length > 0

        Label {
            Layout.fillWidth: true
            text: qsTr("Active print jobs")
            font.family: Kirigami.Theme.smallFont.family
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.disabledTextColor
            textFormat: Text.PlainText
        }

        Repeater {
            model: root.jobs
            delegate: RowLayout {
                id: jobRow
                required property var modelData
                required property int index
                objectName: "topBarPrintJobRow-" + jobRow.index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Label {
                        Layout.fillWidth: true
                        text: String(jobRow.modelData.title || "")
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Label {
                        Layout.fillWidth: true
                        text: [
                            String(jobRow.modelData.printerName || ""),
                            String(jobRow.modelData.stateText || "")
                        ].filter(s => s.length > 0).join(" · ")
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                ToolButton {
                    objectName: "topBarPrintJobCancel-" + jobRow.index
                    PunchiPointerCursor {}
                    display: AbstractButton.IconOnly
                    icon.name: "dialog-cancel"
                    Accessible.name: qsTr("Cancel %1").arg(String(jobRow.modelData.title || ""))
                    ToolTip.visible: hovered
                    ToolTip.text: qsTr("Cancel job")
                    onClicked: {
                        if (root.control && typeof root.control.cancelJob === "function") {
                            root.control.cancelJob(
                                String(jobRow.modelData.printerName || ""),
                                Number(jobRow.modelData.id || 0))
                        }
                    }
                }
            }
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: !!(root.control && (root.control.queueAppAvailable || root.control.settingsAvailable))

        ToolButton {
            objectName: "topBarPrintersOpenQueue"
            visible: !!(root.control && root.control.queueAppAvailable)
            PunchiPointerCursor {}
            icon.name: "document-print-preview-symbolic"
            text: qsTr("Print Queue")
            Accessible.name: text
            onClicked: if (root.control && typeof root.control.openQueue === "function") root.control.openQueue()
        }

        ToolButton {
            objectName: "topBarPrintersSettings"
            visible: !!(root.control && root.control.settingsAvailable)
            PunchiPointerCursor {}
            icon.name: "configure"
            text: qsTr("Printers Settings")
            Accessible.name: text
            onClicked: if (root.control && typeof root.control.openSettings === "function") root.control.openSettings()
        }
    }
}
