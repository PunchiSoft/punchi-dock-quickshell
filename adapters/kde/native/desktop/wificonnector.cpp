// SPDX-License-Identifier: GPL-3.0-or-later
#include "wificonnector.h"

#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <utility>

namespace {
const QString nmPath = QStringLiteral("/org/freedesktop/NetworkManager");
const QString nmInterface = QStringLiteral("org.freedesktop.NetworkManager");
const int dbusTimeoutMs = 4000;
}

WifiConnector::WifiConnector(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
}

WifiConnector::WifiConnector(const QDBusConnection &bus, QString serviceName, QObject *parent)
    : QObject(parent)
    , m_bus(bus)
    , m_service(std::move(serviceName))
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
}

bool WifiConnector::isValidDeviceName(const QString &deviceName)
{
    if (deviceName.isEmpty() || deviceName.size() > 64) return false;
    for (const QChar ch : deviceName)
        if (ch.isSpace() || ch.isNull()) return false;
    return true;
}

bool WifiConnector::isValidSsid(const QByteArray &ssidBytes)
{
    return !ssidBytes.isEmpty() && ssidBytes.size() <= 32;
}

bool WifiConnector::isValidKeyMgmt(const QString &keyMgmt)
{
    return keyMgmt == QLatin1String("wpa-psk") || keyMgmt == QLatin1String("sae");
}

bool WifiConnector::isValidPassphrase(const QString &passphrase)
{
    for (const QChar ch : passphrase)
        if (ch.isNull()) return false;
    if (passphrase.size() >= 8 && passphrase.size() <= 63) return true;
    if (passphrase.size() == 64) {
        for (const QChar ch : passphrase) {
            const ushort code = ch.unicode();
            const bool hex = (code >= u'0' && code <= u'9')
                || (code >= u'a' && code <= u'f')
                || (code >= u'A' && code <= u'F');
            if (!hex) return false;
        }
        return true;
    }
    return false;
}

QString WifiConnector::classifyDbusError(const QString &errorName)
{
    if (errorName == QLatin1String("org.freedesktop.DBus.Error.ServiceUnknown")
            || errorName == QLatin1String("org.freedesktop.DBus.Error.NameHasNoOwner")
            || errorName == QLatin1String("org.freedesktop.NetworkManager.UnknownDevice")
            || errorName == QLatin1String("org.freedesktop.NetworkManager.DeviceNotFound"))
        return QStringLiteral("unavailable");
    if (errorName == QLatin1String("org.freedesktop.DBus.Error.AccessDenied")
            || errorName == QLatin1String("org.freedesktop.NetworkManager.PermissionDenied")
            || errorName == QLatin1String("org.freedesktop.NetworkManager.InvalidSecrets")
            || errorName == QLatin1String("org.freedesktop.NetworkManager.NoSecrets"))
        return QStringLiteral("auth");
    return QStringLiteral("rejected");
}

void WifiConnector::setBusy(bool busy)
{
    if (m_busy == busy) return;
    m_busy = busy;
    emit busyChanged();
}

void WifiConnector::setLastError(const QString &errorCode)
{
    if (m_lastError == errorCode) return;
    m_lastError = errorCode;
    emit lastErrorChanged();
}

void WifiConnector::finish(quint64 generation, bool accepted, const QString &errorCode)
{
    if (generation != m_generation) return;
    setBusy(false);
    setLastError(accepted ? QString() : errorCode);
    emit requestFinished(accepted, accepted ? QString() : errorCode);
}

void WifiConnector::cancel()
{
    ++m_generation;
    setBusy(false);
}

bool WifiConnector::connectWithPassphrase(const QString &deviceName, const QString &ssid,
    const QString &keyMgmt, const QString &passphrase, bool autoConnect)
{
    if (m_busy) return false;
    const QByteArray ssidBytes = ssid.toUtf8();
    if (!isValidDeviceName(deviceName) || !isValidSsid(ssidBytes) || !isValidKeyMgmt(keyMgmt)) {
        setLastError(QStringLiteral("rejected"));
        emit requestFinished(false, QStringLiteral("rejected"));
        return false;
    }
    if (!isValidPassphrase(passphrase)) {
        setLastError(QStringLiteral("auth"));
        emit requestFinished(false, QStringLiteral("auth"));
        return false;
    }
    if (!m_bus.isConnected()) {
        setLastError(QStringLiteral("unavailable"));
        emit requestFinished(false, QStringLiteral("unavailable"));
        return false;
    }

    const quint64 generation = ++m_generation;
    setLastError(QString());
    setBusy(true);

    QString secretCopy(passphrase);

    QDBusMessage lookup = QDBusMessage::createMethodCall(
        m_service, nmPath, nmInterface, QStringLiteral("GetDeviceByIpIface"));
    lookup.setAutoStartService(false);
    lookup << deviceName;
    auto *lookupCall = new QDBusPendingCallWatcher(m_bus.asyncCall(lookup, dbusTimeoutMs), this);
    connect(lookupCall, &QDBusPendingCallWatcher::finished, this,
        [this, generation, ssid, ssidBytes, keyMgmt, autoConnect, secretCopy = std::move(secretCopy)](
            QDBusPendingCallWatcher *reply) mutable {
            auto scrubSecret = [&secretCopy]() {
                secretCopy.fill(u'\0');
                secretCopy.clear();
            };
            const QDBusPendingReply<QDBusObjectPath> deviceReply = *reply;
            reply->deleteLater();
            if (generation != m_generation) {
                scrubSecret();
                return;
            }
            if (deviceReply.isError() || deviceReply.value().path().isEmpty()) {
                scrubSecret();
                const QString code = deviceReply.isError()
                    ? classifyDbusError(deviceReply.error().name())
                    : QStringLiteral("unavailable");
                finish(generation, false, code);
                return;
            }

            NMConnectionSettingsMap settings;
            QVariantMap connection;
            connection.insert(QStringLiteral("type"), QStringLiteral("802-11-wireless"));
            connection.insert(QStringLiteral("id"), ssid);
            connection.insert(QStringLiteral("autoconnect"), autoConnect);
            QVariantMap wireless;
            wireless.insert(QStringLiteral("ssid"), ssidBytes);
            wireless.insert(QStringLiteral("mode"), QStringLiteral("infrastructure"));
            QVariantMap security;
            security.insert(QStringLiteral("key-mgmt"), keyMgmt);
            security.insert(QStringLiteral("psk"), secretCopy);
            settings.insert(QStringLiteral("connection"), connection);
            settings.insert(QStringLiteral("802-11-wireless"), wireless);
            settings.insert(QStringLiteral("802-11-wireless-security"), security);
            scrubSecret();

            QDBusMessage activate = QDBusMessage::createMethodCall(
                m_service, nmPath, nmInterface, QStringLiteral("AddAndActivateConnection"));
            activate.setAutoStartService(false);
            activate << QVariant::fromValue(settings)
                     << QVariant::fromValue(deviceReply.value())
                     << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")));
            auto *activateCall = new QDBusPendingCallWatcher(
                m_bus.asyncCall(activate, dbusTimeoutMs), this);
            connect(activateCall, &QDBusPendingCallWatcher::finished, this,
                [this, generation](QDBusPendingCallWatcher *actReply) {
                    const QDBusPendingReply<QDBusObjectPath, QDBusObjectPath> result = *actReply;
                    actReply->deleteLater();
                    if (generation != m_generation) return;
                    if (result.isError()) {
                        finish(generation, false, classifyDbusError(result.error().name()));
                        return;
                    }
                    finish(generation, true, QString());
                });
        });
    return true;
}
