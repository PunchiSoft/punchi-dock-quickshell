// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Non-stealing pointer cursor hint for interactive controls. Keeps the default
// arrow whenever the control or interactive guard is disabled.
HoverHandler {
    id: root
    property bool interactive: parent ? parent.enabled : true
    acceptedButtons: Qt.NoButton
    cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
}
