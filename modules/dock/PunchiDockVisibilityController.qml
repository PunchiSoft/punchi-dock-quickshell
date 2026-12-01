// SPDX-License-Identifier: GPL-3.0-or-later
import "../../components"

PunchiPanelVisibilityController {
    // The dock arrives with a small elastic settle and leaves briskly with
    // the drawer curve.
    entrySettle: true
    entrySettleOvershoot: 1.35
    entryDurationScale: 1.6
    exitDurationScale: 0.9
}
