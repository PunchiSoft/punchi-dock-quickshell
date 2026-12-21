// SPDX-License-Identifier: GPL-3.0-or-later
#include "notificationstatecontrol.h"

#include <KConfigGroup>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QVariant>
#include <algorithm>

namespace {
const QString kService = QStringLiteral("org.freedesktop.Notifications");
const QString kPath = QStringLiteral("/org/freedesktop/Notifications");
const QString kInterface = QStringLiteral("org.freedesktop.Notifications");
const QString kProperties = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kDbusService = QStringLiteral("org.freedesktop.DBus");
const QString kDbusPath = QStringLiteral("/org/freedesktop/DBus");
const QString kDbusInterface = QStringLiteral("org.freedesktop.DBus");
const QString kConfigFile = QStringLiteral("plasmanotifyrc");
const QString kDndGroup = QStringLiteral("DoNotDisturb");
const char kUntilKey[] = "Until";
constexpr qint64 kMaxExpiryTimerMs = 3600000;
constexpr int kMaxAbsenceSettleMs = 60000;

QVariant unwrap(QVariant value)
{
    if (value.metaType().id() == qMetaTypeId<QDBusVariant>())
        value = value.value<QDBusVariant>().variant();
    return value;
}
}

NotificationStateControl::NotificationStateControl(QObject *parent) : QObject(parent),
    m_config(KSharedConfig::openConfig(kConfigFile))
{
    m_refreshTimer.setSingleShot(true);
    m_refreshTimer.setInterval(50);
    connect(&m_refreshTimer, &QTimer::timeout, this,
        &NotificationStateControl::onRefreshTimeout);

    m_expiryTimer.setSingleShot(true);
    connect(&m_expiryTimer, &QTimer::timeout, this,
        &NotificationStateControl::onManualExpiryTimeout);

    m_absenceTimer.setSingleShot(true);
    connect(&m_absenceTimer, &QTimer::timeout, this,
        &NotificationStateControl::onAbsenceSettleTimeout);

    m_configWatcher = KConfigWatcher::create(m_config);
    connect(m_configWatcher.data(), &KConfigWatcher::configChanged, this,
        [this](const KConfigGroup &group, const QByteArrayList &keys) {
            if (group.name() == kDndGroup && (keys.isEmpty() || keys.contains(kUntilKey)))
                refreshManual();
        });
    refreshManual();
}

void NotificationStateControl::setAbsenceSettleMs(int ms)
{
    const int clamped = std::clamp(ms, 0, kMaxAbsenceSettleMs);
    if (m_absenceSettleMs == clamped) return;
    m_absenceSettleMs = clamped;
    emit absenceSettleMsChanged();
}

void NotificationStateControl::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring) return;
    m_monitoring = monitoring;
    emit monitoringChanged();
    ++m_connectionGeneration;
    ++m_ownerQueryGeneration;
    if (monitoring) {
        if (m_watcher == nullptr) {
            m_watcher = new QDBusServiceWatcher(kService, m_bus,
                QDBusServiceWatcher::WatchForOwnerChange, this);
            connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged,
                this, &NotificationStateControl::onServiceOwnerChanged);
        }
        refreshManual();
        if (!m_bus.isConnected()) {
            m_absenceTimer.stop();
            setAbsenceSettled(false);
            setAvailable(false);
            setOwnerState(QStringLiteral("bus-error"));
            invalidate(QStringLiteral("bus-unavailable"));
            return;
        }
        queryOwnerAsync();
    } else {
        m_refreshTimer.stop();
        m_expiryTimer.stop();
        m_absenceTimer.stop();
        unsubscribe();
        m_owner.clear();
        setAbsenceSettled(false);
        setOwnerState(QStringLiteral("unknown"));
        setAvailable(false);
        invalidate(QStringLiteral("disabled"));
    }
}

void NotificationStateControl::setAvailable(bool available)
{
    if (m_available == available) return;
    m_available = available;
    emit availableChanged();
}

void NotificationStateControl::setReading(bool reading)
{
    if (m_reading == reading) return;
    m_reading = reading;
    emit readingChanged();
}

void NotificationStateControl::setValid(bool valid)
{
    if (m_valid == valid) return;
    m_valid = valid;
    emit validChanged();
}

void NotificationStateControl::setInhibited(bool inhibited)
{
    if (m_inhibited == inhibited) return;
    m_inhibited = inhibited;
    emit inhibitedChanged();
}

