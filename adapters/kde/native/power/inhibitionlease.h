// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

#include <optional>

class QDBusServiceWatcher;

// Manages Punchi-owned dual inhibition leases matching KDE's battery applet:
// 1. org.freedesktop.PowerManagement.Inhibit (sleep / InterruptSession)
// 2. org.freedesktop.ScreenSaver (screen lock / idle)
// Only Punchi-owned cookies are tracked and released; external inhibitors and
// user power/lock settings are never altered.
class InhibitionLease : public QObject
{
    Q_OBJECT
public:
    explicit InhibitionLease(QObject *parent = nullptr);
    ~InhibitionLease() override;

    void setMonitoring(bool monitoring);
    bool available() const;
    bool active() const;
    bool pending() const { return m_pending; }
    QString applicationId() const { return active() ? m_activeApplicationId : QString(); }
    QString lastError() const { return m_lastError; }

    bool setInhibited(bool inhibit, const QString &reason = QString());

signals:
    void stateChanged();
    void operationFinished(bool inhibited, bool success, const QString &error);

private slots:
    void onServiceOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);

private:
    void sendUnInhibit(const QString &service, const QString &path,
        const QString &interface, uint cookie, bool synchronous);
    void releaseHeldSync();
    void cancelInFlightAndRollback(const QString &error);

    QDBusConnection m_bus = QDBusConnection::sessionBus();
    QDBusServiceWatcher *m_powerWatcher = nullptr;
    QDBusServiceWatcher *m_screenWatcher = nullptr;
    bool m_monitoring = false;

    QString m_powerOwner;
    QString m_screenOwner;
    QString m_sleepCookieOwner;
    QString m_screenCookieOwner;
    QString m_activeApplicationId;
    std::optional<uint> m_sleepCookie;
    std::optional<uint> m_screenCookie;

    bool m_pending = false;
    bool m_pendingTarget = false;
    quint64 m_opGeneration = 0;
    QString m_lastError;
};
