// SPDX-License-Identifier: GPL-3.0-or-later
// PunchiSound — PunchiSoft / Cristian Munoz.
#include "punchisounddsp.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr double kMinSampleRate = 8000.0;
constexpr double kMaxSampleRate = 384000.0;

constexpr std::array<double, PunchiSoundDsp::BandCount> kBandFreqs = {
    60.0, 170.0, 400.0, 1000.0, 3500.0, 10000.0
};
constexpr std::array<double, PunchiSoundDsp::BandCount> kBandQs = {
    1.0, 1.1, 1.1, 1.1, 1.1, 1.0
};

// Standard windowed-sinc 4-phase 12-tap interpolator (Hann-windowed sinc, exact DC=1.0 per phase)
// used for clean intersample true-peak estimation without phase-group skew.
struct PolyphaseTable {
    double phase[4][12];
    PolyphaseTable() {
        for (int p = 0; p < 4; ++p) {
            const double frac = static_cast<double>(p) / 4.0;
            double sum = 0.0;
            for (int k = 0; k < 12; ++k) {
                const double n = static_cast<double>(k - 5) - frac;
                double sinc = 1.0;
                if (std::abs(n) > 1e-9)
                    sinc = std::sin(kPi * n) / (kPi * n);
                const double pos = (static_cast<double>(k) + (1.0 - frac)) / 12.0;
                const double win = 0.5 * (1.0 - std::cos(2.0 * kPi * pos));
                phase[p][k] = sinc * win;
                sum += phase[p][k];
            }
            if (std::abs(sum) > 1e-12) {
                for (int k = 0; k < 12; ++k)
                    phase[p][k] /= sum;
            }
        }
    }
};

const PolyphaseTable &polyphaseTable()
{
    static const PolyphaseTable kTable;
    return kTable;
}

inline double flushDenormal(double x) noexcept
{
    return (std::abs(x) < 1e-24) ? 0.0 : x;
}

inline double sanitizeSample(float x) noexcept
{
    if (!std::isfinite(x))
        return 0.0;
    return std::clamp(static_cast<double>(x), -8.0, 8.0);
}

inline double linearToDb(double lin) noexcept
{
    if (lin <= 1e-6)
        return -120.0;
    return 20.0 * std::log10(lin);
}

inline double dbToLinear(double db) noexcept
{
    return std::pow(10.0, db / 20.0);
}

} // namespace

double PunchiSoundDsp::BiquadState::process(double x, const BiquadCoeffs &c) noexcept
{
    // Transposed Direct Form II for numerical stability at low frequencies.
    const double y = c.b0 * x + z1;
    z1 = flushDenormal(c.b1 * x - c.a1 * y + z2);
    z2 = flushDenormal(c.b2 * x - c.a2 * y);
    return y;
}

double PunchiSoundDsp::OversamplerState::pushAndPeak(double sample) noexcept
{
    hist[pos] = sample;
    double peak = std::abs(sample);
    const auto &tbl = polyphaseTable();
    for (int p = 1; p < OversampleFactor; ++p) {
        double acc = 0.0;
        int idx = pos;
        for (int k = 0; k < PolyphaseTapsPerPhase; ++k) {
            acc += hist[idx] * tbl.phase[p][k];
            idx = (idx == 0) ? (PolyphaseTapsPerPhase - 1) : (idx - 1);
        }
        peak = std::max(peak, std::abs(acc));
    }
    pos = (pos + 1) % PolyphaseTapsPerPhase;
    return peak;
}

PunchiSoundDsp::PunchiSoundDsp()
{
    (void)polyphaseTable();
    configure(48000.0, { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 }, SoundMode::Off, 50, RouteClass::Ambiguous, 0.0);
}

