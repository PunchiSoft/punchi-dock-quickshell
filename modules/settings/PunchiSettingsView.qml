// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../services"
import "../../components"

Pane {
    id: root
    objectName: "dockSettingsView"
    required property PunchiShellSettings settings
    property var applicationCatalog: null
    property var autostart: null
    property var license: null
    property var recentApplications: null
    property var updates: null
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null
    property var systemTray: null
    // Injected native KWin action owner for the Windows category. The view stays
    // import-clean so Qt Quick Test can pass a double or leave it null.
    property var tilingEditor: null
    property var minimizeEffectController: null
    property var radialSwitcher: null
    property var radialShortcutHints: null
    property var kdeTools: null
    property int currentPage: 1
    property bool hasPendingChanges: false
    property bool aboutDialogOpen: false
    readonly property bool addingItem: itemsPage.addingItem
    signal applyRequested()
    signal acceptRequested()
    signal closeRequested()
    Shortcut {
        sequence: "Escape"
        enabled: root.addingItem
        onActivated: root.cancelAddingItem(true)
    }
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    palette.window: Kirigami.Theme.backgroundColor
    palette.windowText: Kirigami.Theme.textColor
    font: Kirigami.Theme.defaultFont
    padding: Kirigami.Units.largeSpacing * 2
    implicitWidth: Kirigami.Units.gridUnit * 54
    // Preserve enough preferred height for the unified item picker.
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 32,
        Math.max(generalPage.implicitHeight, Math.max(dockPage.implicitHeight,
            Math.max(popupsPage.implicitHeight,
                Math.max(profilePage.implicitHeight, Math.max(menuPage.implicitHeight,
                    Math.max(panelPage.implicitHeight, windowsPage.implicitHeight))))))
        + padding * 2 + footer.implicitHeight + Kirigami.Units.largeSpacing)
    function focusFirst(): void {
        if (currentPage === 0) itemsPage.focusFirst()
        else if (currentPage === 1) generalPage.focusFirst()
        else if (currentPage === 2) popupsPage.focusFirst()
        else if (currentPage === 3) aboutPage.focusFirst()
        else if (currentPage === 5) menuPage.focusFirst()
        else if (currentPage === 6) panelPage.focusFirst()
        else if (currentPage === 7) windowsPage.focusFirst()
        else if (currentPage === 8) dockPage.focusFirst()
        else profilePage.focusFirst()
    }
    function cancelAddingItem(restoreFocus: bool): void { itemsPage.cancelAddItem(restoreFocus) }
    function clearSelection(): void { itemsPage.clearSelection() }
    function openPanelTab(index: int): void {
        openPanelSection(index, "")
    }
    function openPanelSection(index: int, section: string): void {
        root.currentPage = 6
        panelPage.selectTab(index)
        const focused = section.length > 0 ? panelPage.focusSection(section) : null
        if (!focused && section.length === 0) panelPage.focusFirst()
        const anchor = section.length > 0 ? panelPage.revealAnchorForSection(section) : null
        if (anchor || focused) {
            Qt.callLater(function() {
                if (root.currentPage !== 6) return
                if (anchor) root.ensureFocusedVisible(anchor)
                if (focused) root.ensureFocusedVisible(focused)
            })
        }
    }
    function scrollTarget(pageIndex: int): var {
        switch (pageIndex) {
        case 1: return {page: generalPage, viewport: generalViewport}
        case 2: return {page: popupsPage, viewport: popupViewport}
        case 3: return {page: aboutPage, viewport: aboutViewport}
        case 4: return {page: profilePage, viewport: profileViewport}
        case 5: return {page: menuPage, viewport: menuViewport}
        case 6: return {page: panelPage, viewport: panelViewport}
        case 7: return {page: windowsPage, viewport: windowsViewport}
        case 8: return {page: dockPage, viewport: dockViewport}
        }
        return null
    }
    function ensureFocusedVisible(control: Item): void {
        const target = scrollTarget(currentPage)
        if (!control || target === null) return
        let ancestor = control
        while (ancestor && ancestor !== target.page) ancestor = ancestor.parent
        if (!ancestor) return
        const viewport = target.viewport
        if (!viewport) return
        const point = control.mapToItem(target.page, 0, 0)
        const margin = Kirigami.Units.mediumSpacing
        const maximum = Math.max(0, viewport.contentHeight - viewport.height)
        if (point.y - margin < viewport.contentY)
            viewport.contentY = Math.max(0, Math.min(maximum, point.y - margin))
        else if (point.y + control.height + margin > viewport.contentY + viewport.height)
            viewport.contentY = Math.max(0, Math.min(maximum, point.y + control.height + margin - viewport.height))
    }
    PunchiApplicationPinService { id: pinService; settings: root.settings; catalog: root.applicationCatalog }
    PunchiProfileExchangeService { id: profileExchange; target: root.settings }
    ButtonGroup { id: navigation }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Pane {
            objectName: "settingsSidebar"
            Layout.fillHeight: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 12
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            Layout.maximumWidth: Kirigami.Units.gridUnit * 12
            padding: Kirigami.Units.smallSpacing
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            background: Rectangle {
                radius: Kirigami.Units.cornerRadius * 2
                color: Kirigami.Theme.alternateBackgroundColor
            }
            ColumnLayout {
                anchors.fill: parent
                spacing: Kirigami.Units.mediumSpacing
                PunchiSettingsUserHeader {
                    Layout.fillWidth: true
                    Layout.bottomMargin: Kirigami.Units.largeSpacing
                }
                PunchiSettingsCategoryButton {
                    objectName: "itemsSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Items")
                    icon.name: "view-list-icons"
                    checkable: true
                    checked: root.currentPage === 0
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 0; itemsPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "generalSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("General")
                    icon.name: "preferences-system"
                    checkable: true
                    checked: root.currentPage === 1
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 1; generalPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "dockSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Dock")
                    icon.name: "preferences-desktop-plasma"
                    checkable: true
                    checked: root.currentPage === 8
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 8; dockPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "windowsSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Windows")
                    icon.name: "preferences-system-windows-actions"
                    checkable: true
                    checked: root.currentPage === 7
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 7; windowsPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "popupSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Popups")
                    icon.name: "window-symbolic"
                    checkable: true
                    checked: root.currentPage === 2
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 2; popupsPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "menuSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Menu")
                    icon.name: "start-here-kde"
                    checkable: true
                    checked: root.currentPage === 5
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 5; menuPage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "panelSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Panel")
                    icon.name: "preferences-system-windows"
                    checkable: true
                    checked: root.currentPage === 6
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 6; panelPage.focusFirst() }
                }
                Item { Layout.fillHeight: true }
                PunchiSettingsCategoryButton {
                    objectName: "profileSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("Profile")
                    icon.name: "document-save"
                    checkable: true
                    checked: root.currentPage === 4
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 4; profilePage.focusFirst() }
                }
                PunchiSettingsCategoryButton {
                    objectName: "aboutSettingsPage"
                    Layout.fillWidth: true
                    text: qsTr("About")
                    icon.name: "help-about"
                    checkable: true
                    checked: root.currentPage === 3
                    highlighted: checked
                    ButtonGroup.group: navigation
                    onClicked: { root.currentPage = 3; aboutPage.focusFirst() }
                }
            }
        }
        Rectangle {
            objectName: "settingsSidebarDivider"
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            Layout.topMargin: Kirigami.Units.cornerRadius * 2
            Layout.bottomMargin: Kirigami.Units.cornerRadius * 2
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                Kirigami.Theme.textColor.b, 0.12)
            Accessible.ignored: true
        }
        ColumnLayout {
            objectName: "settingsMainContent"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                currentIndex: root.currentPage
                PunchiDockItemsSettings {
                    id: itemsPage
                    settings: root.settings
                    applicationCatalog: root.applicationCatalog
                    applicationController: pinService
                }
                ScrollView {
                    id: generalScroll
                    objectName: "settingsGeneralScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsGeneralScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: generalViewport
                        objectName: "settingsGeneralViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: generalPage.implicitHeight
                        PunchiDockGeneralSettings {
                            id: generalPage
                            objectName: "settingsDockGeneral"
                            settings: root.settings
                            autostart: root.autostart
                            updates: root.updates
                            width: generalViewport.width
                        }
                    }
                }
                ColumnLayout {
                    id: popupPageContainer
                    Layout.minimumHeight: 0
                    spacing: Kirigami.Units.smallSpacing
                    PunchiPopupVariantStrip {
                        Layout.fillWidth: true
                        Layout.rightMargin: popupScroll.rightPadding
                        activeModes: popupsPage.activeVariantModes
                        popupScale: root.settings.popupScale
                        gridIconSize: root.settings.popupIconSize > 0
                            ? root.settings.popupIconSize : Kirigami.Units.iconSizes.large
                        listIconSize: root.settings.popupListIconSize > 0
                            ? root.settings.popupListIconSize : Kirigami.Units.iconSizes.medium
                        fanIconSize: root.settings.popupFanIconSize > 0
                            ? root.settings.popupFanIconSize : Kirigami.Units.iconSizes.large
                        fanRowLimit: root.settings.popupFanRowLimit
                        fanRowAngle: root.settings.popupFanRowAngle
                        motionEnabled: !root.settings.effectiveReducedMotion
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.rightMargin: popupScroll.rightPadding
                        implicitHeight: 1
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                        opacity: popupViewport.contentY > 0 ? 1 : 0
                    }
                    ScrollView {
                        id: popupScroll
                        objectName: "settingsPopupScroll"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        clip: true
                        contentWidth: availableWidth
                        rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ScrollBar.vertical: PunchiPopupScrollBar {
                            objectName: "settingsPopupScrollBar"
                            orientation: Qt.Vertical
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: implicitWidth
                            alwaysVisible: true
                            motionEnabled: !root.settings.reducedMotion
                        }
                        Flickable {
                            id: popupViewport
                            objectName: "settingsPopupViewport"
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            contentWidth: width
                            contentHeight: popupsPage.implicitHeight
                            PunchiDockPopupSettings {
                                id: popupsPage
                                settings: root.settings
                                width: popupViewport.width
                            }
                        }
                    }
                }
                ScrollView {
                    id: aboutScroll
                    objectName: "settingsAboutScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsAboutScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: aboutViewport
                        objectName: "settingsAboutViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: aboutPage.implicitHeight
                        PunchiSettingsAbout {
                            id: aboutPage
                            objectName: "settingsAboutPage"
                            width: aboutViewport.width
                            licenseText: root.license ? root.license.text : ""
                            onLicenseReadRequested: licenseDialog.open()
                        }
                    }
                }
                ScrollView {
                    id: profileScroll
                    objectName: "settingsProfileScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsProfileScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: profileViewport
                        objectName: "settingsProfileViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: profilePage.implicitHeight
                        PunchiSettingsProfilePage {
                            id: profilePage
                            objectName: "settingsDockProfile"
                            exchange: profileExchange
                            width: profileViewport.width
                        }
                    }
                }
                ScrollView {
                    id: menuScroll
                    objectName: "settingsMenuScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsMenuScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: menuViewport
                        objectName: "settingsMenuViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: menuPage.implicitHeight
                        PunchiDockMenuSettings {
                            id: menuPage
                            settings: root.settings
                            pageActive: root.currentPage === 5
                            width: menuViewport.width
                        }
                    }
                }
                ScrollView {
                    id: panelScroll
                    objectName: "settingsPanelScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsPanelScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: panelViewport
                        objectName: "settingsPanelViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: panelPage.implicitHeight
                        PunchiPanelSettings {
                            id: panelPage
                            objectName: "settingsDockPanel"
                            settings: root.settings
                            screens: root.screens
                            primaryScreenName: root.primaryScreenName
                            runningApplications: root.runningApplications
                            systemTray: root.systemTray
                            applicationCatalog: root.applicationCatalog
                            width: panelViewport.width
                        }
                    }
                }
                ScrollView {
                    id: windowsScroll
                    objectName: "settingsWindowsScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsWindowsScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: windowsViewport
                        objectName: "settingsWindowsViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: windowsPage.implicitHeight
                        PunchiDockWindowsSettings {
                            id: windowsPage
                            objectName: "settingsDockWindows"
                            settings: root.settings
                            tilingEditor: root.tilingEditor
                            minimizeEffectController: root.minimizeEffectController
                            radialSwitcher: root.radialSwitcher
                            radialShortcutHints: root.radialShortcutHints
                            kdeTools: root.kdeTools
                            pageActive: root.currentPage === 7
                            width: windowsViewport.width
                        }
                    }
                }
                ScrollView {
                    id: dockScroll
                    objectName: "settingsDockScroll"
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: availableWidth
                    rightPadding: ScrollBar.vertical.width + Kirigami.Units.smallSpacing * 2
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: PunchiPopupScrollBar {
                        objectName: "settingsDockScrollBar"
                        orientation: Qt.Vertical
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: implicitWidth
                        alwaysVisible: true
                        motionEnabled: !root.settings.reducedMotion
                    }
                    Flickable {
                        id: dockViewport
                        objectName: "settingsDockViewport"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: dockPage.implicitHeight
                        PunchiDockSettingsPage {
                            id: dockPage
                            objectName: "settingsDockPage"
                            settings: root.settings
                            recentApplications: root.recentApplications
                            screens: root.screens
                            primaryScreenName: root.primaryScreenName
                            runningApplications: root.runningApplications
                            width: dockViewport.width
                        }
                    }
                }
            }
            RowLayout {
                id: footer
                objectName: "settingsFooter"
                Layout.fillWidth: true
                Button { objectName: "resetDockSettings"; text: qsTr("Reset defaults"); onClicked: root.settings.reset() }
                Item { Layout.fillWidth: true }
                Button {
                    objectName: "applyDockSettings"
                    text: qsTr("Apply")
                    enabled: root.hasPendingChanges
                    onClicked: root.applyRequested()
                }
                Button { objectName: "acceptDockSettings"; text: qsTr("Accept"); onClicked: root.acceptRequested() }
                Button { objectName: "closeDockSettings"; text: qsTr("Close"); onClicked: root.closeRequested() }
            }
        }
    }
    PunchiLicenseDialog {
        id: licenseDialog
        licenseText: root.license ? root.license.text : ""
        onVisibleChanged: root.aboutDialogOpen = licenseDialog.visible
        onClosed: if (root.currentPage === 3) aboutPage.focusLicenseButton()
    }
}
