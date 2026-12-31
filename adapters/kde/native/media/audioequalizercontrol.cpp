// SPDX-License-Identifier: GPL-3.0-or-later
#include "audioequalizercontrol.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDBusVariant>
#include <QFile>
#include <QFileInfo>
#include <QMetaObject>
#include <QUuid>

#include <algorithm>
#include <cmath>
#include <cstring>

#ifdef PUNCHI_HAS_PIPEWIRE
#include "punchisoundstream.h"
#include <pipewire/pipewire.h>
#include <pipewire/impl-module.h>
#include <spa/param/latency-utils.h>
#include <spa/param/props.h>
#include <spa/pod/builder.h>
#include <spa/pod/iter.h>
#include <spa/utils/dict.h>
#endif

namespace {

constexpr std::array<double, AudioEqualizerControl::BandCount> kBandFrequencies {
    60.0, 170.0, 400.0, 1000.0, 3500.0, 10000.0
};
constexpr std::array<double, AudioEqualizerControl::BandCount> kBandQ {
    1.0, 1.1, 1.1, 1.1, 1.1, 1.0
};
constexpr std::array<const char *, AudioEqualizerControl::BandCount> kBandLabels {
    "bq_lowshelf", "bq_peaking", "bq_peaking", "bq_peaking", "bq_peaking", "bq_highshelf"
};
constexpr std::array<const char *, AudioEqualizerControl::BandCount> kBandNames {
    "eq_band_1", "eq_band_2", "eq_band_3", "eq_band_4", "eq_band_5", "eq_band_6"
};

QString readTrimmedTextFile(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    return QString::fromUtf8(file.read(256)).trimmed();
}

bool detectVmViaDmi()
{
    const QStringList paths {
        QStringLiteral("/sys/class/dmi/id/product_name"),
        QStringLiteral("/sys/class/dmi/id/sys_vendor"),
        QStringLiteral("/sys/class/dmi/id/board_vendor")
    };
    for (const QString &path : paths) {
        if (AudioEqualizerControl::isVirtualMachineMarker(readTrimmedTextFile(path)))
            return true;
    }
    return false;
}

QString sanitizePipeWireString(const QString &input)
{
    QString out;
    out.reserve(input.size());
    for (const QChar ch : input) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f || ch == QLatin1Char('"') || ch == QLatin1Char('\\'))
            continue;
        out.append(ch);
    }
    return out.trimmed();
}

} // namespace

struct AudioEqualizerControl::PipeWireState
{
#ifdef PUNCHI_HAS_PIPEWIRE
    pw_thread_loop *loop = nullptr;
    pw_context *context = nullptr;
    pw_impl_module *filterModule = nullptr;
    pw_core *core = nullptr;
    pw_registry *registry = nullptr;
    spa_hook registryListener {};
    pw_node *eqCaptureNode = nullptr;
    spa_hook eqNodeListener {};
    uint32_t eqCaptureNodeId = SPA_ID_INVALID;
    QByteArray captureName;
    quint64 generation = 0;

    std::unique_ptr<PunchiSoundStream> sound;
#endif
};

AudioEqualizerControl::AudioEqualizerControl(QObject *parent)
    : QObject(parent)
    , m_pw(std::make_unique<PipeWireState>())
{
#ifdef PUNCHI_HAS_PIPEWIRE
    m_compiledWithPipeWire = true;
#else
    m_compiledWithPipeWire = false;
#endif

    m_coalesceTimer.setSingleShot(true);
    m_coalesceTimer.setInterval(33);
    connect(&m_coalesceTimer, &QTimer::timeout, this, [this]() {
        if (m_active) {
            const double lin = preampLinear(m_preampDb);
            applyParamsToPipeWire(m_targetGains, lin);
            m_appliedGains = m_targetGains;
        }
    });

    m_rampTimer.setSingleShot(false);
    m_rampTimer.setInterval(10);
    connect(&m_rampTimer, &QTimer::timeout, this, &AudioEqualizerControl::advanceRampStep);

#ifdef PUNCHI_HAS_PIPEWIRE
    m_soundMonitor.setInterval(100);
    connect(&m_soundMonitor, &QTimer::timeout, this, [this] {
        if (m_usingSoundFilter && m_pw->sound) {
            bool running = false;
            const bool verified = m_pw->sound->verified(running);
            setReductionDb(running ? m_pw->sound->reductionDb() : 0.0);
            onSoundFilterStateChanged(verified, m_pw->sound->failed(), running);
        }
    });
#endif
    m_bindDeadline.setSingleShot(true);
    m_bindDeadline.setInterval(3000);
    connect(&m_bindDeadline, &QTimer::timeout, this, &AudioEqualizerControl::failFilterChain);
    refreshEnvironment();
}