PunchiSoundDsp::BiquadCoeffs PunchiSoundDsp::designLowShelf(
    double sampleRate, double freqHz, double q, double gainDb)
{
    if (std::abs(gainDb) < 1e-6 || sampleRate < kMinSampleRate)
        return {};
    const double nyquist = sampleRate * 0.5;
    const double f = std::clamp(freqHz, 10.0, nyquist * 0.92);
    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * kPi * f / sampleRate;
    const double cosW = std::cos(w0);
    const double sinW = std::sin(w0);
    const double alpha = sinW / (2.0 * std::max(0.1, q));
    const double twoSqrtAAlpha = 2.0 * std::sqrt(A) * alpha;

    const double b0 = A * ((A + 1.0) - (A - 1.0) * cosW + twoSqrtAAlpha);
    const double b1 = 2.0 * A * ((A - 1.0) - (A + 1.0) * cosW);
    const double b2 = A * ((A + 1.0) - (A - 1.0) * cosW - twoSqrtAAlpha);
    const double a0 = (A + 1.0) + (A - 1.0) * cosW + twoSqrtAAlpha;
    const double a1 = -2.0 * ((A - 1.0) + (A + 1.0) * cosW);
    const double a2 = (A + 1.0) + (A - 1.0) * cosW - twoSqrtAAlpha;

    if (std::abs(a0) < 1e-12)
        return {};
    BiquadCoeffs c { b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0 };
    return isStable(c) ? c : BiquadCoeffs {};
}

PunchiSoundDsp::BiquadCoeffs PunchiSoundDsp::designHighShelf(
    double sampleRate, double freqHz, double q, double gainDb)
{
    if (std::abs(gainDb) < 1e-6 || sampleRate < kMinSampleRate)
        return {};
    const double nyquist = sampleRate * 0.5;
    const double f = std::clamp(freqHz, 10.0, nyquist * 0.92);
    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * kPi * f / sampleRate;
    const double cosW = std::cos(w0);
    const double sinW = std::sin(w0);
    const double alpha = sinW / (2.0 * std::max(0.1, q));
    const double twoSqrtAAlpha = 2.0 * std::sqrt(A) * alpha;

    const double b0 = A * ((A + 1.0) + (A - 1.0) * cosW + twoSqrtAAlpha);
    const double b1 = -2.0 * A * ((A - 1.0) + (A + 1.0) * cosW);
    const double b2 = A * ((A + 1.0) + (A - 1.0) * cosW - twoSqrtAAlpha);
    const double a0 = (A + 1.0) - (A - 1.0) * cosW + twoSqrtAAlpha;
    const double a1 = 2.0 * ((A - 1.0) - (A + 1.0) * cosW);
    const double a2 = (A + 1.0) - (A - 1.0) * cosW - twoSqrtAAlpha;

    if (std::abs(a0) < 1e-12)
        return {};
    BiquadCoeffs c { b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0 };
    return isStable(c) ? c : BiquadCoeffs {};
}

PunchiSoundDsp::BiquadCoeffs PunchiSoundDsp::designPeaking(
    double sampleRate, double freqHz, double q, double gainDb)
{
    if (std::abs(gainDb) < 1e-6 || sampleRate < kMinSampleRate)
        return {};
    const double nyquist = sampleRate * 0.5;
    const double f = std::clamp(freqHz, 10.0, nyquist * 0.92);
    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * kPi * f / sampleRate;
    const double cosW = std::cos(w0);
    const double sinW = std::sin(w0);
    const double alpha = sinW / (2.0 * std::max(0.1, q));

    const double b0 = 1.0 + alpha * A;
    const double b1 = -2.0 * cosW;
    const double b2 = 1.0 - alpha * A;
    const double a0 = 1.0 + alpha / A;
    const double a1 = -2.0 * cosW;
    const double a2 = 1.0 - alpha / A;

    if (std::abs(a0) < 1e-12)
        return {};
    BiquadCoeffs c { b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0 };
    return isStable(c) ? c : BiquadCoeffs {};
}

