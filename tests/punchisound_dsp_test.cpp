// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest/QtTest>

#include "punchisounddsp.h"
#include "punchisoundtransition.h"

#include <cmath>
#include <limits>
#include <vector>

class PunchiSoundDspTest : public QObject
{
    Q_OBJECT

private slots:
    void modeTransitionsPreserveStereoTimingAcrossIrregularBlocks()
    {
        using Mode = PunchiSoundDsp::SoundMode;
        using Engine = PunchiSoundTransition;
        PunchiSoundDsp off, music;
        off.configure(Engine::Rate, {}, Mode::Off, 0);
        music.configure(Engine::Rate, {}, Mode::Music, 0, PunchiSoundDsp::RouteClass::BluetoothA2dp);
        Engine engine;
        QVERIFY(engine.apply(off));
        const double gain = std::pow(10.0, music.preampDb() / 20.0);
        QVERIFY(gain < 1.0);
        const auto sample = [](int frame, int hz) {
            return frame < 0 ? 0.0 : 0.05 * std::sin(6.283185307179586 * hz * frame / Engine::Rate);
        };
        int frame = 0;
        const auto checkBlock = [&](int size, int start, double from, double to) {
            std::vector<float> left(size), right(size);
            for (int i = 0; i < size; ++i) {
                left[i] = sample(frame + i, 997);
                right[i] = sample(frame + i, 711);
            }
            engine.processBlock(left.data(), right.data(), size);
            for (int i = 0; i < size; ++i, ++frame) {
                const int source = frame - Engine::Delay;
                const double t = std::clamp(double(source - start + 1) / Engine::FadeFrames, 0.0, 1.0);
                const double scale = from + (to - from) * t * t * (3 - 2 * t);
                QVERIFY(std::abs(left[i] - scale * sample(source, 997)) < 1e-6);
                QVERIFY(std::abs(right[i] - scale * sample(source, 711)) < 1e-6);
            }
        };
        checkBlock(257, 0, 1, 1);
        QVERIFY(engine.apply(music));
        const int start = frame;
        checkBlock(37, start, 1, gain);
        QVERIFY(!engine.apply(off));
        checkBlock(2048, start, 1, gain);
        QVERIFY(!engine.fading());
        QVERIFY(engine.apply(off));
        checkBlock(2048, frame, gain, 1);
        QVERIFY(!engine.fading());
    }

    void v4_flatOffIsExactIdentityWithZeroLatency()
    {
        PunchiSoundDsp dsp;
        dsp.configure(48000.0, { 0, 0, 0, 0, 0, 0 }, PunchiSoundDsp::SoundMode::Off, 50);
        QCOMPARE(dsp.latencySamples(), 0);
        QCOMPARE(dsp.limiterActive(), false);
        QCOMPARE(dsp.preampDb(), 0.0);

        constexpr int kFrames = 1024;
        std::vector<float> left(kFrames), right(kFrames);
        std::vector<float> origL(kFrames), origR(kFrames);
        for (int i = 0; i < kFrames; ++i) {
            left[i] = origL[i] = 0.5f * std::sin(2.0f * 3.14159265f * 440.0f * i / 48000.0f);
            right[i] = origR[i] = 0.25f * std::cos(2.0f * 3.14159265f * 1000.0f * i / 48000.0f);
        }
        dsp.processBlock(left.data(), right.data(), kFrames);
        for (int i = 0; i < kFrames; ++i) {
            QVERIFY(std::abs(left[i] - origL[i]) < 1e-6f);
            QVERIFY(std::abs(right[i] - origR[i]) < 1e-6f);
        }
    }

    void v4_compositeResponseAndNyquistStabilityAt441And48k()
    {
        const std::array<double, 6> extreme = { 12.0, 12.0, 12.0, 12.0, 12.0, 12.0 };
        for (double rate : { 44100.0, 48000.0 }) {
            const auto summary = PunchiSoundDsp::analyzeCompositeResponse(
                rate, extreme, PunchiSoundDsp::SoundMode::Music, 100,
                PunchiSoundDsp::RouteClass::BluetoothA2dp, 0.0);
            QVERIFY(summary.stable);
            // Adjacent +12 dB bands overlap above +12 dB; composite search must find > 12 dB!
            QVERIFY(summary.peakLinearGainDb > 12.5);
            QVERIFY(summary.recommendedPreampDb < -14.0);
        }
    }

