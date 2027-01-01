// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Windows category. KWin owns window placement, the native tiling editor, and
// TabBox switching; Punchi Radial is strictly opt-in and staged in the edit
// transaction until Apply or Accept.
ColumnLayout {
    id: root
    property var settings: null
    property var tilingEditor: null
    property var minimizeEffectController: null
    property var radialSwitcher: null
    property var radialShortcutHints: null
    property var kdeTools: null
    property bool pageActive: false
    property bool windowSeenActive: false

    readonly property var minimizeEffectOptions: {
        const controller = root.minimizeEffectController
        const items = [
            {effect: "system", label: qsTr("Follow KDE"), selectable: true},
            {effect: "none", label: qsTr("No Effect"), selectable: true}
        ]
        if (controller && controller.squashAvailable)
            items.push({effect: "squash", label: qsTr("Squash"), selectable: true})
        if (controller && controller.magicLampAvailable)
            items.push({effect: "magiclamp", label: qsTr("Magic Lamp"), selectable: true})
        if (root.settings === null && controller && controller.effect === "other")
            items.push({effect: "other", label: qsTr("Other"), selectable: false})
        return items
    }
    readonly property int minimizeEffectIndex: {
        const current = root.settings !== null
            ? String(root.settings.minimizeEffect || "system")
            : (root.minimizeEffectController ? String(root.minimizeEffectController.effect || "none") : "system")
        const index = root.minimizeEffectOptions.findIndex(item => item.effect === current)
        return index >= 0 ? index : 0
    }

    readonly property var radialSizeOptions: [
        {value: "small", label: qsTr("Small")},
        {value: "normal", label: qsTr("Normal")},
        {value: "large", label: qsTr("Large")}
    ]
    readonly property var radialCapacityOptions: [6, 8, 10]
    readonly property var radialHoverOptions: [
        {value: "none", label: qsTr("None"), tip: ""},
        {value: "individual", label: qsTr("Individual"), tip: ""},
        {value: "pulse", label: qsTr("Pulse"), tip: ""},
        {value: "bounce", label: qsTr("Bounce"), tip: ""},
        {value: "radialHop", label: qsTr("Radial hop"), tip: qsTr("The selected icon jumps outward.")}
    ]
    readonly property bool radialActive: root.radialSwitcher !== null && root.radialSwitcher.active === true
    readonly property bool radialDraftEnabled: root.radialSwitcher !== null && root.radialSwitcher.draftEnabled === true
    readonly property bool radialOwned: root.radialSwitcher !== null && root.radialSwitcher.ownedByPunchi === true
    readonly property bool radialRecoverable: root.radialSwitcher !== null && root.radialSwitcher.previousStyleRecoverable === true
    readonly property bool radialPackageInstalled: root.radialSwitcher !== null && root.radialSwitcher.packageInstalled === true
    readonly property bool radialImmutable: root.radialSwitcher !== null && root.radialSwitcher.immutable === true
    readonly property bool radialStyleVerified: root.radialSwitcher !== null && root.radialSwitcher.effectiveStyleVerified === true
    readonly property bool radialAltUsesRadial: root.radialSwitcher !== null && root.radialSwitcher.alternativeUsesRadial === true
    readonly property bool radialVisEnabled: root.radialSwitcher === null || root.radialSwitcher.visualizationEnabled !== false
    readonly property string radialNoticeCode: root.radialSwitcher !== null ? String(root.radialSwitcher.lastNoticeCode || "") : ""
    readonly property string radialProvenance: root.radialSwitcher !== null ? String(root.radialSwitcher.effectiveStyleProvenance || "unknown") : "unknown"
    readonly property bool showRadialCustomization: root.radialSwitcher !== null && (root.radialActive || root.radialDraftEnabled)
    readonly property bool kdeTaskSwitcherAvailable: root.kdeTools !== null
        && (typeof root.kdeTools.settingsModuleAvailable !== "function"
            || root.kdeTools.settingsModuleAvailable("taskswitcher"))

    readonly property string radialSwitchNote: {
        if (!root.radialActive)
            return qsTr("Replaces the usual window switcher layout with a circular design. Your keyboard shortcuts stay the same.")
        if (!root.radialOwned)
            return qsTr("Punchi Radial was enabled in KDE. You can choose another switcher in System Settings or restore KDE's default.")
        if (!root.radialRecoverable)
            return qsTr("Your previous window switcher is no longer available. Turning this off will use KDE's default switcher.")
        if (root.radialAltUsesRadial)
            return qsTr("Turning this off restores your previous main switcher. Your alternative switcher in KDE will not change.")
        return qsTr("Turn this off to return to your previous window switcher.")
    }

    spacing: Kirigami.Units.largeSpacing

    function focusFirst(): void { editTilingButton.forceActiveFocus() }
    function refreshEditor(): void {
        if (root.tilingEditor !== null && typeof root.tilingEditor.refresh === "function")
            root.tilingEditor.refresh()
    }
    function syncProviders(): void {
        if (root.radialShortcutHints !== null) {
            const want = root.visible && root.pageActive
            // The native setActive(true) already refreshes once; only an
            // already-active provider needs an explicit read on reactivation.
            if (root.radialShortcutHints.active !== want)
                root.radialShortcutHints.active = want
            else if (want && typeof root.radialShortcutHints.refresh === "function")
                root.radialShortcutHints.refresh()
        }
        if (root.visible && root.pageActive && root.radialSwitcher !== null
            && typeof root.radialSwitcher.refresh === "function") {
            root.radialSwitcher.refresh()
        }
    }

    onTilingEditorChanged: root.refreshEditor()
    onRadialShortcutHintsChanged: root.syncProviders()
    onPageActiveChanged: root.syncProviders()
    onVisibleChanged: {
        if (visible) root.refreshEditor()
        else root.windowSeenActive = false
        root.syncProviders()
    }
    Component.onCompleted: {
        root.refreshEditor()
        root.syncProviders()
    }
    Connections {
        target: root.Window.window
        function onActiveChanged() {
            if (!root.Window.active)
                return
            if (root.windowSeenActive && root.visible && root.pageActive
                && root.radialShortcutHints !== null
                && root.radialShortcutHints.active === true
                && typeof root.radialShortcutHints.refresh === "function")
                root.radialShortcutHints.refresh()
            root.windowSeenActive = true
        }
    }

    PunchiSettingsCard {
        Layout.fillWidth: true
        title: qsTr("Tiling")
        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Native tiling editor")
            showSeparator: false
            PunchiShortcutKeycaps {
                id: tilingShortcut
                shortcutObjectName: "tilingEditorShortcut"
                shortcutText: editTilingButton.enabled ? root.tilingEditor.shortcutText : ""
            }
            Button {
                id: editTilingButton
                objectName: "openTilingEditor"
                text: qsTr("Edit tiling layout")
                Accessible.name: text
                Accessible.description: tilingShortcut.shortcutTokens.map(token => token.label).join(" + ")
                enabled: root.tilingEditor !== null && root.tilingEditor.available === true
                onClicked: if (root.tilingEditor !== null) root.tilingEditor.open()
            }
        }
        Label {
            objectName: "tilingEditorNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: qsTr("Opens KWin's native tiling editor, where you can split, move or remove custom tiles and choose the direction and place of each one. KWin saves the layout. To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }

    PunchiSettingsCard {
        objectName: "windowsMinimizeEffectCard"
        Layout.fillWidth: true
        title: qsTr("Minimizing")
        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Minimize windows using")
            showSeparator: false
            ComboBox {
                id: minimizeEffectCombo
                objectName: "windowsMinimizeEffect"
                Layout.minimumWidth: implicitWidth
                Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 11)
                enabled: root.minimizeEffectController !== null
                    && root.minimizeEffectController.available === true
                model: root.minimizeEffectOptions.map(item => item.label)
                currentIndex: root.minimizeEffectIndex
                Accessible.name: qsTr("Minimize windows using")
                onActivated: function(index) {
                    const option = root.minimizeEffectOptions[index]
                    if (option && option.selectable) {
                        if (root.settings !== null) root.settings.minimizeEffect = option.effect
                        else if (root.minimizeEffectController !== null && option.effect !== "system")
                            root.minimizeEffectController.setEffect(option.effect)
                    }
                    minimizeEffectCombo.currentIndex = Qt.binding(() => root.minimizeEffectIndex)
                }
                onModelChanged: minimizeEffectCombo.currentIndex = Qt.binding(() => root.minimizeEffectIndex)
            }
        }
        Label {
            objectName: "windowsMinimizeEffectNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: qsTr("Follow KDE leaves KWin untouched. Choosing another effect applies it while Punchi runs, saves your choice for future starts, and restores KDE's previous value on clean shutdown.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }

    PunchiSettingsCard {
        objectName: "windowsRadialSwitcherCard"
        Layout.fillWidth: true
        title: qsTr("Window switcher")

        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Use Punchi Radial")
            showSeparator: false
            Switch {
                id: radialToggle
                objectName: "windowsRadialSwitcherToggle"
                checked: root.radialDraftEnabled
                enabled: root.radialSwitcher !== null
                    && root.radialSwitcher.available === true
                    && !root.radialImmutable
                    && (root.radialPackageInstalled || root.radialActive)
                    && !(root.radialActive && !root.radialOwned)
                Accessible.name: qsTr("Use Punchi Radial")
                onToggled: if (root.radialSwitcher !== null) root.radialSwitcher.draftEnabled = checked
            }
        }

        Label {
            objectName: "windowsRadialSwitchNote"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: root.radialSwitchNote
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }

        PunchiSettingsRow {
            Layout.fillWidth: true
            text: qsTr("Current style")
            showSeparator: true
            Label {
                objectName: "windowsRadialCurrentStyle"
                text: root.radialSwitcher !== null && root.radialSwitcher.effectiveStyleName.length > 0
                    ? root.radialSwitcher.effectiveStyleName
                    : qsTr("Unavailable")
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.maximumWidth: Kirigami.Units.gridUnit * 12
                elide: Text.ElideRight
            }
            Button {
                objectName: "restoreKdeDefaultSwitcher"
                visible: root.radialActive && !root.radialOwned
                text: qsTr("Restore KDE default")
                Accessible.name: text
                onClicked: if (root.radialSwitcher !== null) root.radialSwitcher.restoreKdeDefault()
            }
        }

        // Discreet, informative notice for verified third-party styles only.
        Label {
            objectName: "windowsRadialThirdPartyNotice"
            visible: root.radialProvenance === "third-party"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("This switcher belongs to an external developer. Its maintenance, compatibility, and support depend on its author.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }

        // Inline state warnings & recovery notices (shown only on verified triggers).
        Label {
            objectName: "windowsRadialVisWarning"
            visible: !root.radialVisEnabled
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("Window switcher display is turned off in KDE. Enable it in System Settings to use Punchi Radial.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        Label {
            objectName: "windowsRadialConflictNotice"
            visible: root.radialNoticeCode === "conflict"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("The window switcher changed in KDE. Review the current selection before applying your changes.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        Label {
            objectName: "windowsRadialPackageWarning"
            visible: root.radialSwitcher !== null
                && (!root.radialPackageInstalled || root.radialNoticeCode === "invalid-package")
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: root.radialStyleVerified
                ? qsTr("Punchi Radial is unavailable. Try reinstalling Punchi Dock to restore this feature. Your current window switcher is unchanged.")
                : qsTr("Punchi Radial is unavailable. Try reinstalling Punchi Dock to restore this feature.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        Label {
            objectName: "windowsRadialFallbackNotice"
            visible: root.radialNoticeCode === "fallback-default"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("Your previous window switcher is unavailable. KDE's default switcher is now active.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }

        Label {
            objectName: "windowsRadialAltInUseWarning"
            visible: root.radialNoticeCode === "alternative-in-use"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("KDE still uses Punchi Radial. Select another style in System Settings before uninstalling it.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        Label {
            objectName: "windowsRadialImmutableWarning"
            visible: root.radialImmutable || root.radialNoticeCode === "immutable"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("Window switcher settings are restricted by your system. Check with your administrator to change them.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        Label {
            objectName: "windowsRadialSyncWarning"
            visible: root.radialNoticeCode === "sync-failed"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: qsTr("Window switcher changes could not be saved. Try again or check KDE settings.")
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }

        // Ring-behavior previews. Unloaded while Punchi is off.
        Loader {
            id: diagramLoader
            objectName: "windowsRadialDiagramLoader"
            visible: root.showRadialCustomization
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            active: root.showRadialCustomization
            sourceComponent: Component {
                PunchiRadialModeChooser {
                    ringMode: root.settings !== null
                        ? String(root.settings.radialSwitcherRingMode || "fixed") : "fixed"
                    capacity: root.settings !== null ? Number(root.settings.radialSwitcherCapacity || 8) : 8
                    sizeMode: root.settings !== null ? String(root.settings.radialSwitcherSize || "normal") : "normal"
                    hoverAnimation: root.settings !== null
                        ? String(root.settings.radialSwitcherHoverAnimation || "radialHop") : "radialHop"
                    showTitle: root.settings === null || root.settings.radialSwitcherShowTitle !== false
                    showDots: root.settings === null || root.settings.radialSwitcherShowDots !== false
                    motionEnabled: root.settings === null || root.settings.reducedMotion !== true
                    onRingModeRequested: function(mode) {
                        if (root.settings !== null)
                            root.settings.radialSwitcherRingMode = mode
                    }
                }
            }
        }

        // Persistent session guidance, outside all conditional customization.
        Rectangle {
            id: sessionNotice
            objectName: "windowsRadialSessionNotice"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.mediumSpacing
            implicitHeight: sessionNoticeRow.implicitHeight + Kirigami.Units.smallSpacing * 4
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.10)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.36)
            RowLayout {
                id: sessionNoticeRow
                x: Kirigami.Units.smallSpacing * 2
                y: Kirigami.Units.smallSpacing * 2
                width: parent.width - Kirigami.Units.smallSpacing * 4
                spacing: Kirigami.Units.smallSpacing * 2
                Kirigami.Icon {
                    source: "dialog-warning-symbolic"
                    fallback: "emblem-warning"
                    isMask: true
                    color: Kirigami.Theme.neutralTextColor
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    Layout.alignment: Qt.AlignTop
                    Accessible.ignored: true
                }
                Label {
                    objectName: "windowsRadialSessionNoticeText"
                    Layout.fillWidth: true
                    text: qsTr("If the changes don’t appear when you reopen the window switcher, save your work. You may need to sign out and sign back in.")
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    font: Kirigami.Theme.defaultFont
                    color: Kirigami.Theme.textColor
                }
            }
        }

        // Visual controls stay conditional; the notice above is always present.
        ColumnLayout {
            id: customizationArea
            objectName: "windowsRadialCustomization"
            visible: root.showRadialCustomization
            Layout.fillWidth: true
            spacing: 0

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Ring size")
                iconName: "transform-scale"
                iconFallback: "zoom-fit-best"
                ComboBox {
                    id: sizeCombo
                    objectName: "radialSizeCombo"
                    Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 10)
                    model: root.radialSizeOptions.map(item => item.label)
                    currentIndex: {
                        const val = root.settings !== null ? String(root.settings.radialSwitcherSize || "normal") : "normal"
                        const idx = root.radialSizeOptions.findIndex(item => item.value === val)
                        return idx >= 0 ? idx : 1
                    }
                    Accessible.name: qsTr("Ring size")
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.text: qsTr("Adjust the size of the circle on your screen.")
                    onActivated: function(index) {
                        if (root.settings !== null && root.radialSizeOptions[index])
                            root.settings.radialSwitcherSize = root.radialSizeOptions[index].value
                    }
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Windows per page")
                iconName: "view-grid"
                iconFallback: "view-list-icons"
                ComboBox {
                    id: capacityCombo
                    objectName: "radialCapacityCombo"
                    Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 10)
                    model: root.radialCapacityOptions
                    currentIndex: {
                        const val = root.settings !== null ? Number(root.settings.radialSwitcherCapacity || 8) : 8
                        const idx = root.radialCapacityOptions.indexOf(val)
                        return idx >= 0 ? idx : 1
                    }
                    Accessible.name: qsTr("Windows per page")
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.text: qsTr("Choose how many windows fit on each page.")
                    onActivated: function(index) {
                        if (root.settings !== null && root.radialCapacityOptions[index] !== undefined)
                            root.settings.radialSwitcherCapacity = root.radialCapacityOptions[index]
                    }
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Icon animation")
                iconName: "tool-animator"
                iconFallback: "media-playlist-repeat"
                ComboBox {
                    id: hoverAnimCombo
                    objectName: "radialHoverAnimCombo"
                    Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 10)
                    model: root.radialHoverOptions.map(item => item.label)
                    currentIndex: {
                        const val = root.settings !== null ? String(root.settings.radialSwitcherHoverAnimation || "radialHop") : "radialHop"
                        const idx = root.radialHoverOptions.findIndex(item => item.value === val)
                        return idx >= 0 ? idx : 4
                    }
                    Accessible.name: qsTr("Icon animation")
                    ToolTip.visible: (hovered || activeFocus) && currentIndex === 4
                    ToolTip.text: qsTr("The selected icon jumps outward.")
                    onActivated: function(index) {
                        if (root.settings !== null && root.radialHoverOptions[index])
                            root.settings.radialSwitcherHoverAnimation = root.radialHoverOptions[index].value
                    }
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Show window title")
                iconName: "draw-text"
                iconFallback: "format-text-bold"
                Switch {
                    objectName: "radialShowTitleToggle"
                    checked: root.settings === null || root.settings.radialSwitcherShowTitle !== false
                    Accessible.name: qsTr("Show window title")
                    onToggled: if (root.settings !== null) root.settings.radialSwitcherShowTitle = checked
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Show page dots")
                iconName: "distribute-horizontal-page"
                iconFallback: "view-list-details"
                Switch {
                    objectName: "radialShowDotsToggle"
                    checked: root.settings === null || root.settings.radialSwitcherShowDots !== false
                    Accessible.name: qsTr("Show page dots")
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.text: qsTr("Show the current page when multiple pages of windows are open.")
                    onToggled: if (root.settings !== null) root.settings.radialSwitcherShowDots = checked
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Animate page transitions")
                iconName: "transform-move"
                iconFallback: "media-seek-forward"
                Switch {
                    objectName: "radialAnimatePageToggle"
                    checked: root.settings === null || root.settings.radialSwitcherAnimatePage !== false
                    Accessible.name: qsTr("Animate page transitions")
                    onToggled: if (root.settings !== null) root.settings.radialSwitcherAnimatePage = checked
                }
            }

            PunchiSettingsRow {
                Layout.fillWidth: true
                text: qsTr("Animate center transitions")
                iconName: "align-horizontal-center"
                iconFallback: "draw-rectangle"
                showSeparator: true
                Switch {
                    objectName: "radialAnimateCenterToggle"
                    checked: root.settings === null || root.settings.radialSwitcherAnimateCenter !== false
                    Accessible.name: qsTr("Animate center transitions")
                    onToggled: if (root.settings !== null) root.settings.radialSwitcherAnimateCenter = checked
                }
            }
        }

        PunchiRadialShortcutsSection {
            Layout.fillWidth: true
            shortcutHints: root.radialShortcutHints
            tabBoxBehavior: root.radialSwitcher !== null ? root.radialSwitcher.tabBoxBehavior : ({})
            configureAvailable: root.kdeTaskSwitcherAvailable
            onConfigureRequested: if (root.kdeTools !== null)
                root.kdeTools.openSettingsModule("taskswitcher")
        }
    }

    Item { Layout.fillHeight: true }
}