bool PunchiSoundDsp::isStable(const BiquadCoeffs &c)
{
    if (!std::isfinite(c.b0) || !std::isfinite(c.b1) || !std::isfinite(c.b2)
        || !std::isfinite(c.a1) || !std::isfinite(c.a2))
        return false;
    // Jury stability criterion for 2nd-order denominator 1 + a1*z^-1 + a2*z^-2:
    return std::abs(c.a2) < 1.0 && (1.0 + c.a1 + c.a2) > 0.0 && (1.0 - c.a1 + c.a2) > 0.0;
}

double PunchiSoundDsp::magnitudeDbAt(const BiquadCoeffs &c, double sampleRate, double freqHz)
{
    const double w = 2.0 * kPi * freqHz / sampleRate;
    const double cos1 = std::cos(w);
    const double sin1 = std::sin(w);
    const double cos2 = std::cos(2.0 * w);
    const double sin2 = std::sin(2.0 * w);

    const double numRe = c.b0 + c.b1 * cos1 + c.b2 * cos2;
    const double numIm = -c.b1 * sin1 - c.b2 * sin2;
    const double denRe = 1.0 + c.a1 * cos1 + c.a2 * cos2;
    const double denIm = -c.a1 * sin1 - c.a2 * sin2;

    const double numMag2 = numRe * numRe + numIm * numIm;
    const double denMag2 = std::max(1e-24, denRe * denRe + denIm * denIm);
    return 10.0 * std::log10(std::max(1e-24, numMag2 / denMag2));
}

std::array<PunchiSoundDsp::BiquadCoeffs, PunchiSoundDsp::BandCount>
PunchiSoundDsp::designEqStages(double sampleRate, const std::array<double, BandCount> &eqGainsDb)
{
    std::array<BiquadCoeffs, BandCount> stages {};
    for (int i = 0; i < BandCount; ++i) {
        const double g = std::isfinite(eqGainsDb[i]) ? std::clamp(eqGainsDb[i], -12.0, 12.0) : 0.0;
        if (i == 0)
            stages[i] = designLowShelf(sampleRate, kBandFreqs[i], kBandQs[i], g);
        else if (i == BandCount - 1)
            stages[i] = designHighShelf(sampleRate, kBandFreqs[i], kBandQs[i], g);
        else
            stages[i] = designPeaking(sampleRate, kBandFreqs[i], kBandQs[i], g);
    }
    return stages;
}

std::array<PunchiSoundDsp::BiquadCoeffs, 3> PunchiSoundDsp::designModeStages(
    double sampleRate, SoundMode mode, int intensityPercent, RouteClass routeClass)
{
    std::array<BiquadCoeffs, 3> stages {};
    const double alpha = std::clamp(intensityPercent, 0, 100) / 100.0;
    if (mode == SoundMode::Off || alpha <= 1e-6)
        return stages;

    switch (mode) {
    case SoundMode::Auto:
        if (routeClass == RouteClass::Ambiguous) {
            // Ambiguous route introduces zero coloration boost (limiter only).
            break;
        }
        if (routeClass == RouteClass::BluetoothA2dp || routeClass == RouteClass::InternalSpeakers) {
            stages[0] = designLowShelf(sampleRate, 80.0, 0.9, 1.2 * alpha);
            stages[1] = designPeaking(sampleRate, 2800.0, 1.1, 1.5 * alpha);
        } else {
            stages[0] = designLowShelf(sampleRate, 70.0, 0.9, 1.0 * alpha);
            stages[1] = designHighShelf(sampleRate, 8000.0, 0.9, 1.0 * alpha);
        }
        break;
    case SoundMode::Music:
        stages[0] = designLowShelf(sampleRate, 75.0, 0.9, 2.8 * alpha);
        stages[1] = designPeaking(sampleRate, 320.0, 1.2, -0.8 * alpha);
        stages[2] = designHighShelf(sampleRate, 6500.0, 0.9, 1.8 * alpha);
        break;
    case SoundMode::Cinema:
        stages[0] = designLowShelf(sampleRate, 65.0, 0.85, 2.0 * alpha);
        stages[1] = designPeaking(sampleRate, 2200.0, 1.2, 2.4 * alpha);
        stages[2] = designHighShelf(sampleRate, 9000.0, 0.9, 1.0 * alpha);
        break;
    case SoundMode::Games:
        // Low-latency presence and transient detail without heavy bass bloat.
        stages[0] = designLowShelf(sampleRate, 55.0, 0.9, -1.2 * alpha);
        stages[1] = designPeaking(sampleRate, 3200.0, 1.1, 2.5 * alpha);
        stages[2] = designHighShelf(sampleRate, 8500.0, 0.9, 1.5 * alpha);
        break;
    case SoundMode::Voice:
        // Playback speech clarity + low-frequency rumble relief.
        stages[0] = designLowShelf(sampleRate, 140.0, 0.9, -3.5 * alpha);
        stages[1] = designPeaking(sampleRate, 2400.0, 1.0, 3.2 * alpha);
        stages[2] = designPeaking(sampleRate, 7500.0, 1.6, -1.0 * alpha);
        break;
    case SoundMode::Night:
        // Gentle sub-bass trim so late-night transients stay controlled.
        stages[0] = designLowShelf(sampleRate, 70.0, 0.9, -2.5 * alpha);
        stages[1] = designPeaking(sampleRate, 2000.0, 1.1, 1.2 * alpha);
        break;
    case SoundMode::Off:
        break;
    }
    return stages;
}

