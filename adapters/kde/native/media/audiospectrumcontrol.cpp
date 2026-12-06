// SPDX-License-Identifier: GPL-3.0-or-later
#include "audiospectrumcontrol.h"
#include "pipewireaudiobackend.h"

#include <QSet>
#include <QTimer>
#include <algorithm>

class AudioSpectrumManager : public QObject
{
public:
    AudioSpectrumManager()
    {
        m_pollTimer.setInterval(40);
        m_pollTimer.setTimerType(Qt::CoarseTimer);
        connect(&m_pollTimer, &QTimer::timeout, this, [this]() { pollBackend(); });
    }

    ~AudioSpectrumManager() override
    {
        m_backend.stop();
    }

    void addConsumer(AudioSpectrumControl *controller)
    {
        if (!controller || m_consumers.contains(controller))
            return;
        m_consumers.insert(controller);
        if (m_consumers.size() == 1) {
            m_lastGeneration = 0;
            m_lastState = PipeWireAudioBackend::State::Stopped;
            m_retryTicks = 0;
            m_backend.start();
            m_pollTimer.start();
        }
        pollBackend();
    }

    void removeConsumer(AudioSpectrumControl *controller)
    {
        m_consumers.remove(controller);
        if (m_consumers.isEmpty()) {
            m_pollTimer.stop();
            m_backend.stop();
            m_lastGeneration = 0;
            m_lastState = PipeWireAudioBackend::State::Stopped;
        }
    }

private:
    void pollBackend()
    {
        if (m_consumers.isEmpty())
            return;

        auto state = m_backend.state();
        const bool connectionNeedsRecovery = state == PipeWireAudioBackend::State::Error
            || state == PipeWireAudioBackend::State::Connecting
            || state == PipeWireAudioBackend::State::Stopped;
        if (connectionNeedsRecovery) {
            ++m_retryTicks;
            if (m_retryTicks >= 125) {
                m_retryTicks = 0;
                m_backend.stop();
                m_backend.start();
                state = m_backend.state();
            }
        } else {
            m_retryTicks = 0;
        }

        const std::uint64_t generation = m_backend.generation();
        if (generation == m_lastGeneration && state == m_lastState)
            return;

        m_lastGeneration = generation;
        m_lastState = state;
        const bool available = state == PipeWireAudioBackend::State::Paused
            || state == PipeWireAudioBackend::State::Streaming;

        SpectrumAnalyzer::Levels nativeLevels{};
        if (state == PipeWireAudioBackend::State::Streaming)
            nativeLevels = m_backend.levels();

        QVariantList levels;
        levels.reserve(static_cast<qsizetype>(nativeLevels.size()));
        float strongestLevel = 0.0F;
        for (const float level : nativeLevels) {
            levels.append(level);
            strongestLevel = std::max(strongestLevel, level);
        }
        const bool active = available && strongestLevel >= 0.02F;

        const auto consumers = m_consumers;
        for (AudioSpectrumControl *controller : consumers) {
            if (controller)
                controller->applySnapshot(levels, available, active);
        }
    }

    PipeWireAudioBackend m_backend;
    QTimer m_pollTimer;
    QSet<AudioSpectrumControl *> m_consumers;
    std::uint64_t m_lastGeneration = 0;
    PipeWireAudioBackend::State m_lastState = PipeWireAudioBackend::State::Stopped;
    int m_retryTicks = 0;
};

namespace {
AudioSpectrumManager &sharedManager()
{
    static auto *manager = new AudioSpectrumManager;
    return *manager;
}

QVariantList silentLevels()
{
    QVariantList levels;
    levels.reserve(static_cast<qsizetype>(SpectrumAnalyzer::BandCount));
    for (std::size_t band = 0; band < SpectrumAnalyzer::BandCount; ++band)
        levels.append(0.0F);
    return levels;
}
}

AudioSpectrumControl::AudioSpectrumControl(QObject *parent)
    : QObject(parent)
    , m_levels(silentLevels())
{
}

AudioSpectrumControl::~AudioSpectrumControl()
{
    if (m_enabled)
        sharedManager().removeConsumer(this);
}

void AudioSpectrumControl::setEnabled(bool enabled)
{
    if (m_enabled == enabled)
        return;
    m_enabled = enabled;
    emit enabledChanged();
    if (m_enabled) {
        sharedManager().addConsumer(this);
    } else {
        sharedManager().removeConsumer(this);
        clearSnapshot();
    }
}

void AudioSpectrumControl::applySnapshot(const QVariantList &levels, bool available, bool active)
{
    const bool levelsChangedFlag = m_levels != levels;
    const bool availableChangedFlag = m_available != available;
    const bool activeChangedFlag = m_active != active;
    if (!levelsChangedFlag && !availableChangedFlag && !activeChangedFlag)
        return;
    if (levelsChangedFlag)
        m_levels = levels;
    if (availableChangedFlag)
        m_available = available;
    if (activeChangedFlag)
        m_active = active;
    if (levelsChangedFlag)
        emit levelsChanged();
    if (availableChangedFlag)
        emit availableChanged();
    if (activeChangedFlag)
        emit activeChanged();
}

void AudioSpectrumControl::clearSnapshot()
{
    applySnapshot(silentLevels(), false, false);
}
