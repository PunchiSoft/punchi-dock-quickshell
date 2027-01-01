// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Package-safe mirror of PunchiMotion.js and PunchiMenuHoverMotion.qml reference
// profiles so KWin's installed package has zero dependency on the checkout tree.
// Parity with config/PunchiMotion.js is enforced by tests/radial_geometry_test.py.
var HOP_OUTWARD_MS = 110
var HOP_RETURN_MS = 115
var HOP_SETTLE_MS = 170
var HOP_RESET_MS = 150
var HOP_STRETCH_OUT_X = 0.940
var HOP_STRETCH_OUT_Y = 1.090
var HOP_STRETCH_IN_X = 1.045
var HOP_STRETCH_IN_Y = 0.960
var HOP_LIFT_GRID_UNITS = 0.3

// Trial alignment time for Punchi Orbit. Shorter than the page fade so the
// selected sector reaches twelve o'clock without waiting on activation.
// Visual review may revise the number; the curve stays the surface OutCubic.
var RING_ROTATION_MS = 140
var SECTOR_TRANSITION_MS = 100
var CENTER_TRANSITION_MS = 100
var PAGE_TRANSITION_MS = 130
var FADE_ENTER_MS = 120
var FADE_EXIT_MS = 90

var CLOSE_HOVER_DELAY_MS = 450

// Standard reference curves matching config/PunchiMotion.js (parity tested).
var ENTER_CURVE = [0.23, 1, 0.32, 1, 1, 1]
var EXIT_CURVE = [0.215, 0.61, 0.355, 1, 1, 1]
var MOVE_CURVE = [0.77, 0, 0.175, 1, 1, 1]
var EASE_CURVE = [0.25, 0.1, 0.25, 1, 1, 1]

// Scale duration by KDE's global animation speed factor (Kirigami.Units.shortDuration / 150).
// Returns 0 immediately when animations are disabled or reduced motion is active.
function scaledDuration(baseMs, shortDuration, enabled) {
    if (!enabled)
        return 0
    var sd = Number(shortDuration)
    if (!Number.isFinite(sd) || sd <= 0)
        return 0
    var factor = sd / 150.0
    return Math.max(1, Math.round(baseMs * factor))
}