double PunchiSoundDsp::dynamicBudgetDb(SoundMode mode, int intensityPercent)
{
    const double alpha = std::clamp(intensityPercent, 0, 100) / 100.0;
    if (mode == SoundMode::Off || alpha <= 1e-6)
        return 0.0;
    // Downward compression never adds positive makeup gain; reserve a small
    // transient margin for filter ringing across steep shelves.
    return 0.5 * alpha;
}

double PunchiSoundDsp::ceilingDbtpForRoute(RouteClass routeClass)
{
    if (routeClass == RouteClass::BluetoothA2dp || routeClass == RouteClass::InternalSpeakers)
        return -2.0;
    return -1.0;
}

PunchiSoundDsp::TransferSummary PunchiSoundDsp::analyzeCompositeResponse(
    double sampleRate,
    const std::array<double, BandCount> &eqGainsDb,
    SoundMode mode,
    int intensityPercent,
    RouteClass routeClass,
    double downstreamGainDb)
{
    TransferSummary summary {};
    const double fs = std::clamp(sampleRate, kMinSampleRate, kMaxSampleRate);
    const auto eqStages = designEqStages(fs, eqGainsDb);
    const auto modeStages = designModeStages(fs, mode, intensityPercent, routeClass);

    for (const auto &c : eqStages)
        if (!isStable(c))
            summary.stable = false;
    for (const auto &c : modeStages)
        if (!isStable(c))
            summary.stable = false;

    auto evalDb = [&](double f) {
        double total = 0.0;
        for (const auto &c : eqStages)
            total += magnitudeDbAt(c, fs, f);
        for (const auto &c : modeStages)
            total += magnitudeDbAt(c, fs, f);
        return total;
    };

    // Full usable Nyquist sweep (10 Hz to 0.495 * fs) on 512 log-spaced bins,
    // followed by golden-section refinement around the peak bin.
    constexpr int kBins = 512;
    const double fMin = 10.0;
    const double fMax = fs * 0.495;
    const double logMin = std::log(fMin);
    const double logMax = std::log(fMax);

    double bestDb = -1e9;
    double bestFreq = 1000.0;
    int bestIdx = 0;

    for (int i = 0; i <= kBins; ++i) {
        const double t = static_cast<double>(i) / static_cast<double>(kBins);
        const double f = std::exp(logMin + t * (logMax - logMin));
        const double db = evalDb(f);
        if (db > bestDb) {
            bestDb = db;
            bestFreq = f;
            bestIdx = i;
        }
    }

    // Refine peak frequency locally between neighbor bins.
    const double tLo = static_cast<double>(std::max(0, bestIdx - 1)) / static_cast<double>(kBins);
    const double tHi = static_cast<double>(std::min(kBins, bestIdx + 1)) / static_cast<double>(kBins);
    double a = std::exp(logMin + tLo * (logMax - logMin));
    double b = std::exp(logMin + tHi * (logMax - logMin));
    for (int iter = 0; iter < 16; ++iter) {
        const double m1 = a + (b - a) * 0.38196601125;
        const double m2 = a + (b - a) * 0.61803398875;
        const double d1 = evalDb(m1);
        const double d2 = evalDb(m2);
        if (d1 > d2) {
            b = m2;
            if (d1 > bestDb) { bestDb = d1; bestFreq = m1; }
        } else {
            a = m1;
            if (d2 > bestDb) { bestDb = d2; bestFreq = m2; }
        }
    }

    summary.peakLinearGainDb = std::max(0.0, bestDb);
    summary.peakFrequencyHz = bestFreq;

    // Legacy static cut: max positive band + 1.0 dB (0 dB for cut-only curves).
    double maxBandBoost = 0.0;
    for (double g : eqGainsDb)
        if (std::isfinite(g) && g > maxBandBoost)
            maxBandBoost = std::min(12.0, g);
    const double legacyCutDb = (maxBandBoost > 0.0) ? (maxBandBoost + 1.0) : 0.0;

    if (mode == SoundMode::Off) {
        summary.recommendedPreampDb = -legacyCutDb;
    } else {
        const double knownDownstream = std::max(0.0, std::isfinite(downstreamGainDb) ? downstreamGainDb : 0.0);
        const double reserveDb = std::abs(ceilingDbtpForRoute(routeClass));
        const double enhancedCutDb = summary.peakLinearGainDb
            + dynamicBudgetDb(mode, intensityPercent)
            // Reserve half of positive system gain up front. Quiet material
            // keeps the remainder, subject to the full downstream peak cap.
            + 0.5 * knownDownstream
            + reserveDb;
        summary.recommendedPreampDb = -std::clamp(std::max(legacyCutDb, enhancedCutDb), 0.0, 26.0);
    }
    return summary;
}

