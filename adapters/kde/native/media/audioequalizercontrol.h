// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <array>
#include <memory>

// Native PipeWire 6-band playback equalizer backend exposed to QML via
// Punchi.Kde. Hosts an in-process libpipewire-module-filter-chain with
// filter.smart = true and node.passive = true so teardown on exit/crash is
// immediate and leaves zero persistent files under ~/.config/pipewire/.
class AudioEqualizerControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool virtualMachine READ virtualMachine NOTIFY stateChanged)
    Q_PROPERTY(bool externalEqDetected READ externalEqDetected NOTIFY stateChanged)
    Q_PROPERTY(QString unavailableReason READ unavailableReason NOTIFY stateChanged)
    Q_PROPERTY(QString unsupportedModeLabel READ unsupportedModeLabel NOTIFY stateChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY stateChanged)
    Q_PROPERTY(bool active READ active NOTIFY stateChanged)
    Q_PROPERTY(bool headroomVerified READ headroomVerified NOTIFY stateChanged)
    Q_PROPERTY(QString targetNodeName READ targetNodeName NOTIFY stateChanged)
    Q_PROPERTY(QString targetDescription READ targetDescription NOTIFY stateChanged)
    Q_PROPERTY(QVariantList gains READ gains NOTIFY gainsChanged)
    Q_PROPERTY(double preampDb READ preampDb NOTIFY gainsChanged)

public:
    static constexpr int BandCount = 6;
    static constexpr double MinGainDb = -12.0;
    static constexpr double MaxGainDb = 12.0;

    explicit AudioEqualizerControl(QObject *parent = nullptr);
    ~AudioEqualizerControl() override;

    bool available() const;
    bool virtualMachine() const;
    bool externalEqDetected() const;
    QString unavailableReason() const;
    QString unsupportedModeLabel() const;
    bool enabled() const;
    bool active() const;
    bool headroomVerified() const;
    QString targetNodeName() const;
    QString targetDescription() const;
    QVariantList gains() const;
    double preampDb() const;

    Q_INVOKABLE void setEnabled(bool enabled);
    Q_INVOKABLE void setGains(const QVariantList &gains, bool ramp = true);
    Q_INVOKABLE void setBandGain(int bandIndex, double gainDb);
    Q_INVOKABLE void setTargetOutput(const QString &nodeName,
                                     const QString &description,
                                     int channels,
                                     const QString &profileName);
    Q_INVOKABLE void refreshEnvironment();
    Q_INVOKABLE void setRegistryNames(const QStringList &names);

    // Pure testable helpers (used by audio_equalizer_control_test).
    static bool isVirtualMachineMarker(const QString &value);
    static bool isExternalEqNodeName(const QString &nodeName);
    static QString classifyUnsupportedOutputMode(const QString &nodeName,
                                                 int channels,
                                                 const QString &profileName);
    static double clampGainDb(double gainDb);
    static double computePreampDb(const std::array<double, BandCount> &gains);
    static double preampLinear(double preampDb);
    static QString buildFilterChainArgs(const QString &targetNodeName,
                                        const std::array<double, BandCount> &gains,
                                        double preampLin);

signals:
    void stateChanged();
    void gainsChanged();

private:
    void probeVirtualMachineAsync();
    void probeFilterChainModule();
    void failFilterChain();
    void observeVolumes(float left, float right);
    void writeParams(const std::array<double, BandCount> &gains, double linear, bool allowBoost);
    void reconcileFilterChain();
    void startFilterChain();
    void stopFilterChain();
    void scheduleRampToTarget();
    void advanceRampStep();
    void applyParamsToPipeWire(const std::array<double, BandCount> &gains, double preampLin);
    void updateComputedState();

    struct PipeWireState;
    std::unique_ptr<PipeWireState> m_pw;

    bool m_compiledWithPipeWire = false;
    bool m_filterChainModulePresent = false;
    bool m_virtualMachine = false;
    bool m_vmProbeFinished = false;
    bool m_externalEqDetected = false;
    bool m_enabled = false;
    bool m_active = false;
    bool m_headroomVerified = false;
    bool m_filterFailed = false;
    quint64 m_generation = 0;
    double m_requestedVolume = -1;
    std::array<double, BandCount> m_pendingGains {};
    QTimer m_bindDeadline;

    QString m_unavailableReason;
    QString m_unsupportedModeLabel;
    QString m_targetNodeName;
    QString m_targetDescription;
    int m_targetChannels = 2;
    QString m_targetProfileName;

    std::array<double, BandCount> m_targetGains { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    std::array<double, BandCount> m_appliedGains { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    std::array<double, BandCount> m_rampStartGains { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    double m_preampDb = 0.0;

    QTimer m_coalesceTimer;
    QTimer m_rampTimer;
    int m_rampStep = 0;
    static constexpr int RampTotalSteps = 4;
};
