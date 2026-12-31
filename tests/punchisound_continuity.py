# SPDX-License-Identifier: GPL-3.0-or-later
"""Check continuity at the final virtual stereo sink, without physical I/O."""
import array
import math
import sys

RATE = 48000
FREQUENCIES = (997, 711)

if sys.argv[1] == "generate":
    tone = array.array("f", (0.065 * math.sin(math.tau * hz * i / RATE)
                             for i in range(RATE) for hz in FREQUENCIES))
    for _ in range(25):
        tone.tofile(sys.stdout.buffer)
elif sys.argv[1] == "check":
    data = array.array("f", sys.stdin.buffer.read(25 * RATE * 8))
    if len(data) < 4 * RATE:
        sys.exit("Missing sustained stereo output")
    # Check one second in the middle of the stable Music interval. The
    # sinusoid recurrence is independent of gain, latency and phase.
    center = len(data) // 4 * 2
    for channel, hz in enumerate(FREQUENCIES):
        # Include both transitions, omitting only startup and teardown.
        span = data[RATE // 2 + channel:-RATE // 2:2]
        if not all(math.isfinite(x) for x in span):
            sys.exit("Non-finite transition output")
        quiet = longest = 0
        for x in span:
            quiet = quiet + 1 if abs(x) < 1e-7 else 0
            longest = max(longest, quiet)
        print(f"Channel {channel}: longest silence {longest} frames")
        if longest >= RATE // 1000:
            sys.exit("Mode change interrupted playback")
        step, index = max((abs(a - b), i) for i, (a, b) in enumerate(zip(span, span[1:])))
        print(f"Channel {channel}: max step {step:.6f} at {(index / RATE + 0.25):.3f}s")
        if step > 0.015:
            sys.exit("Abrupt step during a mode change")
        samples = data[center - RATE + channel:center + RATE:2]
        factor = 2 * math.cos(math.tau * hz / RATE)
        if not all(math.isfinite(x) for x in samples):
            sys.exit("Non-finite output")
        if not 0.001 < max(map(abs, samples)) < 0.064:
            sys.exit(f"Channel {channel}: silent, bypassed or unexpected gain")
        errors = sum(abs(c + a - factor * b) > 1e-5
                     for a, b, c in zip(samples, samples[1:], samples[2:]))
        print(f"Channel {channel}: {errors} discontinuous samples")
        if errors:
            sys.exit("Broken PunchiSound continuity")
else:
    sys.exit("Expected generate or check")