void PunchiSoundDsp::configure(double sampleRate,
                               const std::array<double, BandCount> &eqGainsDb,
                               SoundMode mode,
                               int intensityPercent,
                               RouteClass routeClass,
                               double downstreamGainDb)
{
    const double nextRate = std::clamp(std::isfinite(sampleRate) ? sampleRate : 48000.0,
                                       kMinSampleRate, kMaxSampleRate);
    const bool rateChanged = std::abs(nextRate - m_sampleRate) > 1.0;

    m_sampleRate = nextRate;
    m_eqGains = eqGainsDb;
    m_mode = mode;
    m_intensity = std::clamp(intensityPercent, 0, 100);
    m_routeClass = routeClass;
    m_downstreamGainDb = std::max(0.0, std::isfinite(downstreamGainDb) ? downstreamGainDb : 0.0);

    m_eqCoeffs = designEqStages(m_sampleRate, m_eqGains);
    m_modeCoeffs = designModeStages(m_sampleRate, m_mode, m_intensity, m_routeClass);

    const auto summary = analyzeCompositeResponse(
        m_sampleRate, m_eqGains, m_mode, m_intensity, m_routeClass, m_downstreamGainDb);
    m_preampDb = summary.recommendedPreampDb;
    m_currentPreamp = m_preampLinear = dbToLinear(m_preampDb);
    m_preampFrames = 0;

    m_limiterEnabled = (m_mode != SoundMode::Off);
    m_ceilingDbtp = ceilingDbtpForRoute(m_routeClass);
    // Keep the entire downstream gain in the ceiling, including 1 dB of
    // interpolation reserve. Fade in the soft knee only above unity volume.
    m_kneeWidth = std::min(0.35, 0.1 * m_downstreamGainDb);
    m_ceilingLinear = dbToLinear(m_ceilingDbtp - m_downstreamGainDb - 1.0);

    // Stereo-linked downward compressor settings for Cinema & Night modes.
    const double alpha = static_cast<double>(m_intensity) / 100.0;
    if (m_mode == SoundMode::Night && alpha > 1e-6) {
        m_compThresholdDb = -24.0;
        m_compRatio = 1.0 + 2.0 * alpha; // up to 3.0:1
    } else if (m_mode == SoundMode::Cinema && alpha > 1e-6) {
        m_compThresholdDb = -18.0;
        m_compRatio = 1.0 + 0.8 * alpha; // up to 1.8:1
    } else {
        m_compThresholdDb = 0.0;
        m_compRatio = 1.0;
    }

    m_compAttackCoeff = std::exp(-1.0 / (0.015 * m_sampleRate));  // 15 ms
    m_compReleaseCoeff = std::exp(-1.0 / (0.140 * m_sampleRate)); // 140 ms
    m_limiterReleaseCoeff = std::exp(-1.0 / (0.080 * m_sampleRate)); // 80 ms

    m_telemetry.limiterActive = m_limiterEnabled;
    m_telemetry.latencySamples = latencySamples();

    if (rateChanged)
        resetState();
}

