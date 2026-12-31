// SPDX-License-Identifier: GPL-3.0-or-later
// PunchiSound — PunchiSoft / Cristian Munoz.
// Pure in-process stereo DSP engine: double-precision 6-band EQ, composite
// Nyquist transfer-function budget, 7 bounded sound modes, and a
// 4x oversampled stereo-linked lookahead true-peak limiter.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>

class PunchiSoundDsp
{
public:
    static constexpr int BandCount = 6;
    static constexpr int LookaheadSamples = 64; // 1.33 ms at 48 kHz
    static constexpr int OversampleFactor = 4;
    static constexpr int PolyphaseTapsPerPhase = 12; // Windowed sinc interpolation

    enum class SoundMode : uint8_t {
        Off = 0,
        Auto,
        Music,
        Cinema,
        Games,
        Voice,
        Night
    };

    enum class RouteClass : uint8_t {
        Ambiguous = 0,
        InternalSpeakers,
        WiredHeadphones,
        HdmiPcm,
        BluetoothA2dp
    };

    struct BiquadCoeffs {
        double b0 = 1.0;
        double b1 = 0.0;
        double b2 = 0.0;
        double a1 = 0.0;
        double a2 = 0.0;
    };

    struct TransferSummary {
        double peakLinearGainDb = 0.0;
        double peakFrequencyHz = 0.0;
        double recommendedPreampDb = 0.0;
        bool stable = true;
    };

    struct Telemetry {
        double peakInputDbtp = -120.0;
        double peakOutputDbtp = -120.0;
        double blockGainReductionDb = 0.0;
        double maxGainReductionDb = 0.0;
        int latencySamples = 0;
        bool limiterActive = false;
    };

    PunchiSoundDsp();

    void configure(double sampleRate,
                   const std::array<double, BandCount> &eqGainsDb,
                   SoundMode mode,
                   int intensityPercent,
                   RouteClass routeClass = RouteClass::Ambiguous,
                   double downstreamGainDb = 0.0);

    void updatePeakCeiling(const PunchiSoundDsp &prepared) noexcept;
    void applyConfiguration(const PunchiSoundDsp &prepared) noexcept;
    void resetState();

    // Real-time-safe stereo block processing: zero heap allocations, zero locks,
    // zero logging, non-finite inputs sanitized to 0.0f.
    void processBlock(float *left, float *right, int frames);

    double sampleRate() const { return m_sampleRate; }
    SoundMode mode() const { return m_mode; }
    int intensity() const { return m_intensity; }
    double ceilingDbtp() const { return m_ceilingDbtp; }
    double preampDb() const { return m_preampDb; }
    int latencySamples() const { return m_limiterEnabled ? LookaheadSamples : 0; }
    bool limiterActive() const { return m_limiterEnabled; }
    Telemetry telemetry() const { return m_telemetry; }
    void resetTelemetry();

    // Pure math helpers (tested directly by punchisound_dsp_test for V4/V5).
    static BiquadCoeffs designLowShelf(double sampleRate, double freqHz, double q, double gainDb);
    static BiquadCoeffs designHighShelf(double sampleRate, double freqHz, double q, double gainDb);
    static BiquadCoeffs designPeaking(double sampleRate, double freqHz, double q, double gainDb);
    static bool isStable(const BiquadCoeffs &c);
    static double magnitudeDbAt(const BiquadCoeffs &c, double sampleRate, double freqHz);

    static TransferSummary analyzeCompositeResponse(double sampleRate,
                                                    const std::array<double, BandCount> &eqGainsDb,
                                                    SoundMode mode,
                                                    int intensityPercent,
                                                    RouteClass routeClass = RouteClass::Ambiguous,
                                                    double downstreamGainDb = 0.0);

    static double measureBlockTruePeakLinear(const float *left, const float *right, int frames);
    static double ceilingDbtpForRoute(RouteClass routeClass);
    static SoundMode soundModeFromId(const char *id);
    static const char *soundModeId(SoundMode mode);

private:
    struct BiquadState {
        double z1 = 0.0;
        double z2 = 0.0;
        double process(double x, const BiquadCoeffs &c) noexcept;
        void reset() noexcept { z1 = 0.0; z2 = 0.0; }
    };

    struct OversamplerState {
        std::array<double, PolyphaseTapsPerPhase> hist {};
        int pos = 0;
        double pushAndPeak(double sample) noexcept;
        void reset() noexcept { hist.fill(0.0); pos = 0; }
    };

    static std::array<BiquadCoeffs, BandCount> designEqStages(
        double sampleRate, const std::array<double, BandCount> &eqGainsDb);
    static std::array<BiquadCoeffs, 3> designModeStages(
        double sampleRate, SoundMode mode, int intensityPercent, RouteClass routeClass);
    static double dynamicBudgetDb(SoundMode mode, int intensityPercent);

    double m_sampleRate = 48000.0;
    std::array<double, BandCount> m_eqGains {};
    SoundMode m_mode = SoundMode::Off;
    int m_intensity = 50;
    RouteClass m_routeClass = RouteClass::Ambiguous;
    double m_downstreamGainDb = 0.0;

    bool m_limiterEnabled = false;
    double m_ceilingDbtp = -1.0;
    double m_kneeWidth = 0.0;
    double m_ceilingLinear = 0.8912509381337456;
    double m_preampDb = 0.0;
    double m_preampLinear = 1.0;
    double m_currentPreamp = 1.0;
    int m_preampFrames = 0;

    std::array<BiquadCoeffs, BandCount> m_eqCoeffs {};
    std::array<BiquadCoeffs, 3> m_modeCoeffs {};

    std::array<BiquadState, BandCount> m_eqStateL {};
    std::array<BiquadState, BandCount> m_eqStateR {};
    std::array<BiquadState, 3> m_modeStateL {};
    std::array<BiquadState, 3> m_modeStateR {};

    // Dynamics (Cinema / Night / Music adaptive relief)
    double m_rmsEnv = 0.0;
    double m_compGain = 1.0;
    double m_compThresholdDb = 0.0;
    double m_compRatio = 1.0;
    double m_compAttackCoeff = 0.0;
    double m_compReleaseCoeff = 0.0;

    // 4x oversampled stereo-linked lookahead true-peak limiter
    OversamplerState m_osL {};
    OversamplerState m_osR {};
    std::array<double, LookaheadSamples> m_delayL {};
    std::array<double, LookaheadSamples> m_delayR {};
    std::array<double, LookaheadSamples> m_peakRing {};
    int m_delayPos = 0;
    double m_limiterGain = 1.0;
    double m_limiterReleaseCoeff = 0.0;

    Telemetry m_telemetry {};
};
