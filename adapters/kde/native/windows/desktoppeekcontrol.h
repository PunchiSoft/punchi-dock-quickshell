// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <qqmlintegration.h>

class DesktopPeekControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool showingDesktop READ showingDesktop NOTIFY stateChanged)
    Q_PROPERTY(bool pending READ pending NOTIFY stateChanged)

public:
    explicit DesktopPeekControl(QObject *parent = nullptr,
                                const QDBusConnection &bus = QDBusConnection::sessionBus());

    bool available() const { return m_available; }
    bool showingDesktop() const { return m_showingDesktop; }
    bool pending() const { return m_pending; }

    Q_INVOKABLE bool toggle();

signals:
    void stateChanged();

private slots:
    void observe(bool showing);

private:
    void readState();
    void update(bool available, bool showing, bool pending);

    QDBusConnection m_bus;
    quint64 m_revision = 0;
    bool m_available = false;
    bool m_showingDesktop = false;
    bool m_pending = false;
};
