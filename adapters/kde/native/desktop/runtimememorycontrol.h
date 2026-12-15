// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Coalesces glibc heap trimming after surfaces unload and become idle.
class RuntimeMemoryControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool pending READ pending NOTIFY pendingChanged)
    Q_PROPERTY(bool busy READ busy WRITE setBusy NOTIFY busyChanged)
    Q_PROPERTY(int trimCount READ trimCount NOTIFY trimCountChanged)
    Q_PROPERTY(qint64 lastRssBytes READ lastRssBytes NOTIFY trimmed)

public:
    explicit RuntimeMemoryControl(QObject *parent = nullptr);

    bool pending() const { return m_pending; }
    bool busy() const { return m_busy; }
    void setBusy(bool busy);
    int trimCount() const { return m_trimCount; }
    qint64 lastRssBytes() const { return m_lastRssBytes; }

    Q_INVOKABLE void scheduleTrim(int delayMs = 2500);
    Q_INVOKABLE void cancelTrim();
    Q_INVOKABLE bool trimNow();
    Q_INVOKABLE qint64 currentRssBytes() const;

signals:
    void pendingChanged();
    void busyChanged();
    void trimCountChanged();
    void trimmed();

private:
    QTimer m_timer;
    bool m_pending = false;
    bool m_busy = false;
    int m_trimCount = 0;
    qint64 m_lastRssBytes = 0;
};
