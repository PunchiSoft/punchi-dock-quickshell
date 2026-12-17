// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <qqmlintegration.h>

// Async D-Bus client for KDE Connect (org.kde.kdeconnect, /modules/kdeconnect).
// Discovers paired devices, tracks reachability and battery state, and invokes
// Ping, Find My Phone, and SFTP browsing natively without shell calls.
class KdeConnectControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY stateChanged)
    Q_PROPERTY(int deviceCount READ deviceCount NOTIFY stateChanged)
    Q_PROPERTY(int reachableCount READ reachableCount NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
public:
    explicit KdeConnectControl(QObject *parent = nullptr,
                               const QDBusConnection &bus = QDBusConnection::sessionBus());
    ~KdeConnectControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    QVariantList devices() const { return m_devices; }
    int deviceCount() const { return static_cast<int>(m_devices.size()); }
    int reachableCount() const { return m_reachableCount; }
    QString statusText() const { return m_statusText; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool pingDevice(const QString &deviceId);
    Q_INVOKABLE bool ringDevice(const QString &deviceId);
    Q_INVOKABLE bool browseDevice(const QString &deviceId);

signals:
    void activeChanged();
    void stateChanged();

private slots:
    void scheduleRefresh();

private:
    static constexpr int kCallTimeoutMs = 2000;
    static constexpr int kMaxDevices = 32;

    struct DeviceRecord {
        QString id;
        QString name;
        QString type;
        QString iconName;
        bool paired = false;
        bool reachable = false;
        int batteryCharge = -1;
        bool batteryCharging = false;
        bool canPing = false;
        bool canRing = false;
        bool canBrowse = false;
        bool hasBatteryPlugin = false;
        bool batterySignalConnected = false;
        QObject *batteryRelay = nullptr;
    };

    static bool isValidDeviceId(const QString &id);
    static QString devicePath(const QString &id);
    static QString iconForType(const QString &type, const QString &statusIcon);

    void connectDaemon();
    void disconnectDaemon();
    void disconnectBatterySignals();
    void clearState();
    void fetchDevice(const QString &id, quint64 generation);
    void fetchDevicePlugins(const QString &id, quint64 generation);
    void fetchDeviceBattery(const QString &id, quint64 generation);
    void connectBatterySignal(DeviceRecord &record);
    void rebuildView();

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    QTimer m_refreshTimer;
    bool m_active = false;
    bool m_available = false;
    bool m_daemonConnected = false;
    quint64 m_refreshGeneration = 0;
    QHash<QString, DeviceRecord> m_records;
    QStringList m_order;
    QVariantList m_devices;
    int m_reachableCount = 0;
    QString m_statusText;
};
