// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../adapters/kde"

// Lightweight read-only environment probe for Settings -> Clock & Dashboard -> Media.
// Checks VM exclusion and PipeWire filter-chain availability without starting
// any PipeWire audio thread.
QtObject {
    id: root
    readonly property PunchiAudioEqualizerAdapter adapter: PunchiAudioEqualizerAdapter {}
    readonly property bool virtualMachine: adapter.virtualMachine
    readonly property string unavailableReason: adapter.unavailableReason
}
