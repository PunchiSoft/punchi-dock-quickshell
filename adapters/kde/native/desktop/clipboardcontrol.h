// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QDBusConnection>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// A client of the running Klipper service; never owns or reads its history.
class ClipboardControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY stateChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
public:
    explicit ClipboardControl(QObject *parent = nullptr);
    bool active() const { return m_active; }
    bool available() const { return m_available; }
    QString lastError() const { return m_lastError; }
    void setActive(bool active);
    Q_INVOKABLE bool open();
signals:
    void stateChanged();
private:
    void refresh();
    QDBusConnection m_bus = QDBusConnection::sessionBus();
    quint64 m_generation = 0;
    bool m_active = false;
    bool m_available = false;
    bool m_pending = false;
    QString m_lastError;
};