AudioEqualizerControl::~AudioEqualizerControl()
{
    m_coalesceTimer.stop();
    m_rampTimer.stop();
    stopFilterChain();
}

bool AudioEqualizerControl::available() const
{
    return m_unavailableReason.isEmpty();
}

bool AudioEqualizerControl::virtualMachine() const { return m_virtualMachine; }
bool AudioEqualizerControl::externalEqDetected() const { return m_externalEqDetected; }
QString AudioEqualizerControl::unavailableReason() const { return m_unavailableReason; }
QString AudioEqualizerControl::unsupportedModeLabel() const { return m_unsupportedModeLabel; }
bool AudioEqualizerControl::enabled() const { return m_enabled; }
bool AudioEqualizerControl::active() const { return m_active; }
bool AudioEqualizerControl::headroomVerified() const { return m_headroomVerified; }
QString AudioEqualizerControl::soundMode() const { return m_soundMode; }
int AudioEqualizerControl::intensity() const { return m_intensity; }
bool AudioEqualizerControl::soundModeAvailable() const { return m_compiledWithPipeWire && available() && !m_soundFailed; }
bool AudioEqualizerControl::limiterVerified() const { return m_limiterVerified; }
QString AudioEqualizerControl::activeSoundMode() const { return m_activeSoundMode; }
QString AudioEqualizerControl::targetNodeName() const { return m_targetNodeName; }
QString AudioEqualizerControl::targetDescription() const { return m_targetDescription; }
double AudioEqualizerControl::preampDb() const
{
    return m_usingSoundFilter ? m_confirmedPreampDb : m_preampDb;
}

QVariantList AudioEqualizerControl::gains() const
{
    QVariantList list;
    list.reserve(BandCount);
    for (double g : m_targetGains)
        list.append(g);
    return list;
}

bool AudioEqualizerControl::isVirtualMachineMarker(const QString &value)
{
    const QString lower = value.trimmed().toLower();
    if (lower.isEmpty() || lower == QLatin1String("none"))
        return false;
    static const QStringList markers {
        QStringLiteral("kvm"),
        QStringLiteral("qemu"),
        QStringLiteral("vmware"),
        QStringLiteral("oracle"),
        QStringLiteral("virtualbox"),
        QStringLiteral("vbox"),
        QStringLiteral("microsoft"),
        QStringLiteral("hyper-v"),
        QStringLiteral("xen"),
        QStringLiteral("bochs"),
        QStringLiteral("parallels"),
        QStringLiteral("bhyve"),
        QStringLiteral("uml"),
        QStringLiteral("zvm"),
        QStringLiteral("wsl"),
        QStringLiteral("amazon")
    };
    for (const QString &marker : markers) {
        if (lower.contains(marker))
            return true;
    }
    return false;
}

bool AudioEqualizerControl::isExternalEqNodeName(const QString &nodeName)
{
    const QString lower = nodeName.trimmed().toLower();
    if (lower.isEmpty() || lower.startsWith(QLatin1String("punchi.")))
        return false;
    return lower.contains(QLatin1String("easyeffects"))
        || lower.contains(QLatin1String("jamesdsp"))
        || lower.contains(QLatin1String("effect_input.eq"))
        || lower.contains(QLatin1String("pulseffects"));
}

QString AudioEqualizerControl::classifyUnsupportedOutputMode(const QString &nodeName,
                                                             int channels,
                                                             const QString &profileName)
{
    const QString lowerNode = nodeName.trimmed().toLower();
    const QString lowerProfile = profileName.trimmed().toLower();
    if (lowerNode.isEmpty() || lowerNode == QLatin1String("auto_null")
            || lowerNode.contains(QLatin1String("null-sink"))
            || lowerNode.contains(QLatin1String("dummy"))) {
        return QStringLiteral("dummy");
    }
    if (lowerProfile.contains(QLatin1String("headset-head-unit"))
            || lowerProfile.contains(QLatin1String("hfp"))
            || lowerProfile.contains(QLatin1String("hsp"))
            || lowerNode.contains(QLatin1String("headset-head-unit"))) {
        return QStringLiteral("HFP/HSP");
    }
    if (lowerProfile.contains(QLatin1String("iec958"))
            || lowerProfile.contains(QLatin1String("passthrough"))
            || lowerProfile.contains(QLatin1String("ac3"))
            || lowerProfile.contains(QLatin1String("dts"))) {
        return QStringLiteral("Passthrough");
    }
    if (channels > 0 && channels < 2)
        return QStringLiteral("Mono");
    if (channels > 2)
        return QStringLiteral("Surround");
    return {};
}

