// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QString>
#include <qqmlintegration.h>

// Distribution identity and bounded host session metadata for the panel/menu.
// Reads KOSRelease once at startup and reads /proc/uptime on demand.
class DistributionInfo : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString logo READ logo CONSTANT)
    Q_PROPERTY(QString sessionName READ sessionName CONSTANT)
    Q_PROPERTY(QString uptimeText READ uptimeText NOTIFY uptimeTextChanged)
public:
    explicit DistributionInfo(QObject *parent = nullptr);
    QString name() const { return m_name; }
    QString logo() const { return m_logo; }
    QString sessionName() const { return m_sessionName; }
    QString uptimeText() const { return m_uptimeText; }
    Q_INVOKABLE void refreshUptime();

    static QString formatUptimeSeconds(double seconds);

signals:
    void uptimeTextChanged();

private:
    QString m_name;
    QString m_logo;
    QString m_sessionName;
    QString m_uptimeText;
};
