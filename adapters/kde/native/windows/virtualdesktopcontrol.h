// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <qqmlintegration.h>

// Read/write boundary for KWin's org.kde.KWin.VirtualDesktopManager D-Bus
// object. Tracks virtual desktop entries (a(iss)), current desktop id, and
// grid rows without displacing KWin ownership or Punchi's visibility filters.
class VirtualDesktopControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QVariantList desktops READ desktops NOTIFY stateChanged)
    Q_PROPERTY(QString currentDesktopId READ currentDesktopId NOTIFY stateChanged)
    Q_PROPERTY(int desktopRows READ desktopRows NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
public:
    explicit VirtualDesktopControl(QObject *parent = nullptr,
                                   const QDBusConnection &bus = QDBusConnection::sessionBus());

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    QVariantList desktops() const { return m_desktops; }
    QString currentDesktopId() const { return m_currentDesktopId; }
    int desktopRows() const { return m_desktopRows; }
    bool busy() const { return m_busy; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool switchDesktop(const QString &id);
    Q_INVOKABLE bool createDesktop(const QString &name = QString());
    Q_INVOKABLE bool removeDesktop(const QString &id);
    Q_INVOKABLE bool renameDesktop(const QString &id, const QString &name);

signals:
    void activeChanged();
    void stateChanged();
    void busyChanged();

private slots:
    void onCurrentChanged(const QString &id);
    void onDesktopCreated(const QString &id, const QVariant &entry);
    void onDesktopRemoved(const QString &id);
    void onDesktopDataChanged(const QString &id, const QVariant &entry);
    void onRowsChanged(uint rows);

private:
    void connectWatcher();
    void setBusy(bool busy);
    bool hasDesktopId(const QString &id) const;

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    bool m_active = false;
    bool m_available = false;
    bool m_signalsConnected = false;
    bool m_busy = false;
    QVariantList m_desktops;
    QString m_currentDesktopId;
    int m_desktopRows = 1;
    QString m_lastError;
};