double AudioEqualizerControl::clampGainDb(double gainDb)
{
    if (!std::isfinite(gainDb))
        return 0.0;
    const double clamped = std::clamp(gainDb, MinGainDb, MaxGainDb);
    const double snapped = std::round(clamped * 2.0) / 2.0;
    return std::abs(snapped) < 0.01 ? 0.0 : snapped;
}

double AudioEqualizerControl::computePreampDb(const std::array<double, BandCount> &gains)
{
    double maxBoost = 0.0;
    for (double g : gains) {
        const double clamped = clampGainDb(g);
        if (clamped > maxBoost)
            maxBoost = clamped;
    }
    if (maxBoost <= 0.0)
        return 0.0;
    return std::max(-(MaxGainDb + 1.0), -(maxBoost + 1.0));
}

double AudioEqualizerControl::preampLinear(double preampDb)
{
    if (!std::isfinite(preampDb))
        return 1.0;
    const double clamped = std::clamp(preampDb, -24.0, 0.0);
    return std::pow(10.0, clamped / 20.0);
}

QString AudioEqualizerControl::buildFilterChainArgs(const QString &targetNodeName,
                                                    const std::array<double, BandCount> &gains,
                                                    double preampLin)
{
    const QString safeTarget = sanitizePipeWireString(targetNodeName);
    const double safeLin = std::isfinite(preampLin) ? std::clamp(preampLin, 0.05, 1.0) : 1.0;
    QString nodes;
    for (int i = 0; i < BandCount; ++i) {
        nodes += QStringLiteral(
            "{ type = builtin name = %1 label = %2 control = { \"Freq\" = %3 \"Q\" = %4 \"Gain\" = %5 } }\n")
            .arg(QLatin1String(kBandNames[i]))
            .arg(QLatin1String(kBandLabels[i]))
            .arg(kBandFrequencies[i], 0, 'f', 1)
            .arg(kBandQ[i], 0, 'f', 2)
            .arg(std::min(0.0, clampGainDb(gains[i])), 0, 'f', 1);
    }

    return QStringLiteral(
        "{\n"
        "  node.description = \"Punchi Dashboard Equalizer\"\n"
        "  media.name = \"Punchi Dashboard Equalizer\"\n"
        "  filter.graph = {\n"
        "    nodes = [\n"
        "%1"
        "    ]\n"
        "    links = [\n"
        "      { output = \"eq_band_1:Out\" input = \"eq_band_2:In\" }\n"
        "      { output = \"eq_band_2:Out\" input = \"eq_band_3:In\" }\n"
        "      { output = \"eq_band_3:Out\" input = \"eq_band_4:In\" }\n"
        "      { output = \"eq_band_4:Out\" input = \"eq_band_5:In\" }\n"
        "      { output = \"eq_band_5:Out\" input = \"eq_band_6:In\" }\n"
        "    ]\n"
        "  }\n"
        "  audio.channels = 2\n"
        "  audio.position = [ FL FR ]\n"
        "  capture.props = {\n"
        "    node.name = \"punchi.dashboard.eq.input\"\n"
        "    media.class = Audio/Sink\n"
        "    media.role = DSP\n"
        "    node.virtual = true\n"
        "    filter.smart = true\n"
        "    filter.smart.name = \"punchi.dashboard.eq\"\n"
        "    filter.smart.target = { node.name = \"%2\" }\n"
        "    channelVolumes = [ %3 %3 ]\n"
        "  }\n"
        "  playback.props = {\n"
        "    node.name = \"punchi.dashboard.eq.output\"\n"
        "    node.passive = true\n"
        "  }\n"
        "}\n")
        .arg(nodes)
        .arg(safeTarget)
        .arg(safeLin, 0, 'f', 6);
}

void AudioEqualizerControl::probeFilterChainModule()
{
    if (!m_compiledWithPipeWire) {
        m_filterChainModulePresent = false;
        return;
    }
    QStringList searchDirs;
    const QByteArray envDir = qgetenv("PIPEWIRE_MODULE_DIR");
    if (!envDir.isEmpty())
        searchDirs.append(QString::fromLocal8Bit(envDir));
    searchDirs << QStringLiteral("/usr/lib64/pipewire-0.3")
               << QStringLiteral("/usr/lib/pipewire-0.3")
               << QStringLiteral("/usr/lib/x86_64-linux-gnu/pipewire-0.3")
               << QStringLiteral("/usr/lib/aarch64-linux-gnu/pipewire-0.3");
    for (const QString &dir : searchDirs) {
        if (QFileInfo::exists(dir + QStringLiteral("/libpipewire-module-filter-chain.so"))) {
            m_filterChainModulePresent = true;
            return;
        }
    }
    m_filterChainModulePresent = false;
}

