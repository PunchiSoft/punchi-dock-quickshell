// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import "../config/PunchiMotion.js" as PunchiMotion

// Closing of a popup that may present a fan. A flat presentation keeps the KDE
// style fade; a fan folds back into its icon, so the surface waits for the fold
// and fades over the last `fadeShare` of it. Rows that enter the dock icon need
// no fade: the icon already hides them.
Transition {
    id: root
    property bool folds: false
    property int foldDuration: 0
    property real fadeShare: 0.5

    SequentialAnimation {
        PauseAnimation {
            duration: root.folds ? Math.round(root.foldDuration * (1 - root.fadeShare)) : 0
        }
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            easing.type: PunchiMotion.referenceInOutQuad
            duration: root.folds ? Math.round(root.foldDuration * root.fadeShare)
                : Kirigami.Units.longDuration
        }
    }
}