void NotificationStateControl::setOwnerState(const QString &state)
{
    if (m_ownerState == state) return;
    m_ownerState = state;
    emit ownerStateChanged();
}

void NotificationStateControl::setAbsenceSettled(bool settled)
{
    if (m_absenceSettled == settled) return;
    m_absenceSettled = settled;
    emit absenceSettledChanged();
}

void NotificationStateControl::setLastError(const QString &error)
{
    if (m_lastError == error) return;
    m_lastError = error;
    emit lastErrorChanged();
}

void NotificationStateControl::invalidate(const QString &error)
{
    ++m_readGeneration;
    setReading(false);
    setValid(false);
    setInhibited(false);
    setLastError(error);
}

void NotificationStateControl::queryOwnerAsync()
{
    if (!m_monitoring || !m_bus.isConnected()) return;
    const quint64 connGeneration = m_connectionGeneration;
    const quint64 queryGeneration = ++m_ownerQueryGeneration;
    setOwnerState(QStringLiteral("checking"));
    QDBusMessage message = QDBusMessage::createMethodCall(kDbusService, kDbusPath,
        kDbusInterface, QStringLiteral("GetNameOwner"));
    message << kService;
    message.setAutoStartService(false);
    auto *watcher = new QDBusPendingCallWatcher(
        m_bus.asyncCall(message, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, connGeneration, queryGeneration](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || connGeneration != m_connectionGeneration
                || queryGeneration != m_ownerQueryGeneration)
                return;
            if (call->isError()) {
                if (call->error().name() == QStringLiteral("org.freedesktop.DBus.Error.NameHasNoOwner")) {
                    applyOwner(QString(), QStringLiteral("no-service"));
                    return;
                }
                m_absenceTimer.stop();
                unsubscribe();
                m_owner.clear();
                setAbsenceSettled(false);
                setAvailable(false);
                setOwnerState(QStringLiteral("bus-error"));
                invalidate(QStringLiteral("bus-error"));
                return;
            }
            const QString owner = call->reply().arguments().isEmpty()
                ? QString() : call->reply().arguments().first().toString();
            applyOwner(owner, QStringLiteral("no-service"));
        });
}

void NotificationStateControl::applyOwner(const QString &newOwner, const QString &emptyError)
{
    if (newOwner.isEmpty()) {
        const bool alreadyAbsent = (m_ownerState == QStringLiteral("absent"));
        unsubscribe();
        m_owner.clear();
        setAvailable(false);
        setOwnerState(QStringLiteral("absent"));
        invalidate(emptyError);
        // Keep one single-shot settling deadline per continuous absence episode.
        if (!alreadyAbsent) {
            setAbsenceSettled(false);
            m_absenceTimer.start(m_absenceSettleMs);
        }
        return;
    }
    m_absenceTimer.stop();
    setAbsenceSettled(false);
    unsubscribe();
    m_owner = newOwner;
    setOwnerState(QStringLiteral("present"));
    setAvailable(true);
    subscribe();
    invalidate(QStringLiteral("owner-changed"));
    readState();
}