void AudioEqualizerControl::probeVirtualMachineAsync()
{
    // Synchronous lightweight DMI fallback first so initial state is never blind.
    if (detectVmViaDmi()) {
        m_virtualMachine = true;
        m_vmProbeFinished = true;
        updateComputedState();
        return;
    }

    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.systemd1"),
        QStringLiteral("/org/freedesktop/systemd1"),
        QStringLiteral("org.freedesktop.DBus.Properties"),
        QStringLiteral("Get"));
    call << QStringLiteral("org.freedesktop.systemd1.Manager")
         << QStringLiteral("Virtualization");

    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(call, 1500);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        QDBusPendingReply<QDBusVariant> reply = *w;
        m_vmProbeFinished = true;
        if (reply.isValid()) {
            const QString virt = reply.value().variant().toString();
            const bool isVm = isVirtualMachineMarker(virt);
            if (isVm != m_virtualMachine) {
                m_virtualMachine = isVm;
                if (m_virtualMachine)
                    stopFilterChain();
            }
        }
        updateComputedState();
        reconcileFilterChain();
    });
}

void AudioEqualizerControl::refreshEnvironment()
{
    m_filterFailed = false;
    m_vmProbeFinished = false;
    probeFilterChainModule();
    probeVirtualMachineAsync();
    updateComputedState();
    reconcileFilterChain();
}

void AudioEqualizerControl::setTargetOutput(const QString &nodeName,
                                            const QString &description,
                                            int channels,
                                            const QString &profileName)
{
    const QString cleanNode = sanitizePipeWireString(nodeName);
    const QString cleanDesc = description.trimmed();
    const QString modeIssue = classifyUnsupportedOutputMode(cleanNode, channels, profileName);
    const bool targetChanged = cleanNode != m_targetNodeName || channels != m_targetChannels
        || profileName != m_targetProfileName;

    m_targetNodeName = cleanNode;
    m_targetDescription = cleanDesc.isEmpty() ? cleanNode : cleanDesc;
    m_targetChannels = channels;
    m_targetProfileName = profileName;
    m_unsupportedModeLabel = (modeIssue == QLatin1String("dummy")) ? QString() : modeIssue;

    if (targetChanged) m_filterFailed = m_soundFailed = false;
    if (targetChanged && m_active)
        stopFilterChain();

    updateComputedState();
    reconcileFilterChain();
}

void AudioEqualizerControl::setEnabled(bool enabled)
{
    if (m_enabled == enabled)
        return;
    if (enabled)
        m_soundFailed = false;
    m_enabled = enabled;
    updateComputedState();
    reconcileFilterChain();
}

