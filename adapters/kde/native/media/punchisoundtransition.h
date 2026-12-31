// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include "punchisounddsp.h"

#include <algorithm>
#include <array>

// One live stereo route. The standalone EQ remains zero latency, but on the
// shared route it must align with the limiter even while effects are off.
class PunchiSoundTransition final
{
public:
    static constexpr int Rate = 48000;
    static constexpr int FadeFrames = Rate * 40 / 1000;
    static constexpr int Delay = PunchiSoundDsp::LookaheadSamples;

    // A new mode can arrive before the preceding fade finishes. The stream
    // keeps the latest immutable snapshot and retries it on the next block.
    bool apply(const PunchiSoundDsp &prepared) noexcept
    {
        if (fading()) {
            m_previous.dsp.updatePeakCeiling(prepared);
            m_current.dsp.updatePeakCeiling(prepared);
            if (prepared.mode() != m_current.dsp.mode())
                return false;
        }
        if (m_started && m_current.dsp.mode() != prepared.mode()) {
            m_previous = m_current;
            m_previous.dsp.updatePeakCeiling(prepared);
            m_current.dsp.resetState();
            m_current.left.fill(0);
            m_current.right.fill(0);
            m_current.pos = 0;
            // Prime the incoming delay before giving it any weight.
            m_position = -Delay;
        }
        m_current.dsp.applyConfiguration(prepared);
        m_started = true;
        return true;
    }

    bool fading() const { return m_position < FadeFrames; }
    double reductionDb() const { return m_current.dsp.telemetry().blockGainReductionDb; }

    void processBlock(float *left, float *right, int frames) noexcept
    {
        while (frames > 0 && fading()) {
            const int count = std::min({frames, int(m_oldLeft.size()), FadeFrames - m_position});
            std::copy_n(left, count, m_oldLeft.data());
            std::copy_n(right, count, m_oldRight.data());
            m_previous.process(m_oldLeft.data(), m_oldRight.data(), count);
            m_current.process(left, right, count);
            for (int i = 0; i < count; ++i) {
                // Complementary smoothstep weights keep correlated audio at unity.
                const float t = float(std::max(0, ++m_position)) / FadeFrames;
                const float mix = t * t * (3.0f - 2.0f * t);
                left[i] = m_oldLeft[i] * (1.0f - mix) + left[i] * mix;
                right[i] = m_oldRight[i] * (1.0f - mix) + right[i] * mix;
            }
            left += count;
            right += count;
            frames -= count;
        }
        if (frames > 0)
            m_current.process(left, right, frames);
    }

private:
    struct Path {
        PunchiSoundDsp dsp;
        std::array<float, Delay> left {}, right {};
        int pos = 0;

        void process(float *l, float *r, int frames) noexcept
        {
            dsp.processBlock(l, r, frames);
            if (dsp.limiterActive())
                return;
            for (int i = 0; i < frames; ++i) {
                std::swap(l[i], left[pos]);
                std::swap(r[i], right[pos]);
                pos = (pos + 1) % Delay;
            }
        }
    };
    Path m_current, m_previous;
    std::array<float, 128> m_oldLeft {}, m_oldRight {};
    int m_position = FadeFrames;
    bool m_started = false;
};
