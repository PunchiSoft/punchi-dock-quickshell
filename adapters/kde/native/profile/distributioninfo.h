// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QString>
#include <qqmlintegration.h>

// Distribution identity and bounded host session metadata for the panel/menu.
// Reads KOSRelease, session metadata, QSysInfo, and /proc/uptime on demand.
class DistributionInfo : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString logo READ logo CONSTANT)
    Q_PROPERTY(QString sessionName READ sessionName CONSTANT)
    Q_PROPERTY(QString plasmaVersion READ plasmaVersion CONSTANT)
    Q_PROPERTY(QString sessionProtocol READ sessionProtocol CONSTANT)
    Q_PROPERTY(QString sessionSummary READ sessionSummary CONSTANT)
    Q_PROPERTY(QString kernelVersion READ kernelVersion CONSTANT)
    Q_PROPERTY(QString hostName READ hostName CONSTANT)
    Q_PROPERTY(QString compositorLabel READ compositorLabel CONSTANT)
    Q_PROPERTY(QString shellLabel READ shellLabel CONSTANT)
    Q_PROPERTY(QString uptimeText READ uptimeText NOTIFY uptimeTextChanged)
public:
    explicit DistributionInfo(QObject *parent = nullptr);
    QString name() const { return m_name; }
    QString logo() const { return m_logo; }
    QString sessionName() const { return m_sessionName; }
    QString plasmaVersion() const { return m_plasmaVersion; }
    QString sessionProtocol() const { return m_sessionProtocol; }
    QString sessionSummary() const { return m_sessionSummary; }
    QString kernelVersion() const { return m_kernelVersion; }
    QString hostName() const { return m_hostName; }
    QString compositorLabel() const { return m_compositorLabel; }
    QString shellLabel() const { return m_shellLabel; }
    QString uptimeText() const { return m_uptimeText; }
    Q_INVOKABLE void refreshUptime();

    static QString formatUptimeSeconds(double seconds);
    static QString parseDesktopEntryVersion(const QString &contents);
    static QString normalizeSessionProtocol(const QString &sessionType, const QString &platformName = QString());
    static QString formatSessionSummary(const QString &desktop, const QString &plasmaVersion,
                                        const QString &protocol);
    static QString formatCompositorLabel(const QString &desktop, const QString &qtVersion);

signals:
    void uptimeTextChanged();

private:
    QString m_name;
    QString m_logo;
    QString m_sessionName;
    QString m_plasmaVersion;
    QString m_sessionProtocol;
    QString m_sessionSummary;
    QString m_kernelVersion;
    QString m_hostName;
    QString m_compositorLabel;
    QString m_shellLabel;
    QString m_uptimeText;
};
