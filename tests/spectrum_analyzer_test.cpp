// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <cmath>
#include <vector>
#include "adapters/kde/native/media/spectrumanalyzer.h"

namespace {
constexpr float kPi = 3.14159265358979323846F;
}

class SpectrumAnalyzerTest : public QObject
{
    Q_OBJECT
private slots:
    void detectsDominantToneAroundOneKilohertz()
    {
        SpectrumAnalyzer analyzer;
        analyzer.configure(48000);

        // Silence keeps every band at zero.
        std::vector<float> silence(SpectrumAnalyzer::WindowSize * 2, 0.0F);
        QVERIFY(analyzer.processInterleaved(silence.data(), SpectrumAnalyzer::WindowSize, 2));
        for (float level : analyzer.levels())
            QCOMPARE(level, 0.0F);

        // Feed a 1000 Hz stereo sine wave (band index 13 = 1000 Hz).
        std::vector<float> tone(SpectrumAnalyzer::WindowSize * 2, 0.0F);
        for (std::size_t frame = 0; frame < SpectrumAnalyzer::WindowSize; ++frame) {
            const float sample = 0.5F * std::sin(2.0F * kPi * 1000.0F
                                                 * static_cast<float>(frame) / 48000.0F);
            tone[frame * 2] = sample;
            tone[frame * 2 + 1] = sample;
        }
        QVERIFY(analyzer.processInterleaved(tone.data(), SpectrumAnalyzer::WindowSize, 2));
        const auto &levels = analyzer.levels();
        QVERIFY(levels[13] > 0.3F);
        QVERIFY(levels[13] > levels[0] + 0.2F);
        QVERIFY(levels[13] > levels[23] + 0.2F);

        analyzer.reset();
        for (float level : analyzer.levels())
            QCOMPARE(level, 0.0F);
    }
};

QTEST_MAIN(SpectrumAnalyzerTest)
#include "spectrum_analyzer_test.moc"