// Audio thread only. Keep filter histories, dynamics and the delay line
// continuous while the control thread publishes new coefficients.
void PunchiSoundDsp::applyConfiguration(const PunchiSoundDsp &prepared) noexcept
{
    // Control updates can share one PipeWire quantum. Smooth their net
    // gain change over 5 ms while the limiter enforces the new ceiling
    // immediately. EQ alone needs its full attenuation from the first frame.
    if (m_limiterEnabled && prepared.m_mode == m_mode) {
        if (m_preampLinear != prepared.m_preampLinear)
            m_preampFrames = int(prepared.m_sampleRate * 0.005);
    } else {
        m_currentPreamp = prepared.m_preampLinear;
        m_preampFrames = 0;
    }
    m_sampleRate = prepared.m_sampleRate;
    m_eqGains = prepared.m_eqGains;
    m_mode = prepared.m_mode;
    m_intensity = prepared.m_intensity;
    m_routeClass = prepared.m_routeClass;
    m_eqCoeffs = prepared.m_eqCoeffs;
    m_modeCoeffs = prepared.m_modeCoeffs;
    m_preampDb = prepared.m_preampDb;
    m_preampLinear = prepared.m_preampLinear;
    m_limiterEnabled = prepared.m_limiterEnabled;
    updatePeakCeiling(prepared);
    m_compThresholdDb = prepared.m_compThresholdDb;
    m_compRatio = prepared.m_compRatio;
    m_compAttackCoeff = prepared.m_compAttackCoeff;
    m_compReleaseCoeff = prepared.m_compReleaseCoeff;
    m_limiterReleaseCoeff = prepared.m_limiterReleaseCoeff;
}

void PunchiSoundDsp::updatePeakCeiling(const PunchiSoundDsp &prepared) noexcept
{
    m_downstreamGainDb = prepared.m_downstreamGainDb;
    m_ceilingDbtp = prepared.m_ceilingDbtp;
    m_ceilingLinear = prepared.m_ceilingLinear;
    m_kneeWidth = prepared.m_kneeWidth;
}

void PunchiSoundDsp::resetState()
{
    for (auto &s : m_eqStateL) s.reset();
    for (auto &s : m_eqStateR) s.reset();
    for (auto &s : m_modeStateL) s.reset();
    for (auto &s : m_modeStateR) s.reset();
    m_rmsEnv = 0.0;
    m_compGain = 1.0;
    m_osL.reset();
    m_osR.reset();
    m_delayL.fill(0.0);
    m_delayR.fill(0.0);
    m_peakRing.fill(0.0);
    m_delayPos = 0;
    m_limiterGain = 1.0;
    resetTelemetry();
}

