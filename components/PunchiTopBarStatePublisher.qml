// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Owns one bar's publication into the menu controller. The screen can change
// while a Quickshell delegate survives, so this remembers the last screen it
// published and clears only its own entry when moving or disappearing.
QtObject {
    id: root
    required property var menuController
    property string screenKey: ""
    property bool visible: false
    property int effectiveHeight: 0
    property string publishedScreenKey: ""
    property var controllerRef: null
    readonly property var owner: ({})
    function publish(): void {
        if (!root.menuController) return
        if (root.publishedScreenKey.length > 0
                && root.publishedScreenKey !== root.screenKey) {
            root.menuController.clearTopBarState(root.publishedScreenKey, root.owner)
            root.publishedScreenKey = ""
        }
        if (root.screenKey.length === 0) return
        root.menuController.setTopBarState(root.screenKey, root.visible,
            root.effectiveHeight, root.owner)
        root.publishedScreenKey = root.screenKey
    }
    Component.onCompleted: {
        root.controllerRef = root.menuController
        root.publish()
    }
    Component.onDestruction: {
        if (root.controllerRef) {
            if (root.publishedScreenKey.length > 0)
                root.controllerRef.clearTopBarState(root.publishedScreenKey, root.owner)
            root.controllerRef.releaseTopBarOwner(root.owner)
        }
        root.publishedScreenKey = ""
    }
    onMenuControllerChanged: {
        root.controllerRef = root.menuController
        root.publish()
    }
    onScreenKeyChanged: root.publish()
    onVisibleChanged: root.publish()
    onEffectiveHeightChanged: root.publish()
}
