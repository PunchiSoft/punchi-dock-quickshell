// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Invokes a user-configured activation shortcut for Plasma's Notifications applet.
class NotificationHistoryLauncher : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit NotificationHistoryLauncher(QObject *parent = nullptr);

    bool available() const { return !m_action.isEmpty(); }
    Q_INVOKABLE bool open();

signals:
    void availableChanged();

private:
    void refresh();
    void setAction(const QString &action);

    QDBusConnection m_bus = QDBusConnection::sessionBus();
    QFileSystemWatcher m_files;
    QTimer m_refresh;
    QString m_action;
    quint64 m_generation = 0;
};
