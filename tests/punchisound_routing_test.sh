#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Run through run-isolated.py and a private dbus-run-session. No hardware
# monitors or physical sink. Send a synthetic stereo signal to a disposable null sink.
set -euo pipefail
: "${XDG_RUNTIME_DIR:?}"
[[ "$XDG_RUNTIME_DIR" == */punchi-shell-test-*/runtime ]]
export PIPEWIRE_RUNTIME_DIR="$XDG_RUNTIME_DIR" PIPEWIRE_REMOTE=pipewire-0
unset PIPEWIRE_CORE PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME
[[ ! -e "$PIPEWIRE_RUNTIME_DIR/pipewire-0" && ! -L "$PIPEWIRE_RUNTIME_DIR/pipewire-0" ]]
children=()
cleanup() {
    local pid
    for ((i=${#children[@]}-1; i>=0; --i)); do
        pid=${children[i]}
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
pipewire >"$XDG_RUNTIME_DIR/server.log" 2>&1 &
children+=("$!")
for i in {1..100}; do
    [[ -S "$PIPEWIRE_RUNTIME_DIR/pipewire-0" ]] && break
    sleep 0.03
done
[[ -S "$PIPEWIRE_RUNTIME_DIR/pipewire-0" ]]
wireplumber -p policy >"$XDG_RUNTIME_DIR/policy.log" 2>&1 &
children+=("$!")
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=test.speakers media.class=Audio/Sink object.linger=true audio.position=[FL FR] }'
for i in {1..100}; do
    if pw-link -i | grep -q test.speakers; then break; fi
    sleep 0.03
done
pw-link -i | grep test.speakers
# Connect directly to the final sink monitor. Automatic routing can instead
# monitor the virtual input and silently bypass the code under test.
probe="$(dirname "$0")/punchisound_continuity.py"
pw-metadata -n settings 0 clock.force-quantum 1024
python3 "$probe" generate >"$XDG_RUNTIME_DIR/tone.raw"
pw-cat --playback --raw --rate 48000 --channels 2 --format f32 - <"$XDG_RUNTIME_DIR/tone.raw" &
children+=("$!")
pw-cat --record --target 0 -P '{ stream.capture.sink = true }' --raw --rate 48000 --channels 2 --format f32 - >"$XDG_RUNTIME_DIR/record.raw" &
children+=("$!")
for i in {1..100}; do
    if pw-link -i | grep -q pw-cat:input_FR; then break; fi
    sleep 0.03
done
for channel in FL FR; do
    pw-link "test.speakers:monitor_$channel" "pw-cat:input_$channel"
done
"$1" -input "$(dirname "$0")/pipewire/tst_punchisound_routing.qml"
kill "${children[3]}"
wait "${children[3]}" || true
unset 'children[3]'
python3 "$probe" check <"$XDG_RUNTIME_DIR/record.raw"
