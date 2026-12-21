// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KConfigWatcher>
#include <KSharedConfig>
#include <QDBusConnection>
#include <QDateTime>
#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// Effective Do Not Disturb state of Plasma's notification server plus manual
// persistence through plasmanotifyrc [DoNotDisturb] Until. Plasma keeps owning
// org.freedesktop.Notifications and external app/fullscreen/mirror inhibitors,
// while explicit user toggles write or clear only the manual Until deadline.
class NotificationStateControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool reading READ reading NOTIFY readingChanged)
    Q_PROPERTY(bool valid READ valid NOTIFY validChanged)
    Q_PROPERTY(bool inhibited READ inhibited NOTIFY inhibitedChanged)
    Q_PROPERTY(bool manualActive READ manualActive NOTIFY manualStateChanged)
    Q_PROPERTY(bool manualWritable READ manualWritable NOTIFY manualStateChanged)
    Q_PROPERTY(QString ownerState READ ownerState NOTIFY ownerStateChanged)
    Q_PROPERTY(bool absenceSettled READ absenceSettled NOTIFY absenceSettledChanged)
    Q_PROPERTY(int absenceSettleMs READ absenceSettleMs WRITE setAbsenceSettleMs NOTIFY absenceSettleMsChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)
public:
    explicit NotificationStateControl(QObject *parent = nullptr);
    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool monitoring);
    bool available() const { return m_available; }
    bool reading() const { return m_reading; }
    bool valid() const { return m_valid; }
    bool inhibited() const { return m_inhibited; }
    bool manualActive() const { return m_manualActive; }
    bool manualWritable() const { return m_manualWritable; }
    QString ownerState() const { return m_ownerState; }
    bool absenceSettled() const { return m_absenceSettled; }
    int absenceSettleMs() const { return m_absenceSettleMs; }
    void setAbsenceSettleMs(int ms);
    QString lastError() const { return m_lastError; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setManualEnabled(bool enabled);

signals:
    void monitoringChanged();
    void availableChanged();
    void readingChanged();
    void validChanged();
    void inhibitedChanged();
    void manualStateChanged();
    void ownerStateChanged();
    void absenceSettledChanged();
    void absenceSettleMsChanged();
    void lastErrorChanged();

private slots:
    void onServiceOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);
    void onPropertiesChanged(const QString &interfaceName, const QVariantMap &changed,
        const QStringList &invalidated);
    void onRefreshTimeout();
    void onManualExpiryTimeout();
    void onAbsenceSettleTimeout();

private:
    void setAvailable(bool available);
    void setReading(bool reading);
    void setValid(bool valid);
    void setInhibited(bool inhibited);
    void setOwnerState(const QString &state);
    void setAbsenceSettled(bool settled);
    void setLastError(const QString &error);
    void invalidate(const QString &error);
    void queryOwnerAsync();
    void applyOwner(const QString &newOwner, const QString &emptyError);
    void subscribe();
    void unsubscribe();
    void readState();
    void refreshManual();
    void scheduleManualExpiry(const QDateTime &until);

    QDBusConnection m_bus = QDBusConnection::sessionBus();
    QDBusServiceWatcher *m_watcher = nullptr;
    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_configWatcher;
    QTimer m_refreshTimer;
    QTimer m_expiryTimer;
    QTimer m_absenceTimer;
    QString m_owner;
    QString m_subscribedOwner;
    QString m_ownerState = QStringLiteral("unknown");
    quint64 m_connectionGeneration = 0;
    quint64 m_ownerQueryGeneration = 0;
    quint64 m_readGeneration = 0;
    int m_absenceSettleMs = 2000;
    bool m_monitoring = false;
    bool m_available = false;
    bool m_reading = false;
    bool m_valid = false;
    bool m_inhibited = false;
    bool m_manualActive = false;
    bool m_manualWritable = false;
    bool m_absenceSettled = false;
    bool m_subscribed = false;
    QString m_lastError;
};