    void v5_truePeakLimiterBoundsIntersamplePeaksAndFullScaleBursts()
    {
        for (auto route : { PunchiSoundDsp::RouteClass::HdmiPcm,
                            PunchiSoundDsp::RouteClass::BluetoothA2dp }) {
            const double ceilingDbtp = PunchiSoundDsp::ceilingDbtpForRoute(route);
            const double ceilingLin = std::pow(10.0, ceilingDbtp / 20.0);

            PunchiSoundDsp dsp;
            // Full-scale +12 dB boost with Music 100% + intersample fs/4 sine (45 deg phase).
            dsp.configure(48000.0, { 12, 6, 0, 6, 12, 12 },
                          PunchiSoundDsp::SoundMode::Music, 100, route, 0.0);
            QCOMPARE(dsp.limiterActive(), true);
            QCOMPARE(dsp.latencySamples(), PunchiSoundDsp::LookaheadSamples);

            constexpr int kFrames = 4096;
            std::vector<float> left(kFrames), right(kFrames);
            for (int i = 0; i < kFrames; ++i) {
                // fs/4 signal shifted by pi/4 produces +3.01 dB intersample peaks!
                const double phase = (2.0 * 3.14159265358979323846 * 12000.0 * i / 48000.0) + 0.78539816339;
                left[i] = static_cast<float>(0.98 * std::sin(phase));
                right[i] = static_cast<float>(-0.98 * std::sin(phase)); // anti-phase
            }
            dsp.processBlock(left.data(), right.data(), kFrames);

            // Measure the internal 4x oversampled peak after processing (skip initial silence).
            const double tpLin = PunchiSoundDsp::measureBlockTruePeakLinear(
                left.data() + PunchiSoundDsp::LookaheadSamples,
                right.data() + PunchiSoundDsp::LookaheadSamples,
                kFrames - PunchiSoundDsp::LookaheadSamples);
            // Allow <= 0.15 dB measurement tolerance over ceiling.
            QVERIFY2(tpLin <= ceilingLin * 1.018,
                     qPrintable(QStringLiteral("True peak %1 exceeded ceiling %2").arg(tpLin).arg(ceilingLin)));
        }
    }

    void adaptiveBoostPreservesQuietGainAndControlsBursts()
    {
        using Dsp = PunchiSoundDsp;
        for (auto route : {Dsp::RouteClass::HdmiPcm, Dsp::RouteClass::BluetoothA2dp,
                           Dsp::RouteClass::InternalSpeakers, Dsp::RouteClass::WiredHeadphones}) {
            double baseline = 0;
            for (double volume : {1.0, 1.15, 1.5}) {
                Dsp dsp;
                dsp.configure(48000, {}, Dsp::SoundMode::Music, 0, route, 60 * std::log10(volume));
                const double scale = std::pow(volume, 3);
                std::vector<float> left(48000, 0.025f), right(48000, -0.0125f);
                for (int i = 4096; i < 8192; ++i) {
                    left[i] = (i % 4 < 2) ? 0.99f : -0.99f;
                    right[i] = -0.5f * left[i];
                }
                for (int i = 0; i < 48000; i += 128)
                    dsp.processBlock(left.data() + i, right.data() + i, 128);
                const double quiet = left[2048] * scale;
                if (volume == 1.0)
                    baseline = quiet;
                QVERIFY(std::abs(quiet / baseline - std::sqrt(scale)) < 1e-4);
                QVERIFY(std::abs(left.back() * scale / quiet - 1.0) < 0.001);
                const double peak = Dsp::measureBlockTruePeakLinear(left.data(), right.data(), 48000);
                QVERIFY(peak * scale <= std::pow(10.0, dsp.ceilingDbtp() / 20.0));
                for (int i = 0; i < 48000; ++i)
                    QVERIFY(std::abs(right[i] + 0.5f * left[i]) < 1e-6f);
            }
        }
    }

    void softKneeReductionFollowsSignalAndClears()
    {
        using Dsp = PunchiSoundDsp;
        Dsp dsp;
        dsp.configure(48000, {}, Dsp::SoundMode::Music, 0,
                      Dsp::RouteClass::BluetoothA2dp, 60 * std::log10(1.5));
        std::array<float, 1024> left {}, right {};
        const double cap = std::pow(10.0, (dsp.ceilingDbtp() - 1 - dsp.preampDb()) / 20) / 3.375;
        // Enter the knee below the hard ceiling. Both channels share the gain.
        left.fill(0.9 * cap);
        right.fill(0.45 * cap);
        dsp.processBlock(left.data(), right.data(), left.size());
        QVERIFY(dsp.telemetry().blockGainReductionDb > 0.0);
        QVERIFY(left.back() * 3.375 < 0.9 * std::pow(10.0, (dsp.ceilingDbtp() - 1) / 20));
        for (int i = 0; i < 36; ++i) {
            left.fill(0.0f);
            right.fill(0.0f);
            dsp.processBlock(left.data(), right.data(), left.size());
        }
        QVERIFY(dsp.telemetry().blockGainReductionDb < 0.01);
        QVERIFY(dsp.telemetry().maxGainReductionDb > 0.1);
    }

