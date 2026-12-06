// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QMap>
#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

using NMConnectionSettingsMap = QMap<QString, QVariantMap>;
Q_DECLARE_METATYPE(NMConnectionSettingsMap)

// NetworkManager D-Bus boundary for joining unsaved PSK/SAE Wi-Fi networks
// without passing or storing passphrases through shell tools or logs.
class WifiConnector : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit WifiConnector(QObject *parent = nullptr);
    WifiConnector(const QDBusConnection &bus, QString serviceName, QObject *parent = nullptr);

    bool busy() const { return m_busy; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE bool connectWithPassphrase(const QString &deviceName, const QString &ssid,
        const QString &keyMgmt, const QString &passphrase, bool autoConnect = true);
    Q_INVOKABLE void cancel();

    static bool isValidDeviceName(const QString &deviceName);
    static bool isValidSsid(const QByteArray &ssidBytes);
    static bool isValidKeyMgmt(const QString &keyMgmt);
    static bool isValidPassphrase(const QString &passphrase);
    static QString classifyDbusError(const QString &errorName);

signals:
    void busyChanged();
    void lastErrorChanged();
    void requestFinished(bool accepted, const QString &errorCode);

private:
    void finish(quint64 generation, bool accepted, const QString &errorCode);
    void setBusy(bool busy);
    void setLastError(const QString &errorCode);

    QDBusConnection m_bus = QDBusConnection::systemBus();
    QString m_service = QStringLiteral("org.freedesktop.NetworkManager");
    quint64 m_generation = 0;
    bool m_busy = false;
    QString m_lastError;
};