void PunchiSoundDsp::resetTelemetry()
{
    m_telemetry.peakInputDbtp = -120.0;
    m_telemetry.peakOutputDbtp = -120.0;
    m_telemetry.blockGainReductionDb = 0.0;
    m_telemetry.maxGainReductionDb = 0.0;
    m_telemetry.latencySamples = latencySamples();
    m_telemetry.limiterActive = m_limiterEnabled;
}

void PunchiSoundDsp::processBlock(float *left, float *right, int frames)
{
    if (!left || !right || frames <= 0)
        return;

    double blockInPeak = 0.0;
    double blockOutPeak = 0.0;
    double blockMinGain = 1.0;

    for (int n = 0; n < frames; ++n) {
        double l = sanitizeSample(left[n]);
        double r = sanitizeSample(right[n]);
        blockInPeak = std::max(blockInPeak, std::max(std::abs(l), std::abs(r)));

        // 1. Controlled pre-gain
        if (m_preampFrames > 0) {
            m_currentPreamp += (m_preampLinear - m_currentPreamp) / m_preampFrames;
            --m_preampFrames;
        }
        l *= m_currentPreamp;
        r *= m_currentPreamp;

        // 2. Six user EQ biquads (L/R independent state, matched coefficients)
        for (int b = 0; b < BandCount; ++b) {
            l = m_eqStateL[b].process(l, m_eqCoeffs[b]);
            r = m_eqStateR[b].process(r, m_eqCoeffs[b]);
        }

        // 3. Bounded mode coloration filters
        if (m_mode != SoundMode::Off) {
            for (int m = 0; m < 3; ++m) {
                l = m_modeStateL[m].process(l, m_modeCoeffs[m]);
                r = m_modeStateR[m].process(r, m_modeCoeffs[m]);
            }

            // 4. Stereo-linked downward dynamics (Cinema / Night; never amplifies silence)
            if (m_compRatio > 1.001) {
                const double instSq = 0.5 * (l * l + r * r);
                const double envCoeff = (instSq > m_rmsEnv) ? m_compAttackCoeff : m_compReleaseCoeff;
                m_rmsEnv = flushDenormal(envCoeff * m_rmsEnv + (1.0 - envCoeff) * instSq);
                const double rmsDb = linearToDb(std::sqrt(std::max(0.0, m_rmsEnv)));
                double targetCompGain = 1.0;
                if (rmsDb > m_compThresholdDb && rmsDb > -50.0) {
                    const double overDb = rmsDb - m_compThresholdDb;
                    const double reducedDb = overDb * (1.0 - 1.0 / m_compRatio);
                    targetCompGain = dbToLinear(-reducedDb);
                }
                const double gCoeff = (targetCompGain < m_compGain) ? m_compAttackCoeff : m_compReleaseCoeff;
                m_compGain = gCoeff * m_compGain + (1.0 - gCoeff) * targetCompGain;
                l *= m_compGain;
                r *= m_compGain;
            }
        }

        // 5. Stereo-linked 4x oversampled lookahead true-peak limiter
        if (m_limiterEnabled) {
            const double tpL = m_osL.pushAndPeak(l);
            const double tpR = m_osR.pushAndPeak(r);
            const double tp = std::max(tpL, tpR);

            // Read delayed sample from matched lookahead buffer, then store current sample.
            const double delayedL = m_delayL[m_delayPos];
            const double delayedR = m_delayR[m_delayPos];
            m_delayL[m_delayPos] = l;
            m_delayR[m_delayPos] = r;
            m_peakRing[m_delayPos] = tp;
            m_delayPos = (m_delayPos + 1) % LookaheadSamples;

            // Maximum oversampled true peak across the entire lookahead window.
            double windowPeak = 0.0;
            for (int k = 0; k < LookaheadSamples; ++k)
                windowPeak = std::max(windowPeak, m_peakRing[k]);

            // Include the delayed sample even when its ring slot has just
            // been overwritten, particularly after a volume change.
            windowPeak = std::max({windowPeak, std::abs(delayedL), std::abs(delayedR)});
            double targetGain = 1.0;
            const double kneeStart = m_ceilingLinear * (1.0 - m_kneeWidth);
            if (windowPeak > kneeStart) {
                if (windowPeak >= m_ceilingLinear * (1.0 + m_kneeWidth)) {
                    targetGain = m_ceilingLinear / windowPeak;
                } else {
                    // Quadratic join with unity slope at entry and zero at the cap.
                    const double excess = windowPeak - kneeStart;
                    targetGain -= excess * excess / (4.0 * m_kneeWidth * m_ceilingLinear * windowPeak);
                }
            }

            if (targetGain < m_limiterGain) {
                // Apply the linked reduction before the delayed transient.
                m_limiterGain = targetGain;
            } else {
                m_limiterGain = m_limiterReleaseCoeff * m_limiterGain
                    + (1.0 - m_limiterReleaseCoeff) * targetGain;
            }

            l = delayedL * m_limiterGain;
            r = delayedR * m_limiterGain;
            blockMinGain = std::min(blockMinGain, m_limiterGain);
        }

        blockOutPeak = std::max(blockOutPeak, std::max(std::abs(l), std::abs(r)));
        left[n] = static_cast<float>(l);
        right[n] = static_cast<float>(r);
    }

    m_telemetry.peakInputDbtp = std::max(m_telemetry.peakInputDbtp, linearToDb(blockInPeak));
    m_telemetry.peakOutputDbtp = std::max(m_telemetry.peakOutputDbtp, linearToDb(blockOutPeak));
    m_telemetry.blockGainReductionDb = -linearToDb(blockMinGain);
    m_telemetry.maxGainReductionDb = std::max(m_telemetry.maxGainReductionDb, m_telemetry.blockGainReductionDb);
    m_telemetry.latencySamples = latencySamples();
    m_telemetry.limiterActive = m_limiterEnabled;
}

