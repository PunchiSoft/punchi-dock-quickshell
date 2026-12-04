// SPDX-License-Identifier: GPL-3.0-or-later
#include "audiomixer.h"
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQmlProperty>
#include <QJSValue>
#include <QMetaEnum>
#include <QMetaMethod>
#include <QVariant>
#include <QAbstractProxyModel>
#include <cmath>

namespace {
constexpr auto uri = "org.kde.plasma.private.volume";
bool modelContains(QAbstractItemModel *model, QObject *target)
{
    if (!model || !target) return false;
    const int role = model->roleNames().key(QByteArrayLiteral("PulseObject"), -1);
    if (role < 0) return false;
    for (int row = 0; row < model->rowCount(); ++row)
        if (model->data(model->index(row, 0), role).value<QObject *>() == target) return true;
    return false;
}
}
void AudioMixer::componentComplete() { m_complete = true; if (m_active) load(); }
void AudioMixer::setActive(bool active)
{
    if (m_active == active) return;
    m_active = active;
    if (m_complete) { if (active) load(); else clear(); }
    emit stateChanged();
}
QObject *AudioMixer::create(const QString &type)
{
    auto *engine = qmlEngine(this);
    if (!engine) return nullptr;
    QQmlComponent component(engine);
    component.loadFromModule(QLatin1String(uri), type, QQmlComponent::PreferSynchronous);
    if (!component.isReady()) return nullptr;
    QObject *object = component.create();
    if (object) { object->setParent(this); QQmlEngine::setObjectOwnership(object, QQmlEngine::CppOwnership); m_owned.append(object); }
    return object;
}
void AudioMixer::load()
{
    clear();
    auto model = [this](const QString &type, bool device) -> QAbstractItemModel * {
        auto *source = qobject_cast<QAbstractItemModel *>(create(type));
        auto *filtered = qobject_cast<QAbstractProxyModel *>(create(QStringLiteral("PulseObjectFilterModel")));
        if (!source || !filtered) return nullptr;
        filtered->setSourceModel(source);
        if (device) {
            filtered->setProperty("filterOutInactiveDevices", true);
            filtered->setProperty("filterVirtualDevices", true);
        } else {
            QVariantMap filter{{QStringLiteral("role"), QStringLiteral("VirtualStream")},
                {QStringLiteral("value"), false}};
            filtered->setProperty("filters", QVariantList{filter});
        }
        return filtered;
    };
    m_outputs = model(QStringLiteral("SinkModel"), true);
    m_inputs = model(QStringLiteral("SourceModel"), true);
    m_playback = model(QStringLiteral("SinkInputModel"), false);
    m_recording = model(QStringLiteral("SourceOutputModel"), false);
    m_cards = create(QStringLiteral("CardModel"));
    m_menu = create(QStringLiteral("ListItemMenu"));
    auto *engine = qmlEngine(this);
    if (engine && m_outputs) {
        const int typeId = qmlTypeId(uri, 0, 1, "PulseAudio");
        if (typeId >= 0) {
            const auto constants = engine->singletonInstance<QJSValue>(typeId);
            m_normalVolume = constants.property(QStringLiteral("NormalVolume")).toNumber();
            m_maximumVolume = constants.property(QStringLiteral("MaximalVolume")).toNumber();
        }
    }
    m_available = m_outputs && m_inputs && m_playback && m_recording
        && std::isfinite(m_normalVolume) && m_normalVolume > 0
        && std::isfinite(m_maximumVolume) && m_maximumVolume >= m_normalVolume;
    m_lastError = m_available ? QString() : QStringLiteral("native-audio-model-unavailable");
    if (!m_available) {
        const auto error = m_lastError;
        clear();
        m_lastError = error;
    } else {
        attachInputsModel(m_inputs);
        attachMicTest(create(QStringLiteral("MicrophoneTest")));
    }
    emit stateChanged();
    emit micTestChanged();
}
void AudioMixer::clear()
{
    teardownMicTest();
    for (const auto &connection : std::as_const(m_micTestConnections)) QObject::disconnect(connection);
    m_micTestConnections.clear();
    for (const auto &connection : std::as_const(m_inputsConnections)) QObject::disconnect(connection);
    m_inputsConnections.clear();
    m_micTest.clear();
    m_micTestTarget.clear();
    m_micTestError.clear();
    m_available = false;
    // Native menus and test helpers are disposed before their source models.
    for (auto it = m_owned.crbegin(); it != m_owned.crend(); ++it) delete *it;
    m_owned.clear();
    m_normalVolume = 0;
    m_maximumVolume = 0;
    m_lastError.clear();
    emit micTestChanged();
}
void AudioMixer::attachInputsModel(QAbstractItemModel *inputs)
{
    for (const auto &connection : std::as_const(m_inputsConnections)) QObject::disconnect(connection);
    m_inputsConnections.clear();
    if (!inputs) return;
    auto checkTarget = [this]() {
        if (m_micTestTarget && !modelContains(m_inputs, m_micTestTarget)) clearMicTest();
    };
    m_inputsConnections.append(connect(inputs, &QAbstractItemModel::rowsRemoved, this, checkTarget));
    m_inputsConnections.append(connect(inputs, &QAbstractItemModel::modelReset, this, checkTarget));
    m_inputsConnections.append(connect(inputs, &QObject::destroyed, this, [this]() { clearMicTest(); }));
}
void AudioMixer::attachMicTest(QObject *micTest)
{
    for (const auto &connection : std::as_const(m_micTestConnections)) QObject::disconnect(connection);
    m_micTestConnections.clear();
    m_micTest = micTest;
    if (!micTest) return;
    const QMetaObject *meta = micTest->metaObject();
    const char *notifySignals[] = {
        "volumeLevelChanged()", "sourceChanged()", "hasRecordingChanged()",
        "recordingChanged()", "playingChanged()", "recordingFinished()", "playbackFinished()"
    };
    for (const char *signature : notifySignals) {
        if (meta->indexOfSignal(signature) < 0) continue;
        const QByteArray normalized = QByteArray("2") + signature;
        m_micTestConnections.append(connect(micTest, normalized.constData(), this, SIGNAL(micTestChanged())));
    }
    if (meta->indexOfSignal("showErrorMessage(QString)") >= 0) {
        m_micTestConnections.append(connect(micTest, SIGNAL(showErrorMessage(QString)),
            this, SLOT(onMicTestError(QString))));
    }
}
void AudioMixer::onMicTestError(const QString &message)
{
    m_micTestError = message;
    emit micTestChanged();
}
bool AudioMixer::micTestRecording() const { return m_micTest && m_micTest->property("recording").toBool(); }
bool AudioMixer::micTestPlaying() const { return m_micTest && m_micTest->property("playing").toBool(); }
bool AudioMixer::micTestHasRecording() const { return m_micTest && m_micTest->property("hasRecording").toBool(); }
double AudioMixer::micTestLevel() const
{
    if (!m_micTest) return 0.0;
    const double level = m_micTest->property("volumeLevel").toDouble();
    return std::isfinite(level) ? qBound(0.0, level, 1.0) : 0.0;
}
bool AudioMixer::invokeMicMethod(const char *signature) const
{
    if (!m_micTest) return false;
    const QMetaObject *meta = m_micTest->metaObject();
    const int idx = meta->indexOfMethod(signature);
    if (idx < 0) return false;
    return meta->method(idx).invoke(m_micTest);
}
bool AudioMixer::setMicSource(QObject *target) const
{
    if (!m_micTest) return false;
    const QVariant value = QVariant::fromValue(target);
    if (m_micTest->setProperty("source", value)) return true;
    if (auto *engine = qmlEngine(this)) {
        return QQmlProperty::write(m_micTest, QStringLiteral("source"), value, engine);
    }
    return false;
}
void AudioMixer::teardownMicTest()
{
    if (!m_micTest) return;
    invokeMicMethod("stopRecording()");
    invokeMicMethod("stopPlaying()");
    invokeMicMethod("clearRecording()");
    invokeMicMethod("cleanupStreams()");
    setMicSource(nullptr);
}
bool AudioMixer::startMicTest(QObject *target)
{
    if (!m_active || !m_available || !m_micTest || !target || !modelContains(m_inputs, target)) return false;
    if (m_micTestTarget == target && micTestRecording()) return true;
    if (m_micTestTarget && m_micTestTarget != target) teardownMicTest();
    else if (micTestPlaying()) invokeMicMethod("stopPlaying()");
    if (!setMicSource(target)) {
        m_micTestError = QStringLiteral("native-mic-source-unavailable");
        emit micTestChanged();
        return false;
    }
    m_micTestTarget = target;
    m_micTestError.clear();
    if (!invokeMicMethod("startRecording()")) {
        teardownMicTest();
        m_micTestTarget.clear();
        m_micTestError = QStringLiteral("native-mic-test-unavailable");
        emit micTestChanged();
        return false;
    }
    emit micTestChanged();
    return true;
}
bool AudioMixer::stopMicTest()
{
    if (!m_active || !m_available || !m_micTest) return false;
    const bool stopped = invokeMicMethod("stopRecording()");
    emit micTestChanged();
    return stopped;
}
bool AudioMixer::playMicTest()
{
    if (!m_active || !m_available || !m_micTest || !m_micTestTarget
        || !modelContains(m_inputs, m_micTestTarget) || !micTestHasRecording() || micTestRecording()) {
        return false;
    }
    m_micTestError.clear();
    const bool started = invokeMicMethod("playRecording()");
    emit micTestChanged();
    return started;
}
bool AudioMixer::stopMicTestPlayback()
{
    if (!m_active || !m_available || !m_micTest) return false;
    const bool stopped = invokeMicMethod("stopPlaying()");
    emit micTestChanged();
    return stopped;
}
bool AudioMixer::clearMicTest()
{
    if (!m_micTest && !m_micTestTarget && m_micTestError.isEmpty()) return true;
    teardownMicTest();
    m_micTestTarget.clear();
    m_micTestError.clear();
    emit micTestChanged();
    return true;
}
bool AudioMixer::contains(QObject *target, bool devicesOnly) const
{
    if (!m_active || !m_available || !target) return false;
    const QList<QAbstractItemModel *> models = devicesOnly
        ? QList<QAbstractItemModel *>{m_outputs, m_inputs}
        : QList<QAbstractItemModel *>{m_outputs, m_inputs, m_playback, m_recording};
    for (auto *model : models)
        if (modelContains(model,target)) return true;
    return false;
}
bool AudioMixer::setVolume(QObject *target, double volume)
{
    return contains(target) && std::isfinite(volume) && volume >= 0 && volume <= m_maximumVolume
        && target->setProperty("volume", qRound(volume));
}
bool AudioMixer::setMuted(QObject *target, bool muted)
{
    return contains(target) && target->setProperty("muted", muted);
}
bool AudioMixer::setDefault(QObject *target)
{
    return contains(target, true) && target->setProperty("default", true);
}
bool AudioMixer::openOptions(QObject *target, int kind, QObject *anchor)
{
    if (!m_active || !m_available || !anchor || !m_menu || !m_cards || kind < 0 || kind > 3
        || m_menu->property("visible").toBool()) return false;
    QAbstractItemModel *models[] = {m_outputs, m_inputs, m_playback, m_recording};
    if (!modelContains(models[kind],target)) return false;
    const char *names[] = {"Sink", "Source", "SinkInput", "SourceOutput"};
    const QMetaEnum types = m_menu->metaObject()->enumerator(m_menu->metaObject()->indexOfEnumerator("ItemType"));
    const int itemType = types.keyToValue(names[kind]);
    if (itemType < 0) return false;
    QObject *routing = kind == 0 || kind == 2 ? m_outputs.data() : m_inputs.data();
    const bool configured = m_menu->setProperty("pulseObject", QVariant::fromValue(target))
        && m_menu->setProperty("itemType", itemType)
        && m_menu->setProperty("sourceModel", QVariant::fromValue(routing))
        && m_menu->setProperty("cardModel", QVariant::fromValue(m_cards.data()))
        && m_menu->setProperty("visualParent", QVariant::fromValue(anchor));
    if (!configured) {
        m_lastError = QStringLiteral("native-audio-menu-property-unavailable");
        emit stateChanged();
        return false;
    }
    return m_menu->property("hasContent").toBool() && QMetaObject::invokeMethod(m_menu, "openRelative");
}
