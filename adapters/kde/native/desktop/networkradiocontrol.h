// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

// NetworkManager D-Bus boundary for WWAN radio control and Wi-Fi AP Hotspot
// discovery, activation, and deactivation without shelling out or logging secrets.
class NetworkRadioControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QString deviceName READ deviceName WRITE setDeviceName NOTIFY deviceNameChanged)
    Q_PROPERTY(bool wwanHardwareEnabled READ wwanHardwareEnabled NOTIFY wwanChanged)
    Q_PROPERTY(bool wwanEnabled READ wwanEnabled NOTIFY wwanChanged)
    Q_PROPERTY(bool hotspotSupported READ hotspotSupported NOTIFY hotspotChanged)
    Q_PROPERTY(bool hotspotActive READ hotspotActive NOTIFY hotspotChanged)
    Q_PROPERTY(bool hotspotBusy READ hotspotBusy NOTIFY hotspotBusyChanged)
    Q_PROPERTY(bool hotspotHasSavedConnection READ hotspotHasSavedConnection NOTIFY hotspotChanged)
    Q_PROPERTY(QString hotspotSsid READ hotspotSsid NOTIFY hotspotChanged)
    Q_PROPERTY(QString hotspotError READ hotspotError NOTIFY hotspotErrorChanged)

public:
    explicit NetworkRadioControl(QObject *parent = nullptr);
    NetworkRadioControl(const QDBusConnection &bus, QString serviceName, QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);
    QString deviceName() const { return m_deviceName; }
    void setDeviceName(const QString &deviceName);

    bool wwanHardwareEnabled() const { return m_wwanHardwareEnabled; }
    bool wwanEnabled() const { return m_wwanEnabled; }
    bool hotspotSupported() const { return m_hotspotSupported; }
    bool hotspotActive() const { return m_hotspotActive; }
    bool hotspotBusy() const { return m_hotspotBusy; }
    bool hotspotHasSavedConnection() const { return m_hotspotHasSavedConnection; }
    QString hotspotSsid() const { return m_hotspotSsid; }
    QString hotspotError() const { return m_hotspotError; }

    Q_INVOKABLE bool setWwanEnabled(bool enabled);
    Q_INVOKABLE bool startSavedHotspot();
    Q_INVOKABLE bool startHotspot(const QString &ssid, const QString &passphrase);
    Q_INVOKABLE bool stopHotspot();
    Q_INVOKABLE void clearHotspotError();
    Q_INVOKABLE void refresh();

signals:
    void activeChanged();
    void deviceNameChanged();
    void wwanChanged();
    void hotspotChanged();
    void hotspotBusyChanged();
    void hotspotErrorChanged();
    void requestFinished(bool accepted, const QString &errorCode);

private slots:
    void handleNmPropertiesChanged(const QString &interfaceName, const QVariantMap &changedProps,
        const QStringList &invalidatedProps);
    void handleSettingsChanged();

private:
    void connectSignals();
    void disconnectSignals();
    void resetState();
    void finishAction(quint64 generation, bool accepted, const QString &errorCode);
    void setHotspotBusy(bool busy);
    void setHotspotError(const QString &errorCode);
    void queryDeviceCapabilities(quint64 generation);
    void querySavedAndActiveHotspots(quint64 generation, const QStringList &activePaths);

    QDBusConnection m_bus = QDBusConnection::systemBus();
    QString m_service = QStringLiteral("org.freedesktop.NetworkManager");
    bool m_active = false;
    bool m_signalsConnected = false;
    QString m_deviceName;
    QString m_devicePath;
    bool m_wwanHardwareEnabled = false;
    bool m_wwanEnabled = false;
    bool m_hotspotSupported = false;
    bool m_hotspotActive = false;
    bool m_hotspotBusy = false;
    bool m_hotspotHasSavedConnection = false;
    QString m_hotspotSsid;
    QString m_hotspotError;
    QString m_savedHotspotConnectionPath;
    QString m_activeHotspotPath;
    quint64 m_refreshGeneration = 0;
    quint64 m_actionGeneration = 0;
};
