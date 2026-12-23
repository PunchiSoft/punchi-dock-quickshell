// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Shared wheel/touchpad paging math for Control Centre tiles and the bottom
// dock multi-window carousel. Each consumer owns its own state object, bounds,
// wrap policy, and selection.

function createWheelState() {
    return {
        accumulator: 0,
        axis: 0,
        useAngle: true,
        deviceType: 0
    }
}

function resetWheelState(state) {
    if (!state) return
    state.accumulator = 0
    state.axis = 0
}

function nextIndex(current, count, delta, wrap) {
    if (!(count > 1) || delta === 0) return current
    if (wrap) {
        return ((current + delta) % count + count) % count
    }
    return Math.max(0, Math.min(count - 1, current + delta))
}

// Evaluates one WheelHandler event against the dominant axis. Returns
// `{accepted: bool, step: int}` so the non-dominant handler leaves the event
// untouched without altering partial residue.
function consumeWheelEvent(state, handlerAxis, event, options) {
    if (!state || !event) return {accepted: false, step: 0}
    const angleX = event.angleDelta ? event.angleDelta.x : 0
    const angleY = event.angleDelta ? event.angleDelta.y : 0
    const pixelX = event.pixelDelta ? event.pixelDelta.x : 0
    const pixelY = event.pixelDelta ? event.pixelDelta.y : 0
    const hasAngle = angleX !== 0 || angleY !== 0
    const hasPixel = pixelX !== 0 || pixelY !== 0
    if (!hasAngle && !hasPixel) return {accepted: false, step: 0}

    const useAngle = hasAngle
    const dx = useAngle ? angleX : pixelX
    const dy = useAngle ? angleY : pixelY
    const dominantAxis = Math.abs(dx) > Math.abs(dy) ? 1 : 2
    if (dominantAxis !== handlerAxis) return {accepted: false, step: 0}

    const rawDelta = dominantAxis === 1 ? dx : dy
    if (rawDelta === 0) return {accepted: false, step: 0}

    const deviceType = event.device ? event.device.type : 0
    if (state.axis !== dominantAxis
        || state.useAngle !== useAngle
        || state.deviceType !== deviceType
        || (state.accumulator !== 0 && ((rawDelta > 0) !== (state.accumulator > 0)))) {
        state.accumulator = 0
    }
    state.axis = dominantAxis
    state.useAngle = useAngle
    state.deviceType = deviceType

    const angleThreshold = options && options.angleThreshold > 0 ? options.angleThreshold : 120
    const pixelThreshold = options && options.pixelThreshold > 0 ? options.pixelThreshold : 40
    const threshold = useAngle ? angleThreshold : pixelThreshold
    state.accumulator += rawDelta
    let step = 0
    if (Math.abs(state.accumulator) >= threshold) {
        const steps = Math.trunc(Math.abs(state.accumulator) / threshold)
        const negative = state.accumulator < 0
        step = negative ? steps : -steps
        // Keep sub-threshold remainder so high-resolution or grouped wheel notches
        // (for example -240 or 180 + 60) never silently drop movement.
        state.accumulator -= (negative ? -1 : 1) * steps * threshold
    }
    return {accepted: true, step: step}
}
