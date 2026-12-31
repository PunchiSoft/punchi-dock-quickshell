// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick

// Glyph size of one popup presentation, reusing PunchiSettingsScaleControl so
// all settings sliders share the same guide ticks, Recommended marker, readout,
// and keyboard handling.
PunchiSettingsScaleControl {
    id: root
    property real recommendedValue: NaN
    showValue: true
    valueUnit: "px"
    stepSize: 2
    minimumText: qsTr("%1 px").arg(root.from)
    maximumText: qsTr("%1 px").arg(root.to)
    nearMinimumText: Number.isFinite(root.recommendedValue) ? qsTr("Recommended") : ""
    nearMinimumPosition: Number.isFinite(root.recommendedValue) && root.to > root.from
        ? Math.max(0, Math.min(1, (root.recommendedValue - root.from) / (root.to - root.from)))
        : 0.15
    showNearMinimumMarker: Number.isFinite(root.recommendedValue)
    defaultValue: root.recommendedValue
}