void NotificationStateControl::subscribe()
{
    if (m_subscribed || m_owner.isEmpty() || !m_monitoring) return;
    m_subscribedOwner = m_owner;
    m_subscribed = m_bus.connect(m_subscribedOwner, kPath, kProperties,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
    if (!m_subscribed) m_subscribedOwner.clear();
}

void NotificationStateControl::unsubscribe()
{
    if (!m_subscribed) return;
    m_bus.disconnect(m_subscribedOwner, kPath, kProperties,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
    m_subscribedOwner.clear();
    m_subscribed = false;
}

void NotificationStateControl::readState()
{
    if (!m_monitoring || m_owner.isEmpty()) return;
    const quint64 connGeneration = m_connectionGeneration;
    const quint64 generation = ++m_readGeneration;
    const QString owner = m_owner;
    QDBusMessage message = QDBusMessage::createMethodCall(owner, kPath,
        kProperties, QStringLiteral("Get"));
    message << kInterface << QStringLiteral("Inhibited");
    message.setAutoStartService(false);
    setReading(true);
    auto *watcher = new QDBusPendingCallWatcher(
        m_bus.asyncCall(message, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, connGeneration, generation, owner](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || connGeneration != m_connectionGeneration
                || generation != m_readGeneration || owner != m_owner)
                return;
            setReading(false);
            if (call->isError()) {
                setValid(false);
                setInhibited(false);
                setLastError(call->error().name().endsWith(
                    QStringLiteral("UnknownProperty"))
                    ? QStringLiteral("unknown-property") : QStringLiteral("read-failed"));
                return;
            }
            if (call->reply().arguments().isEmpty()) {
                setValid(false);
                setInhibited(false);
                setLastError(QStringLiteral("empty-reply"));
                return;
            }
            const QVariant value = unwrap(call->reply().arguments().first());
            if (value.metaType().id() != QMetaType::Bool) {
                setValid(false);
                setInhibited(false);
                setLastError(QStringLiteral("invalid-type"));
                return;
            }
            setInhibited(value.toBool());
            setValid(true);
            setLastError(QString());
        });
}

void NotificationStateControl::refresh()
{
    refreshManual();
    if (!m_monitoring) return;
    if (m_owner.isEmpty()) {
        if (!m_bus.isConnected()) {
            setOwnerState(QStringLiteral("bus-error"));
            invalidate(QStringLiteral("bus-unavailable"));
        } else if (m_ownerState == QStringLiteral("bus-error")
            || m_ownerState == QStringLiteral("unknown")) {
            queryOwnerAsync();
        }
        return;
    }
    m_refreshTimer.start();
}

void NotificationStateControl::onRefreshTimeout()
{
    readState();
}

void NotificationStateControl::onManualExpiryTimeout()
{
    refreshManual();
}

void NotificationStateControl::onAbsenceSettleTimeout()
{
    if (!m_monitoring || m_ownerState != QStringLiteral("absent") || !m_owner.isEmpty())
        return;
    setAbsenceSettled(true);
}

void NotificationStateControl::refreshManual()
{
    if (!m_config) return;
    m_config->reparseConfiguration();
    const KConfigGroup group(m_config, kDndGroup);
    const QDateTime until = group.readEntry(QString::fromLatin1(kUntilKey), QDateTime());
    const QDateTime now = QDateTime::currentDateTime();
    const bool active = until.isValid() && until > now;
    const bool writable = group.accessMode() == KConfigBase::ReadWrite
        && !group.isEntryImmutable(kUntilKey);
    const bool changed = (m_manualActive != active) || (m_manualWritable != writable);
    m_manualActive = active;
    m_manualWritable = writable;
    scheduleManualExpiry(active ? until : QDateTime());
    if (changed) emit manualStateChanged();
}

void NotificationStateControl::scheduleManualExpiry(const QDateTime &until)
{
    m_expiryTimer.stop();
    if (!until.isValid()) return;
    const qint64 remainingMs = QDateTime::currentDateTime().msecsTo(until);
    if (remainingMs <= 0) return;
    m_expiryTimer.start(static_cast<int>(std::min(remainingMs + 100, kMaxExpiryTimerMs)));
}

bool NotificationStateControl::setManualEnabled(bool enabled)
{
    if (!m_config) return false;
    m_config->reparseConfiguration();
    KConfigGroup group(m_config, kDndGroup);
    if (group.accessMode() != KConfigBase::ReadWrite || group.isEntryImmutable(kUntilKey)) {
        refreshManual();
        return false;
    }
    if (enabled) {
        const QDateTime currentUntil = group.readEntry(QString::fromLatin1(kUntilKey), QDateTime());
        if (currentUntil.isValid() && currentUntil > QDateTime::currentDateTime()) {
            refreshManual();
            return true;
        }
        group.writeEntry(kUntilKey, QDateTime::currentDateTime().addYears(1), KConfig::Notify);
    } else {
        if (group.hasDefault(kUntilKey))
            group.revertToDefault(kUntilKey, KConfig::Notify);
        else
            group.deleteEntry(kUntilKey, KConfig::Notify);
    }
    const bool saved = group.sync();
    refreshManual();
    refresh();
    return saved;
}

void NotificationStateControl::onPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    Q_UNUSED(interfaceName)
    Q_UNUSED(changed)
    Q_UNUSED(invalidated)
    if (!m_monitoring || !m_subscribed) return;
    refresh();
}

void NotificationStateControl::onServiceOwnerChanged(const QString &service,
    const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(service)
    Q_UNUSED(oldOwner)
    if (!m_monitoring) return;
    ++m_ownerQueryGeneration;
    applyOwner(newOwner, newOwner.isEmpty() ? QStringLiteral("no-service") : QStringLiteral("owner-changed"));
}