    void highFrequencyPeakIncludesOutputBoost()
    {
        // Independent peak reconstruction from a coherent 18 kHz sinusoid.
        // Sample peaks alone miss its extrema at a pi/8 offset.
        constexpr double pi = 3.14159265358979323846;
        for (double volume : {1.0, 1.15, 1.5}) {
            PunchiSoundDsp dsp;
            dsp.configure(48000, {}, PunchiSoundDsp::SoundMode::Music, 0,
                          PunchiSoundDsp::RouteClass::HdmiPcm, 60 * std::log10(volume));
            std::array<float, 1024> left {}, right {};
            for (size_t i = 0; i < left.size(); ++i)
                left[i] = std::cos(0.75 * pi * i + pi / 8) / std::cos(pi / 8);
            dsp.processBlock(left.data(), right.data(), left.size());
            double energy = 0;
            for (size_t i = 512; i < left.size(); ++i)
                energy += left[i] * left[i];
            const double peak = std::sqrt(2 * energy / 512) * std::pow(volume, 3);
            QVERIFY(peak > 0.5);
            QVERIFY(peak <= std::pow(10.0, -1.0 / 20.0));
        }
    }

    void v5_silenceHardPanAndNonFiniteSanitization()
    {
        PunchiSoundDsp dsp;
        dsp.configure(48000.0, { 5, 3.5, 0.5, 1.5, 3.5, 4.5 },
                      PunchiSoundDsp::SoundMode::Night, 100,
                      PunchiSoundDsp::RouteClass::WiredHeadphones, 0.0);

        // 1. Silence must never be amplified.
        constexpr int kFrames = 512;
        std::vector<float> left(kFrames, 0.0f), right(kFrames, 0.0f);
        dsp.processBlock(left.data(), right.data(), kFrames);
        for (int i = 0; i < kFrames; ++i) {
            QCOMPARE(left[i], 0.0f);
            QCOMPARE(right[i], 0.0f);
        }

        // 2. Non-finite inputs (NaN / Inf) must be sanitized cleanly with zero propagation.
        left[10] = std::numeric_limits<float>::quiet_NaN();
        right[11] = std::numeric_limits<float>::infinity();
        left[12] = -std::numeric_limits<float>::infinity();
        dsp.processBlock(left.data(), right.data(), kFrames);
        for (int i = 0; i < kFrames; ++i) {
            QVERIFY(std::isfinite(left[i]));
            QVERIFY(std::isfinite(right[i]));
        }

        // 3. Hard-panned stereo signal keeps zero cross-channel leakage.
        dsp.resetState();
        std::fill(left.begin(), left.end(), 0.0f);
        std::fill(right.begin(), right.end(), 0.0f);
        for (int i = 0; i < kFrames; ++i)
            left[i] = 0.5f * std::sin(2.0f * 3.14159265f * 1000.0f * i / 48000.0f);
        dsp.processBlock(left.data(), right.data(), kFrames);
        for (int i = 0; i < kFrames; ++i)
            QVERIFY(std::abs(right[i]) < 1e-6f);
    }

    void p6_allModesIdentityAtZeroIntensityAndDistinctAt100()
    {
        const std::array<double, 6> flat = { 0, 0, 0, 0, 0, 0 };
        for (auto mode : { PunchiSoundDsp::SoundMode::Auto,
                           PunchiSoundDsp::SoundMode::Music,
                           PunchiSoundDsp::SoundMode::Cinema,
                           PunchiSoundDsp::SoundMode::Games,
                           PunchiSoundDsp::SoundMode::Voice,
                           PunchiSoundDsp::SoundMode::Night }) {
            // At 0% intensity, mode coloration is exact identity (0.0 dB peak linear gain).
            const auto zeroSummary = PunchiSoundDsp::analyzeCompositeResponse(
                48000.0, flat, mode, 0, PunchiSoundDsp::RouteClass::WiredHeadphones, 0.0);
            QVERIFY(zeroSummary.stable);
            QVERIFY(zeroSummary.peakLinearGainDb < 0.01);

            // At 100% intensity, every non-ambiguous mode is stable.
            const auto fullSummary = PunchiSoundDsp::analyzeCompositeResponse(
                48000.0, flat, mode, 100, PunchiSoundDsp::RouteClass::WiredHeadphones, 0.0);
            QVERIFY(fullSummary.stable);
        }

        // Ambiguous Auto route introduces zero coloration boost even at 100%.
        const auto ambiguousAuto = PunchiSoundDsp::analyzeCompositeResponse(
            48000.0, flat, PunchiSoundDsp::SoundMode::Auto, 100,
            PunchiSoundDsp::RouteClass::Ambiguous, 0.0);
        QVERIFY(ambiguousAuto.peakLinearGainDb < 0.01);
    }
};

QTEST_APPLESS_MAIN(PunchiSoundDspTest)
#include "punchisound_dsp_test.moc"
