// SPDX-License-Identifier: GPL-3.0-or-later
#include "nightlightcontrol.h"
#include <KConfigGroup>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QtMath>

namespace {
const QString kService = QStringLiteral("org.kde.KWin");
const QString kPath = QStringLiteral("/org/kde/KWin/NightLight");
const QString kInterface = QStringLiteral("org.kde.KWin.NightLight");
const QString kPropsInterface = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kKWinPath = QStringLiteral("/KWin");
const QString kKWinInterface = QStringLiteral("org.kde.KWin");
const QString kConfigGroup = QStringLiteral("NightColor");
constexpr int kConstantMode = 0;
constexpr int kDarkLightMode = 1;
constexpr int kMinimumTemperature = 1000;
constexpr int kMaximumTemperature = 6500;
constexpr int kDefaultTemperature = 4500;
constexpr int kTemperatureStep = 100;
}

NightLightControl::NightLightControl(QObject *parent)
    : QObject(parent)
    , m_bus(QDBusConnection::sessionBus())
    , m_config(KSharedConfig::openConfig(QStringLiteral("kwinrc")))
{
    readConfiguration();
}

NightLightControl::~NightLightControl()
{
    stopPreview();
    releaseOwnedCookie();
}

int NightLightControl::strengthForTemperature(int temperature)
{
    const int bounded = qBound(kMinimumTemperature, temperature, kMaximumTemperature);
    return qRound((kMaximumTemperature - bounded) * 100.0
        / (kMaximumTemperature - kMinimumTemperature));
}

int NightLightControl::temperatureForStrength(int strength)
{
    const int bounded = qBound(0, strength, 100);
    const qreal unrounded = kMaximumTemperature
        - bounded * (kMaximumTemperature - kMinimumTemperature) / 100.0;
    const int stepped = qRound(unrounded / kTemperatureStep) * kTemperatureStep;
    return qBound(kMinimumTemperature, stepped, kMaximumTemperature);
}

void NightLightControl::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring)
        return;
    m_monitoring = monitoring;
    emit monitoringChanged();
    if (m_monitoring) {
        if (!m_watcher) {
            m_watcher = new QDBusServiceWatcher(kService, m_bus,
                QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
                this);
            connect(m_watcher, &QDBusServiceWatcher::serviceRegistered, this, &NightLightControl::refresh);
            connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this]() {
                ++m_refreshGeneration;
                m_available = false;
                m_enabled = false;
                m_running = false;
                m_inhibited = false;
                m_previewActive = false;
                m_hasOwnedCookie = false;
                m_ownedCookie = 0;
                emit stateChanged();
            });
        }
        if (!m_configWatcher) {
            m_configWatcher = KConfigWatcher::create(m_config);
            connect(m_configWatcher.data(), &KConfigWatcher::configChanged, this,
                [this](const KConfigGroup &group, const QByteArrayList &keys) {
                    if (group.name() == kConfigGroup
                        && (keys.isEmpty() || keys.contains(QByteArrayLiteral("NightTemperature"))
                            || keys.contains(QByteArrayLiteral("Mode")))) {
                        readConfiguration();
                    }
                });
        }
        m_bus.connect(kService, kPath, kPropsInterface, QStringLiteral("PropertiesChanged"),
            this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
        readConfiguration();
        refresh();
    } else {
        ++m_refreshGeneration;
        m_bus.disconnect(kService, kPath, kPropsInterface, QStringLiteral("PropertiesChanged"),
            this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
        stopPreview();
        releaseOwnedCookie();
    }
}

void NightLightControl::readConfiguration()
{
    if (!m_config)
        return;
    m_config->reparseConfiguration();
    const KConfigGroup group(m_config, kConfigGroup);
    const int updatedStrength = strengthForTemperature(
        group.readEntry("NightTemperature", kDefaultTemperature));
    const int updatedMode = qBound(kConstantMode, group.readEntry("Mode", kConstantMode), kDarkLightMode);
    if (m_strength != updatedStrength || m_mode != updatedMode) {
        m_strength = updatedStrength;
        m_mode = updatedMode;
        emit stateChanged();
    }
}

