// SPDX-License-Identifier: GPL-3.0-or-later
#include "distributioninfo.h"
#include <KOSRelease>
#include <QByteArray>
#include <QFile>
#include <cmath>

namespace {
QString detectSessionLabel()
{
    const QString desktop = qEnvironmentVariable("XDG_SESSION_DESKTOP").trimmed();
    const QString sessionType = qEnvironmentVariable("XDG_SESSION_TYPE").trimmed();
    if (!desktop.isEmpty() && !sessionType.isEmpty())
        return QStringLiteral("%1 · %2").arg(desktop, sessionType);
    if (!desktop.isEmpty())
        return desktop;
    const QString current = qEnvironmentVariable("XDG_CURRENT_DESKTOP").trimmed();
    if (!current.isEmpty() && !sessionType.isEmpty())
        return QStringLiteral("%1 · %2").arg(current, sessionType);
    return current.isEmpty() ? sessionType : current;
}

QString readProcUptime()
{
    QFile file(QStringLiteral("/proc/uptime"));
    if (!file.open(QIODevice::ReadOnly))
        return {};
    const QByteArray raw = file.read(128).trimmed();
    const int space = raw.indexOf(' ');
    const QByteArray token = space > 0 ? raw.left(space) : raw;
    bool ok = false;
    const double seconds = token.toDouble(&ok);
    if (!ok || !std::isfinite(seconds) || seconds < 0.0)
        return {};
    return DistributionInfo::formatUptimeSeconds(seconds);
}
}

QString DistributionInfo::formatUptimeSeconds(double seconds)
{
    if (!std::isfinite(seconds) || seconds < 0.0)
        return {};
    const qint64 totalMinutes = static_cast<qint64>(std::floor(seconds / 60.0));
    const qint64 days = totalMinutes / (24 * 60);
    const qint64 hours = (totalMinutes % (24 * 60)) / 60;
    const qint64 minutes = totalMinutes % 60;
    if (days > 0)
        return QStringLiteral("up %1d %2h").arg(days).arg(hours);
    if (hours > 0)
        return QStringLiteral("up %1h %2m").arg(hours).arg(minutes);
    return QStringLiteral("up %1m").arg(minutes);
}

DistributionInfo::DistributionInfo(QObject *parent)
    : QObject(parent)
{
    const KOSRelease release;
    const QString pretty = release.prettyName().trimmed();
    m_name = pretty.isEmpty() ? release.name().trimmed() : pretty;
    m_logo = release.logo().trimmed();
    m_sessionName = detectSessionLabel();
    m_uptimeText = readProcUptime();
}

void DistributionInfo::refreshUptime()
{
    const QString next = readProcUptime();
    if (next == m_uptimeText)
        return;
    m_uptimeText = next;
    emit uptimeTextChanged();
}
