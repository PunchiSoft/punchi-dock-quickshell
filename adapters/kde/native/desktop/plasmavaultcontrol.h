// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <qqmlintegration.h>

// Async D-Bus client for KDE Plasma Vault (org.kde.kded6, /modules/plasmavault,
// org.kde.plasmavault). Tracks encrypted vaults passively, exposes status and
// delegates unlock/lock/configure/create dialogs to kded6 without touching
// vault secrets or running encryption tools directly.
class PlasmaVaultControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QVariantList vaults READ vaults NOTIFY stateChanged)
    Q_PROPERTY(int vaultCount READ vaultCount NOTIFY stateChanged)
    Q_PROPERTY(int openCount READ openCount NOTIFY stateChanged)
    Q_PROPERTY(bool hasOpenVaults READ hasOpenVaults NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
public:
    enum VaultStatus : quint16 {
        NotInitialized = 0,
        Opened = 1,
        Closed = 2,
        Creating = 3,
        Opening = 4,
        Closing = 5,
        Dismantling = 6,
        Dismantled = 7,
        DeviceMissing = 254,
        Error = 255
    };

    explicit PlasmaVaultControl(QObject *parent = nullptr,
                                const QDBusConnection &bus = QDBusConnection::sessionBus());
    ~PlasmaVaultControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    QVariantList vaults() const { return m_vaults; }
    int vaultCount() const { return static_cast<int>(m_vaults.size()); }
    int openCount() const { return m_openCount; }
    bool hasOpenVaults() const { return m_openCount > 0; }
    QString statusText() const { return m_statusText; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool openVault(const QString &device);
    Q_INVOKABLE bool closeVault(const QString &device);
    Q_INVOKABLE bool forceCloseVault(const QString &device);
    Q_INVOKABLE bool openVaultInFileManager(const QString &device);
    Q_INVOKABLE bool configureVault(const QString &device);
    Q_INVOKABLE bool requestNewVault();
    Q_INVOKABLE bool requestImportVault();
    Q_INVOKABLE bool closeAllVaults();

signals:
    void activeChanged();
    void stateChanged();

private slots:
    void scheduleRefresh();
    void handleVaultAdded(const QDBusMessage &message);
    void handleVaultChanged(const QDBusMessage &message);
    void handleVaultRemoved(const QString &device);
    void handleHasOpenVaultsChanged(bool hasOpen);

private:
    static constexpr int kCallTimeoutMs = 2000;
    static constexpr int kMaxVaults = 64;
    static constexpr int kMaxDeviceLength = 512;

    struct VaultRecord {
        QString name;
        QString device;
        QString mountPoint;
        quint16 status = Closed;
        QString message;
        QStringList activities;
        bool isOfflineOnly = false;
    };

    static bool isValidDevice(const QString &device);
    static bool parseVaultTuple(const QVariant &variant, VaultRecord &out);
    static QString statusKeyFor(quint16 status);
    static QString statusTextFor(quint16 status);

    void connectDaemon();
    void disconnectDaemon();
    void clearState();
    void upsertRecord(const VaultRecord &record);
    void rebuildView();
    bool callDeviceMethod(const QString &method, const QString &device);
    bool callSimpleMethod(const QString &method);

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    QTimer m_refreshTimer;
    bool m_active = false;
    bool m_available = false;
    bool m_daemonConnected = false;
    quint64 m_refreshGeneration = 0;
    QHash<QString, VaultRecord> m_records;
    QStringList m_order;
    QVariantList m_vaults;
    int m_openCount = 0;
    QString m_statusText;
};