void AudioEqualizerControl::setGains(const QVariantList &gains, bool ramp)
{
    std::array<double, BandCount> next { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
    const int limit = std::min(BandCount, static_cast<int>(gains.size()));
    for (int i = 0; i < limit; ++i)
        next[i] = clampGainDb(gains.at(i).toDouble());

    if (next == m_targetGains)
        return;

    m_targetGains = next;
    m_preampDb = computePreampDb(m_targetGains);
    emit gainsChanged();
    if (!m_usingSoundFilter)
        emit preampChanged();

    if (!m_active)
        return;
    if (ramp) {
        scheduleRampToTarget();
    } else {
        m_rampTimer.stop();
        m_coalesceTimer.stop();
        applyParamsToPipeWire(m_targetGains, preampLinear(m_preampDb));
        m_appliedGains = m_targetGains;
    }
}

void AudioEqualizerControl::setBandGain(int bandIndex, double gainDb)
{
    if (bandIndex < 0 || bandIndex >= BandCount)
        return;
    const double clamped = clampGainDb(gainDb);
    if (std::abs(m_targetGains[bandIndex] - clamped) < 0.01)
        return;

    m_targetGains[bandIndex] = clamped;
    m_preampDb = computePreampDb(m_targetGains);
    emit gainsChanged();
    if (!m_usingSoundFilter)
        emit preampChanged();

    if (m_active) {
        m_rampTimer.stop();
        if (!m_coalesceTimer.isActive())
            m_coalesceTimer.start();
    }
}

void AudioEqualizerControl::scheduleRampToTarget()
{
    m_coalesceTimer.stop();
    m_rampStartGains = m_appliedGains;
    m_rampStep = 0;
    m_rampTimer.start();
}

void AudioEqualizerControl::advanceRampStep()
{
    if (!m_active) {
        m_rampTimer.stop();
        return;
    }
    ++m_rampStep;
    const double t = std::min(1.0, static_cast<double>(m_rampStep) / static_cast<double>(RampTotalSteps));
    std::array<double, BandCount> stepGains {};
    for (int i = 0; i < BandCount; ++i)
        stepGains[i] = m_rampStartGains[i] + (m_targetGains[i] - m_rampStartGains[i]) * t;

    const double stepPreamp = computePreampDb(stepGains);
    applyParamsToPipeWire(stepGains, preampLinear(stepPreamp));
    m_appliedGains = stepGains;

    if (m_rampStep >= RampTotalSteps)
        m_rampTimer.stop();
}

void AudioEqualizerControl::updateComputedState()
{
    QString reason;
    if (m_virtualMachine) {
        reason = QStringLiteral("virtual-machine");
    } else if (!m_compiledWithPipeWire) {
        reason = QStringLiteral("no-pipewire");
    } else if (!m_filterChainModulePresent) {
        reason = QStringLiteral("no-filter-chain");
    } else if (!m_vmProbeFinished) {
        reason = QStringLiteral("probing");
    } else if (m_filterFailed) {
        reason = QStringLiteral("filter-failed");
    } else if (m_externalEqDetected) {
        reason = QStringLiteral("external-eq");
    } else if (m_targetChannels <= 0 || m_targetNodeName.isEmpty()
               || classifyUnsupportedOutputMode(m_targetNodeName, m_targetChannels, m_targetProfileName) == QLatin1String("dummy")) {
        reason = QStringLiteral("no-output");
    } else if (!m_unsupportedModeLabel.isEmpty()) {
        reason = QStringLiteral("unsupported-mode");
    }
    m_unavailableReason = reason;
    emit stateChanged();
}

void AudioEqualizerControl::reconcileFilterChain()
{
    const bool shouldRun = m_enabled && available();
    if (!shouldRun) {
        if (m_active)
            stopFilterChain();
        return;
    }
    // Keep one pair of ports for the lifetime of the enabled EQ. The
    // filter-chain module is a compatibility fallback on stream failure.
    const bool wantSoundFilter = !m_soundFailed;
    if (m_active && m_usingSoundFilter != wantSoundFilter) {
        stopFilterChain();
    }
    if (!m_active) {
        if (wantSoundFilter) {
            startSoundModeFilter();
            if (!m_active)
                m_soundFailed = true;
        }
        if (!m_active)
            startFilterChain();
        if (!m_active) failFilterChain();
    } else if (m_usingSoundFilter) {
        prepareSoundDsp(m_appliedGains);
    } else {
        scheduleRampToTarget();
    }
}

PunchiSoundDsp::RouteClass AudioEqualizerControl::classifyRouteClass(
    const QString &nodeName, const QString &profileName)
{
    const QString lower = (nodeName + QLatin1Char(' ') + profileName).toLower();
    if (lower.contains(QLatin1String("bluez")) || lower.contains(QLatin1String("a2dp")))
        return PunchiSoundDsp::RouteClass::BluetoothA2dp;
    if (lower.contains(QLatin1String("hdmi")) || lower.contains(QLatin1String("displayport")))
        return PunchiSoundDsp::RouteClass::HdmiPcm;
    if (lower.contains(QLatin1String("headphone")) || lower.contains(QLatin1String("headset")))
        return PunchiSoundDsp::RouteClass::WiredHeadphones;
    if (lower.contains(QLatin1String("speaker")))
        return PunchiSoundDsp::RouteClass::InternalSpeakers;
    return PunchiSoundDsp::RouteClass::Ambiguous;
}

void AudioEqualizerControl::setSoundMode(const QString &mode, int intensity)
{
    const QString normMode = QString::fromLatin1(
        PunchiSoundDsp::soundModeId(PunchiSoundDsp::soundModeFromId(mode.toUtf8().constData())));
    const int normIntensity = std::clamp(intensity, 0, 100);
    if (m_soundMode == normMode && m_intensity == normIntensity)
        return;

    m_soundFailed = false;
    m_soundMode = normMode;
    m_intensity = normIntensity;
    m_filterFailed = false;
    updateComputedState();
    reconcileFilterChain();
}

void AudioEqualizerControl::setOutputVolume(double volume)
{
    // Quickshell exposes the user-facing cubic scale, not linear amplitude.
    const double boost = std::isfinite(volume) && volume > 0.0
        ? std::max(0.0, 60.0 * std::log10(volume)) : 0.0;
    if (std::abs(boost - m_outputBoostDb) < 0.001)
        return;
    m_outputBoostDb = boost;
    if (m_usingSoundFilter)
        prepareSoundDsp(m_appliedGains);
}

void AudioEqualizerControl::setReductionDb(double db)
{
    if (m_reductionDb == db)
        return;
    m_reductionDb = db;
    emit reductionChanged();
}

void AudioEqualizerControl::prepareSoundDsp(const std::array<double, BandCount> &gains)
{
#ifdef PUNCHI_HAS_PIPEWIRE
    const auto mode = PunchiSoundDsp::soundModeFromId(m_soundMode.toUtf8().constData());
    const auto route = classifyRouteClass(m_targetNodeName, m_targetProfileName);
    m_pendingPreampDb = m_pw->sound->prepare(gains, mode, m_intensity, route, m_outputBoostDb);
    // A pending revision does not stop the limiter on the preceding block.
    // Never carry confirmation across modes or a stopped graph.
    if (m_limiterVerified || m_headroomVerified || m_activeSoundMode != m_soundMode)
        onSoundFilterStateChanged(false, false, m_activeSoundMode == m_soundMode);
#else
    Q_UNUSED(gains)
#endif
}

void AudioEqualizerControl::onSoundFilterStateChanged(bool verified, bool errorState, bool running)
{
    if (errorState) {
        m_soundFailed = true;
        stopFilterChain();
        reconcileFilterChain();
        return;
    }
    if (verified && m_confirmedPreampDb != m_pendingPreampDb) {
        m_confirmedPreampDb = m_pendingPreampDb;
        emit preampChanged();
    }
    const QString activeMode = verified || (running && m_activeSoundMode == m_soundMode)
        ? m_soundMode : QStringLiteral("off");
    const bool eqOnly = m_soundMode == QLatin1String("off");
    const bool limiter = verified && !eqOnly;
    const bool headroom = verified && eqOnly;
    if (m_limiterVerified != limiter || m_headroomVerified != headroom || m_activeSoundMode != activeMode) {
        m_limiterVerified = limiter;
        m_headroomVerified = headroom;
        m_activeSoundMode = activeMode;
        emit stateChanged();
    }
}

void AudioEqualizerControl::startSoundModeFilter()
{
#ifdef PUNCHI_HAS_PIPEWIRE
    stopFilterChain();
    if (m_targetNodeName.isEmpty())
        return;

    pw_init(nullptr, nullptr);
    m_pw->loop = pw_thread_loop_new("punchi-sound", nullptr);
    if (!m_pw->loop)
        return;

    m_pw->context = pw_context_new(pw_thread_loop_get_loop(m_pw->loop), nullptr, 0);
    if (!m_pw->context) {
        stopFilterChain();
        return;
    }

    m_pw->core = pw_context_connect(m_pw->context, nullptr, 0);
    if (!m_pw->core) {
        stopFilterChain();
        return;
    }

    m_pw->generation = m_generation;
    const QString safeTarget = sanitizePipeWireString(m_targetNodeName);
    const QByteArray smartTarget = QStringLiteral("{ node.name = \"%1\" }").arg(safeTarget).toUtf8();
    const QByteArray uniqueName = "punchi.sound.dsp." + QUuid::createUuid().toByteArray(QUuid::Id128);

    m_pw->sound = std::make_unique<PunchiSoundStream>();
    prepareSoundDsp(m_targetGains);
    if (!m_pw->sound->connectPair(m_pw->core, uniqueName.constData(), smartTarget.constData())
        || pw_thread_loop_start(m_pw->loop) != 0) {
        stopFilterChain();
        return;
    }

    // A valid, linked sink may remain idle indefinitely before playback.
    m_soundMonitor.start();
    m_usingSoundFilter = true;
    emit preampChanged();
    m_appliedGains = m_targetGains;
    m_active = true;
    emit stateChanged();
#endif
}

void AudioEqualizerControl::setRegistryNames(const QStringList &names)
{
    const bool conflict = std::any_of(names.cbegin(), names.cend(), isExternalEqNodeName);
    if (conflict == m_externalEqDetected) return;
    m_externalEqDetected = conflict;
    updateComputedState();
    reconcileFilterChain();
}

void AudioEqualizerControl::failFilterChain()
{
    m_filterFailed = true;
    stopFilterChain();
    updateComputedState();
}

void AudioEqualizerControl::startFilterChain()
{
#ifdef PUNCHI_HAS_PIPEWIRE
    stopFilterChain();
    if (m_targetNodeName.isEmpty())
        return;

    pw_init(nullptr, nullptr);
    m_pw->loop = pw_thread_loop_new("punchi-eq", nullptr);
    if (!m_pw->loop)
        return;

    pw_properties *ctxProps = pw_properties_new(
        PW_KEY_CONFIG_NAME, "null",
        PW_KEY_CORE_DAEMON, "false",
        nullptr);
    m_pw->context = pw_context_new(pw_thread_loop_get_loop(m_pw->loop), ctxProps, 0);
    if (!m_pw->context) {
        stopFilterChain();
        return;
    }

    pw_context_load_module(m_pw->context, "libpipewire-module-protocol-native", nullptr, nullptr);
    pw_context_load_module(m_pw->context, "libpipewire-module-client-node", nullptr, nullptr);
    pw_context_load_module(m_pw->context, "libpipewire-module-adapter", nullptr, nullptr);

    const double lin = preampLinear(m_preampDb);
    // A second shell instance must never receive our gain or volume writes.
    m_pw->generation = m_generation;
    m_pw->captureName = "punchi.dashboard.eq.input." + QUuid::createUuid().toByteArray(QUuid::Id128);
    QByteArray argsUtf8 = buildFilterChainArgs(m_targetNodeName, m_targetGains, lin).toUtf8();
    argsUtf8.replace("node.name = \"punchi.dashboard.eq.input\"", "node.name = \"" + m_pw->captureName + "\"");
    m_pw->filterModule = pw_context_load_module(
        m_pw->context, "libpipewire-module-filter-chain", argsUtf8.constData(), nullptr);
    if (!m_pw->filterModule) {
        stopFilterChain();
        return;
    }

    m_pw->core = pw_context_connect(m_pw->context, nullptr, 0);
    if (!m_pw->core) {
        stopFilterChain();
        return;
    }

    m_pw->registry = pw_core_get_registry(m_pw->core, PW_VERSION_REGISTRY, 0);
    if (m_pw->registry) {
        static const pw_registry_events kRegistryEvents = {
            PW_VERSION_REGISTRY_EVENTS,
            [](void *data, uint32_t id, uint32_t /*perms*/, const char *type,
               uint32_t /*version*/, const spa_dict *props) {
                auto *self = static_cast<AudioEqualizerControl *>(data);
                if (!type || std::strcmp(type, PW_TYPE_INTERFACE_Node) != 0 || !props)
                    return;
                const char *name = spa_dict_lookup(props, PW_KEY_NODE_NAME);
                if (!name)
                    return;
                auto &pw = *self->m_pw;
                if (pw.captureName != name || pw.eqCaptureNode) return;
                pw.eqCaptureNodeId = id;
                pw.eqCaptureNode = static_cast<pw_node *>(pw_registry_bind(
                    pw.registry, id, PW_TYPE_INTERFACE_Node, PW_VERSION_NODE, 0));
                if (!pw.eqCaptureNode) return;
                static const pw_node_events events = {
                    PW_VERSION_NODE_EVENTS, nullptr,
                    [](void *data, int, uint32_t paramId, uint32_t, uint32_t, const spa_pod *param) {
                        if (paramId != SPA_PARAM_Props || !param) return;
                        const auto *volumes = spa_pod_find_prop(param, nullptr, SPA_PROP_channelVolumes);
                        if (!volumes) return;
                        float values[3] {};
                        if (spa_pod_copy_array(&volumes->value, SPA_TYPE_Float, values, 3) != 2) return;
                        auto *control = static_cast<AudioEqualizerControl *>(data);
                        QMetaObject::invokeMethod(control, [control, epoch = control->m_pw->generation,
                                                           left = values[0], right = values[1]] {
                            if (control->m_generation == epoch) control->observeVolumes(left, right);
                        }, Qt::QueuedConnection);
                    }
                };
                if (pw_node_add_listener(pw.eqCaptureNode, &pw.eqNodeListener, &events, self) < 0)
                    return;
                uint32_t params[] = { SPA_PARAM_Props };
                if (pw_node_subscribe_params(pw.eqCaptureNode, params, 1) < 0) return;
                QMetaObject::invokeMethod(self, [self, epoch = pw.generation] {
                    if (self->m_generation != epoch) return;
                    self->m_bindDeadline.stop();
                    self->applyParamsToPipeWire(self->m_targetGains, preampLinear(self->m_preampDb));
                }, Qt::QueuedConnection);
            },
            [](void *data, uint32_t id) {
                auto *self = static_cast<AudioEqualizerControl *>(data);
                if (id != self->m_pw->eqCaptureNodeId) return;
                QMetaObject::invokeMethod(self, [self, epoch = self->m_pw->generation] {
                    if (self->m_generation == epoch) self->failFilterChain();
                }, Qt::QueuedConnection);
            }
        };
        pw_registry_add_listener(m_pw->registry, &m_pw->registryListener, &kRegistryEvents, this);
    }

    if (pw_thread_loop_start(m_pw->loop) != 0) {
        stopFilterChain();
        return;
    }

    m_bindDeadline.start();
    m_appliedGains = m_targetGains;
    m_active = true;
    emit stateChanged();
#endif
}

void AudioEqualizerControl::stopFilterChain()
{
    m_soundMonitor.stop();
    setReductionDb(0.0);
    ++m_generation;
    m_bindDeadline.stop();
    m_preampDb = computePreampDb(m_targetGains);
    m_requestedVolume = -1;
    m_coalesceTimer.stop();
    m_rampTimer.stop();
#ifdef PUNCHI_HAS_PIPEWIRE
    if (m_pw && m_pw->loop) {
        pw_thread_loop_stop(m_pw->loop);
        if (m_pw->sound) {
            m_pw->sound->disconnect();
            m_pw->sound.reset();
        }
        {
            if (m_pw->eqCaptureNode) {
                pw_proxy_destroy(reinterpret_cast<pw_proxy *>(m_pw->eqCaptureNode));
                m_pw->eqCaptureNode = nullptr;
            }
            m_pw->eqCaptureNodeId = SPA_ID_INVALID;
        }
        if (m_pw->registry) {
            spa_hook_remove(&m_pw->registryListener);
            pw_proxy_destroy(reinterpret_cast<pw_proxy *>(m_pw->registry));
            m_pw->registry = nullptr;
        }
        if (m_pw->core) {
            pw_core_disconnect(m_pw->core);
            m_pw->core = nullptr;
        }
        if (m_pw->context) {
            pw_context_destroy(m_pw->context);
            m_pw->context = nullptr;
            m_pw->filterModule = nullptr;
        }
        pw_thread_loop_destroy(m_pw->loop);
        m_pw->loop = nullptr;
        m_pw->captureName.clear();
    }
#endif
    const bool wasActive = m_active || m_headroomVerified || m_limiterVerified || m_usingSoundFilter;
    m_active = false;
    m_headroomVerified = false;
    m_limiterVerified = false;
    m_usingSoundFilter = false;
    emit preampChanged();
    m_activeSoundMode = QStringLiteral("off");
    if (wasActive)
        emit stateChanged();
}

void AudioEqualizerControl::applyParamsToPipeWire(const std::array<double, BandCount> &gains,
                                                  double preampLin)
{
    if (m_usingSoundFilter) {
        prepareSoundDsp(gains);
        return;
    }
    m_pendingGains = gains;
    if (m_requestedVolume != preampLin) {
        m_requestedVolume = preampLin;
        if (m_headroomVerified) {
            m_headroomVerified = false;
            emit stateChanged();
        }
    }
    writeParams(gains, preampLin, m_headroomVerified);
}

void AudioEqualizerControl::observeVolumes(float left, float right)
{
    if (!m_active || m_requestedVolume < 0) return;
    const bool verified = std::abs(left - m_requestedVolume) < 0.00001
        && std::abs(right - m_requestedVolume) < 0.00001;
    if (verified == m_headroomVerified) return;
    m_headroomVerified = verified;
    emit stateChanged();
    writeParams(m_pendingGains, m_requestedVolume, verified);
}

void AudioEqualizerControl::writeParams(const std::array<double, BandCount> &gains,
                                        double preampLin, bool allowBoost)
{
#ifdef PUNCHI_HAS_PIPEWIRE
    if (!m_pw || !m_pw->loop) return;
    pw_thread_loop_lock(m_pw->loop);
    bool failed = false;
    if (pw_node *node = m_pw->eqCaptureNode) {
        uint8_t buffer[1024];
        spa_pod_builder b = SPA_POD_BUILDER_INIT(buffer, sizeof(buffer));
        spa_pod_frame objFrame {};
        spa_pod_frame paramsFrame {};

        const float vol = static_cast<float>(std::clamp(preampLin, 0.05, 1.0));
        const float volumes[2] = { vol, vol };

        spa_pod_builder_push_object(&b, &objFrame, SPA_TYPE_OBJECT_Props, SPA_PARAM_Props);
        spa_pod_builder_prop(&b, SPA_PROP_channelVolumes, 0);
        spa_pod_builder_array(&b, sizeof(float), SPA_TYPE_Float, 2, volumes);

        spa_pod_builder_prop(&b, SPA_PROP_params, 0);
        spa_pod_builder_push_struct(&b, &paramsFrame);
        for (int i = 0; i < BandCount; ++i) {
            const double g = allowBoost ? clampGainDb(gains[i]) : std::min(0.0, clampGainDb(gains[i]));
            const QByteArray key = QByteArray(kBandNames[i]) + ":Gain";
            spa_pod_builder_string(&b, key.constData());
            spa_pod_builder_float(&b, static_cast<float>(g));
        }
        spa_pod_builder_pop(&b, &paramsFrame);
        spa_pod *pod = static_cast<spa_pod *>(spa_pod_builder_pop(&b, &objFrame));
        failed = !pod || pw_node_set_param(node, SPA_PARAM_Props, 0, pod) < 0;
        if (!failed && !allowBoost)
            failed = pw_node_enum_params(node, 0, SPA_PARAM_Props, 0, 1, nullptr) < 0;
    }
    pw_thread_loop_unlock(m_pw->loop);
    if (failed) failFilterChain();
#else
    Q_UNUSED(gains)
    Q_UNUSED(preampLin)
    Q_UNUSED(allowBoost)
#endif
}
