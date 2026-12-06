// SPDX-License-Identifier: GPL-3.0-or-later
#include "distributioninfo.h"
#include <KOSRelease>
#include <QByteArray>
#include <QCoreApplication>
#include <QFile>
#include <QStandardPaths>
#include <QSysInfo>
#include <cmath>

namespace {
QString detectDesktopToken()
{
    const QString desktop = qEnvironmentVariable("XDG_SESSION_DESKTOP").trimmed();
    if (!desktop.isEmpty())
        return desktop;
    return qEnvironmentVariable("XDG_CURRENT_DESKTOP").trimmed();
}

bool isKdeDesktop(const QString &desktop)
{
    const QString lower = desktop.toLower();
    return lower.contains(QLatin1String("kde")) || lower.contains(QLatin1String("plasma"));
}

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

QString detectPlasmaVersion(const QString &desktop)
{
    if (!isKdeDesktop(desktop))
        return {};

    const QStringList candidates = {
        QStringLiteral("wayland-sessions/plasma.desktop"),
        QStringLiteral("xsessions/plasmax11.desktop"),
        QStringLiteral("xsessions/plasma.desktop"),
    };
    for (const QString &rel : candidates) {
        const QStringList paths = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, rel);
        for (const QString &path : paths) {
            QFile file(path);
            if (!file.open(QIODevice::ReadOnly))
                continue;
            const QString parsed = DistributionInfo::parseDesktopEntryVersion(QString::fromUtf8(file.read(8192)));
            if (!parsed.isEmpty())
                return parsed;
        }
    }

    const QString envVer = qEnvironmentVariable("KDE_SESSION_VERSION").trimmed();
    if (!envVer.isEmpty())
        return envVer;
    return {};
}

QString shortQtVersion(const QString &fullVersion)
{
    const QString trimmed = fullVersion.trimmed();
    if (trimmed.isEmpty())
        return {};
    const QStringList parts = trimmed.split(QLatin1Char('.'));
    if (parts.size() >= 2)
        return QStringLiteral("%1.%2").arg(parts.at(0), parts.at(1));
    return trimmed;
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

QString DistributionInfo::parseDesktopEntryVersion(const QString &contents)
{
    const QStringList lines = contents.split(QLatin1Char('\n'));
    for (const QString &line : lines) {
        const QString trimmed = line.trimmed();
        constexpr auto key = "X-KDE-PluginInfo-Version=";
        if (trimmed.startsWith(QLatin1String(key))) {
            const QString val = trimmed.mid(static_cast<int>(std::char_traits<char>::length(key))).trimmed();
            if (!val.isEmpty())
                return val;
        }
    }
    return {};
}

QString DistributionInfo::normalizeSessionProtocol(const QString &sessionType, const QString &platformName)
{
    const QString candidate = !sessionType.trimmed().isEmpty()
        ? sessionType.trimmed().toLower()
        : platformName.trimmed().toLower();
    if (candidate == QLatin1String("wayland") || candidate == QLatin1String("wayland-egl"))
        return QStringLiteral("Wayland");
    if (candidate == QLatin1String("x11") || candidate == QLatin1String("xcb"))
        return QStringLiteral("X11");
    if (candidate.isEmpty())
        return {};
    return candidate.left(1).toUpper() + candidate.mid(1);
}

QString DistributionInfo::formatSessionSummary(const QString &desktop, const QString &plasmaVersion,
                                               const QString &protocol)
{
    QString dePart;
    if (isKdeDesktop(desktop)) {
        dePart = plasmaVersion.trimmed().isEmpty()
            ? QStringLiteral("KDE Plasma")
            : QStringLiteral("KDE Plasma %1").arg(plasmaVersion.trimmed());
    } else if (!desktop.trimmed().isEmpty()) {
        dePart = desktop.trimmed();
    }
    const QString proto = protocol.trimmed();
    if (!dePart.isEmpty() && !proto.isEmpty())
        return QStringLiteral("%1 · %2").arg(dePart, proto);
    return !dePart.isEmpty() ? dePart : proto;
}

QString DistributionInfo::formatCompositorLabel(const QString &desktop, const QString &qtVersion)
{
    const QString qtShort = shortQtVersion(qtVersion);
    const QString qtPart = qtShort.isEmpty() ? QString() : QStringLiteral("Qt %1").arg(qtShort);
    if (isKdeDesktop(desktop)) {
        return qtPart.isEmpty() ? QStringLiteral("KWin") : QStringLiteral("KWin · %1").arg(qtPart);
    }
    const QString compositor = desktop.trimmed();
    if (!compositor.isEmpty() && !qtPart.isEmpty())
        return QStringLiteral("%1 · %2").arg(compositor, qtPart);
    return !compositor.isEmpty() ? compositor : qtPart;
}

DistributionInfo::DistributionInfo(QObject *parent)
    : QObject(parent)
{
    const KOSRelease release;
    const QString pretty = release.prettyName().trimmed();
    m_name = pretty.isEmpty() ? release.name().trimmed() : pretty;
    m_logo = release.logo().trimmed();
    const QString desktop = detectDesktopToken();
    m_sessionName = detectSessionLabel();
    m_plasmaVersion = detectPlasmaVersion(desktop);
    m_sessionProtocol = normalizeSessionProtocol(qEnvironmentVariable("XDG_SESSION_TYPE"));
    m_sessionSummary = formatSessionSummary(desktop, m_plasmaVersion, m_sessionProtocol);
    m_kernelVersion = QSysInfo::kernelVersion().trimmed();
    m_hostName = QSysInfo::machineHostName().trimmed();
    m_compositorLabel = formatCompositorLabel(desktop, QString::fromLatin1(qVersion()));
    const QString appVer = QCoreApplication::applicationVersion().trimmed();
    m_shellLabel = appVer.isEmpty()
        ? QStringLiteral("Quickshell")
        : QStringLiteral("Quickshell %1").arg(appVer);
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
