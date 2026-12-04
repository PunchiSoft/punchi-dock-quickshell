// SPDX-License-Identifier: GPL-3.0-or-later
#include "nightlightcontrol.h"
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusServiceWatcher>

namespace {
const QString kService = QStringLiteral("org.kde.KWin");
const QString kPath = QStringLiteral("/org/kde/KWin/NightLight");
const QString kInterface = QStringLiteral("org.kde.KWin.NightLight");
const QString kPropsInterface = QStringLiteral("org.freedesktop.DBus.Properties");
}

NightLightControl::NightLightControl(QObject *parent)
    : QObject(parent)
    , m_bus(QDBusConnection::sessionBus())
{
}

NightLightControl::~NightLightControl()
{
    releaseOwnedCookie();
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
                m_available = false;
                m_enabled = false;
                m_running = false;
                m_inhibited = false;
                emit stateChanged();
            });
        }
        m_bus.connect(kService, kPath, kPropsInterface, QStringLiteral("PropertiesChanged"),
            this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
        refresh();
    } else {
        m_bus.disconnect(kService, kPath, kPropsInterface, QStringLiteral("PropertiesChanged"),
            this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
        releaseOwnedCookie();
    }
}

void NightLightControl::refresh()
{
    if (!m_monitoring)
        return;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kPropsInterface, QStringLiteral("GetAll"));
    call << kInterface;
    QDBusReply<QVariantMap> reply = m_bus.call(call);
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
    m_currentTemperature = props.value(QStringLiteral("currentTemperature"), 6500).toInt();
    m_targetTemperature = props.value(QStringLiteral("targetTemperature"), 6500).toInt();
    emit stateChanged();
}

void NightLightControl::onPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    Q_UNUSED(invalidated)
    if (interfaceName != kInterface)
        return;
    if (changed.contains(QStringLiteral("available")))
        m_available = changed.value(QStringLiteral("available")).toBool();
    if (changed.contains(QStringLiteral("enabled")))
        m_enabled = changed.value(QStringLiteral("enabled")).toBool();
    if (changed.contains(QStringLiteral("running")))
        m_running = changed.value(QStringLiteral("running")).toBool();
    if (changed.contains(QStringLiteral("inhibited")))
        m_inhibited = changed.value(QStringLiteral("inhibited")).toBool();
    if (changed.contains(QStringLiteral("currentTemperature")))
        m_currentTemperature = changed.value(QStringLiteral("currentTemperature")).toInt();
    if (changed.contains(QStringLiteral("targetTemperature")))
        m_targetTemperature = changed.value(QStringLiteral("targetTemperature")).toInt();
    emit stateChanged();
}

bool NightLightControl::setInhibited(bool inhibit)
{
    if (!m_available)
        return false;
    if (inhibit) {
        if (m_hasOwnedCookie)
            return true;
        QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("inhibit"));
        QDBusReply<quint32> reply = m_bus.call(call);
        if (!reply.isValid())
            return false;
        m_ownedCookie = reply.value();
        m_hasOwnedCookie = true;
        refresh();
        return true;
    }
    if (!m_hasOwnedCookie)
        return false;
    releaseOwnedCookie();
    refresh();
    return true;
}

void NightLightControl::releaseOwnedCookie()
{
    if (!m_hasOwnedCookie)
        return;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("uninhibit"));
    call << m_ownedCookie;
    m_bus.call(call);
    m_hasOwnedCookie = false;
    m_ownedCookie = 0;
}
