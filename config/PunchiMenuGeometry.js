// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// One gutter for the menu chrome. The header, the grid and the corner close
// control share it, so the control keeps the same distance from the top and the
// side edge instead of inheriting two unrelated margins. The theme units bound a
// value that follows the shorter surface dimension, so a larger screen gets a
// wider gutter without any fixed pixel value.
const gutterUnits = {minimum: 2, maximum: 3}
const gutterFraction = 0.035

function chromeGutter(width, height, gridUnit) {
    const unit = Math.max(0, Number(gridUnit) || 0)
    const surface = Math.max(0, Math.min(Number(width) || 0, Number(height) || 0))
    return Math.round(Math.max(unit * gutterUnits.minimum,
        Math.min(unit * gutterUnits.maximum, surface * gutterFraction)))
}