void NightLightControl::refresh()
{
    if (!m_monitoring || !m_bus.isConnected())
        return;
    readConfiguration();
    const quint64 generation = ++m_refreshGeneration;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kPropsInterface, QStringLiteral("GetAll"));
    call.setAutoStartService(false);
    call << kInterface;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, 1500), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *finished) {
            finished->deleteLater();
            if (generation != m_refreshGeneration || !m_monitoring)
                return;
            QDBusPendingReply<QVariantMap> reply = *finished;
            if (!reply.isValid()) {
                m_available = false;
                emit stateChanged();
                return;
            }
            const QVariantMap props = reply.value();
            m_available = props.value(QStringLiteral("available"), false).toBool();
            m_enabled = props.value(QStringLiteral("enabled"), false).toBool();
            m_running = props.value(QStringLiteral("running"), false).toBool();
            m_inhibited = props.value(QStringLiteral("inhibited"), false).toBool();
            m_currentTemperature = qBound(kMinimumTemperature,
                props.value(QStringLiteral("currentTemperature"), kMaximumTemperature).toInt(),
                kMaximumTemperature);
            m_targetTemperature = qBound(kMinimumTemperature,
                props.value(QStringLiteral("targetTemperature"), kMaximumTemperature).toInt(),
                kMaximumTemperature);
            if (props.contains(QStringLiteral("mode")))
                m_mode = qBound(kConstantMode, props.value(QStringLiteral("mode")).toInt(), kDarkLightMode);
            emit stateChanged();
        });
}

void NightLightControl::onPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    if (interfaceName != kInterface)
        return;
    readConfiguration();
    if (!invalidated.isEmpty()) {
        refresh();
        return;
    }
    if (changed.contains(QStringLiteral("available")))
        m_available = changed.value(QStringLiteral("available")).toBool();
    if (changed.contains(QStringLiteral("enabled")))
        m_enabled = changed.value(QStringLiteral("enabled")).toBool();
    if (changed.contains(QStringLiteral("running")))
        m_running = changed.value(QStringLiteral("running")).toBool();
    if (changed.contains(QStringLiteral("inhibited")))
        m_inhibited = changed.value(QStringLiteral("inhibited")).toBool();
    if (changed.contains(QStringLiteral("currentTemperature")))
        m_currentTemperature = qBound(kMinimumTemperature,
            changed.value(QStringLiteral("currentTemperature")).toInt(),
            kMaximumTemperature);
    if (changed.contains(QStringLiteral("targetTemperature")))
        m_targetTemperature = qBound(kMinimumTemperature,
            changed.value(QStringLiteral("targetTemperature")).toInt(),
            kMaximumTemperature);
    if (changed.contains(QStringLiteral("mode")))
        m_mode = qBound(kConstantMode, changed.value(QStringLiteral("mode")).toInt(), kDarkLightMode);
    emit stateChanged();
}

bool NightLightControl::setEnabled(bool enabled)
{
    if (!m_available || m_busy || !m_config)
        return false;
    KConfigGroup group(m_config, kConfigGroup);
    const bool needsDefaultMode = enabled && !group.hasKey("Mode");
    if (group.isEntryImmutable("Active") || (needsDefaultMode && group.isEntryImmutable("Mode")))
        return false;
    if (enabled) {
        if (needsDefaultMode)
            group.writeEntry("Mode", kConstantMode, KConfig::Notify);
        group.writeEntry("Active", true, KConfig::Notify);
    } else {
        stopPreview();
        releaseOwnedCookie();
        group.writeEntry("Active", false, KConfig::Notify);
    }
    if (!group.sync())
        return false;
    m_enabled = enabled;
    if (!enabled) {
        m_running = false;
        m_inhibited = false;
    }
    readConfiguration();
    emit stateChanged();
    requestKWinReconfigure();
    return true;
}

