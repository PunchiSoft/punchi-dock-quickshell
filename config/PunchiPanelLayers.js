// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Layer choices for the top bar and Punchi Menu. Keeping them here makes the
// four combinations of the two independent switches explicit and testable;
// neither surface relies on creation order inside the same layer.
function topBarUsesOverlay(menuMapped, topBarOverMenu) {
    return menuMapped === true && topBarOverMenu === true
}

function menuUsesTop(topBarOverMenu, topBarEnabled, dockOverMenu) {
    return dockOverMenu === true || (topBarOverMenu === true && topBarEnabled === true)
}

function dockHiddenByMenu(menuMapped, dockOverMenu) {
    return menuMapped === true && dockOverMenu !== true
}

function menuTopReserve(topBarOverMenu, topBarEnabled, barHeight) {
    return topBarOverMenu === true && topBarEnabled === true
        ? Math.max(36, barHeight || 48) : 0
}