double PunchiSoundDsp::measureBlockTruePeakLinear(const float *left, const float *right, int frames)
{
    if (!left || !right || frames <= 0)
        return 0.0;
    OversamplerState osL {};
    OversamplerState osR {};
    double peak = 0.0;
    for (int n = 0; n < frames; ++n) {
        const double pl = osL.pushAndPeak(sanitizeSample(left[n]));
        const double pr = osR.pushAndPeak(sanitizeSample(right[n]));
        peak = std::max(peak, std::max(pl, pr));
    }
    return peak;
}

PunchiSoundDsp::SoundMode PunchiSoundDsp::soundModeFromId(const char *id)
{
    if (!id)
        return SoundMode::Off;
    if (std::strcmp(id, "auto") == 0) return SoundMode::Auto;
    if (std::strcmp(id, "music") == 0) return SoundMode::Music;
    if (std::strcmp(id, "cinema") == 0) return SoundMode::Cinema;
    if (std::strcmp(id, "games") == 0) return SoundMode::Games;
    if (std::strcmp(id, "voice") == 0) return SoundMode::Voice;
    if (std::strcmp(id, "night") == 0) return SoundMode::Night;
    return SoundMode::Off;
}

const char *PunchiSoundDsp::soundModeId(SoundMode mode)
{
    switch (mode) {
    case SoundMode::Auto: return "auto";
    case SoundMode::Music: return "music";
    case SoundMode::Cinema: return "cinema";
    case SoundMode::Games: return "games";
    case SoundMode::Voice: return "voice";
    case SoundMode::Night: return "night";
    case SoundMode::Off:
    default: return "off";
    }
}