bool NightLightControl::setMode(int mode)
{
    if ((mode != kConstantMode && mode != kDarkLightMode) || !m_available || m_busy || !m_config)
        return false;
    KConfigGroup group(m_config, kConfigGroup);
    if (group.isEntryImmutable("Mode"))
        return false;
    group.writeEntry("Mode", mode, KConfig::Notify);
    if (!group.sync())
        return false;
    m_mode = mode;
    if (m_hasOwnedCookie)
        releaseOwnedCookie();
    emit stateChanged();
    requestKWinReconfigure();
    return true;
}

bool NightLightControl::setInhibited(bool inhibit)
{
    if (!m_available || !m_bus.isConnected())
        return false;
    if (inhibit) {
        if (m_hasOwnedCookie || m_inhibitPending)
            return true;
        m_inhibitPending = true;
        QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("inhibit"));
        call.setAutoStartService(false);
        auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, 1500), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this,
            [this](QDBusPendingCallWatcher *finished) {
                finished->deleteLater();
                m_inhibitPending = false;
                QDBusPendingReply<quint32> reply = *finished;
                if (!reply.isValid())
                    return;
                if (!m_monitoring) {
                    QDBusMessage release = QDBusMessage::createMethodCall(
                        kService, kPath, kInterface, QStringLiteral("uninhibit"));
                    release.setAutoStartService(false);
                    release << reply.value();
                    m_bus.send(release);
                    return;
                }
                m_ownedCookie = reply.value();
                m_hasOwnedCookie = true;
                refresh();
            });
        return true;
    }
    if (!m_hasOwnedCookie)
        return false;
    releaseOwnedCookie();
    refresh();
    return true;
}

bool NightLightControl::previewStrength(int strength)
{
    if (!m_available || !m_enabled || m_inhibited)
        return false;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("preview"));
    call << static_cast<quint32>(temperatureForStrength(strength));
    const bool sent = m_bus.send(call);
    if (sent)
        m_previewActive = true;
    return sent;
}

bool NightLightControl::setStrength(int strength)
{
    if (!m_available || !m_enabled || m_busy || !m_config)
        return false;
    const int temperature = temperatureForStrength(strength);
    KConfigGroup group(m_config, kConfigGroup);
    if (group.isEntryImmutable("NightTemperature"))
        return false;
    group.writeEntry("NightTemperature", temperature, KConfig::Notify);
    if (!group.sync())
        return false;
    const int updatedStrength = strengthForTemperature(temperature);
    if (m_strength != updatedStrength) {
        m_strength = updatedStrength;
        emit stateChanged();
    }
    requestKWinReconfigure();
    return true;
}

void NightLightControl::stopPreview()
{
    if (!m_previewActive)
        return;
    m_previewActive = false;
    if (!m_available || !m_bus.isConnected())
        return;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("stopPreview"));
    m_bus.send(call);
}

void NightLightControl::requestKWinReconfigure()
{
    if (!m_bus.isConnected())
        return;
    setBusy(true);
    QDBusMessage call = QDBusMessage::createMethodCall(
        kService, kKWinPath, kKWinInterface, QStringLiteral("reconfigure"));
    call.setAutoStartService(false);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, 2000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this](QDBusPendingCallWatcher *finishedWatcher) {
            finishedWatcher->deleteLater();
            setBusy(false);
            refresh();
        });
}

void NightLightControl::releaseOwnedCookie()
{
    if (!m_hasOwnedCookie)
        return;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("uninhibit"));
    call.setAutoStartService(false);
    call << m_ownedCookie;
    m_bus.send(call);
    m_hasOwnedCookie = false;
    m_ownedCookie = 0;
}

void NightLightControl::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    emit stateChanged();
}
