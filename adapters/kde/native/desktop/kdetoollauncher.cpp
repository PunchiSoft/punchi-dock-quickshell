// SPDX-License-Identifier: GPL-3.0-or-later
#include "kdetoollauncher.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>

namespace {
const QStringList kSettingsModules = {
    QStringLiteral("kcm_networkmanagement"),
    QStringLiteral("kcm_bluetooth"),
    QStringLiteral("kcm_pulseaudio"),
    QStringLiteral("kcm_device_automounter"),
    QStringLiteral("kcm_solid_actions"),
    QStringLiteral("kcm_notifications"),
    QStringLiteral("kcm_powerdevilprofilesconfig"),
    QStringLiteral("kcm_energyinfo"),
    QStringLiteral("kcm_clock"),
    QStringLiteral("kcm_regionandlang"),
    QStringLiteral("kcm_kscreen"),
    QStringLiteral("kcm_nightlight"),
    QStringLiteral("kcm_lookandfeel"),
    QStringLiteral("kcm_about-distro"),
    QStringLiteral("kcm_kwin_virtualdesktops"),
    QStringLiteral("kcm_kwintabbox"),
    QStringLiteral("kcm_keyboard"),
};
}

KdeToolLauncher::KdeToolLauncher(QObject *parent) : QObject(parent) {}

QStringList KdeToolLauncher::supportedSettingsModules()
{
    return kSettingsModules;
}

bool KdeToolLauncher::settingsModuleSupported(const QString &moduleId) const
{
    // Empty identifiers and anything outside the allowlist are refused; no
    // caller string ever becomes a command or a shell fragment.
    return kSettingsModules.contains(moduleId);
}

bool KdeToolLauncher::settingsModuleAvailable(const QString &moduleId) const
{
    if (!settingsModuleSupported(moduleId))
        return false;
    const QString tool = moduleId == QStringLiteral("kcm_energyinfo")
        ? QStringLiteral("kinfocenter")
        : QStringLiteral("kcmshell6");
    return !QStandardPaths::findExecutable(tool).isEmpty();
}

bool KdeToolLauncher::startDetachedProgram(const QString &program, const QStringList &arguments)
{
    if (program.isEmpty()) return false;
    return QProcess::startDetached(program, arguments);
}

bool KdeToolLauncher::startDetachedExecutable(const QString &name, const QStringList &arguments)
{
    const QString executable = QStandardPaths::findExecutable(name);
    if (executable.isEmpty()) return false;
    return startDetachedProgram(executable, arguments);
}

bool KdeToolLauncher::launchKRunner()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()
            && bus.interface()->isServiceRegistered(QStringLiteral("org.kde.krunner"))) {
        QDBusMessage message = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.krunner"), QStringLiteral("/App"),
            QStringLiteral("org.kde.krunner.App"), QStringLiteral("display"));
        // The call is asynchronous: one request per gesture, no blocking of the
        // shell, and the provider owns activation and placement.
        if (bus.send(message)) return true;
    }
    return startDetachedExecutable(QStringLiteral("krunner"), {});
}

bool KdeToolLauncher::launchBluetoothWizard()
{
    return startDetachedExecutable(QStringLiteral("bluedevil-wizard"), {});
}

bool KdeToolLauncher::kdeConnectAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("kdeconnect-app")).isEmpty()
        || !QStandardPaths::findExecutable(QStringLiteral("kdeconnect-settings")).isEmpty();
}

bool KdeToolLauncher::launchKdeConnect()
{
    if (startDetachedExecutable(QStringLiteral("kdeconnect-app"), {}))
        return true;
    return startDetachedExecutable(QStringLiteral("kdeconnect-settings"), {});
}

bool KdeToolLauncher::screenCaptureAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("spectacle")).isEmpty();
}

bool KdeToolLauncher::launchScreenCapture(bool recording)
{
    // Invoke the specific action when Spectacle is already running. A second
    // CLI invocation otherwise follows Spectacle's Print Screen preference.
    QDBusConnection bus = QDBusConnection::sessionBus();
    const QString service = QStringLiteral("org.kde.Spectacle");
    if (bus.isConnected() && bus.interface()->isServiceRegistered(service)) {
        QDBusMessage request = QDBusMessage::createMethodCall(service, QStringLiteral("/"), service,
            recording ? QStringLiteral("RecordRegion") : QStringLiteral("RectangularRegion"));
        request << -1; // Use Spectacle's pointer preference.
        if (bus.send(request)) return true;
    }

    const QStringList arguments = recording
        ? QStringList{QStringLiteral("--record"), QStringLiteral("region")}
        : QStringList{QStringLiteral("--region")};
    return startDetachedExecutable(QStringLiteral("spectacle"), arguments);
}

bool KdeToolLauncher::plasmaWeatherAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("plasmawindowed")).isEmpty();
}

bool KdeToolLauncher::launchPlasmaWeather()
{
    return startDetachedExecutable(QStringLiteral("plasmawindowed"),
        {QStringLiteral("org.kde.plasma.weather")});
}

bool KdeToolLauncher::kweatherAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("kweather")).isEmpty();
}

bool KdeToolLauncher::launchKWeather()
{
    return startDetachedExecutable(QStringLiteral("kweather"), {});
}

bool KdeToolLauncher::displayOsdAvailable() const
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && bus.interface()
            && bus.interface()->isServiceRegistered(QStringLiteral("org.kde.kscreen.osdService"))) {
        return true;
    }
    return !QStandardPaths::findExecutable(QStringLiteral("kscreen-doctor")).isEmpty();
}

bool KdeToolLauncher::launchDisplayOsd()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        QDBusMessage message = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.kscreen.osdService"),
            QStringLiteral("/org/kde/kscreen/osdService"),
            QStringLiteral("org.kde.kscreen.osdService"),
            QStringLiteral("showActionSelector"));
        if (bus.send(message))
            return true;
    }
    return openSettingsModule(QStringLiteral("kcm_kscreen"));
}

bool KdeToolLauncher::openAbout()
{
    if (openSettingsModule(QStringLiteral("kcm_about-distro"))) return true;
    // KInfoCenter is the installed fallback when the KCM cannot be resolved.
    return startDetachedExecutable(QStringLiteral("kinfocenter"), {});
}

bool KdeToolLauncher::openSystemSettings()
{
    return startDetachedExecutable(QStringLiteral("systemsettings"), {});
}

bool KdeToolLauncher::openSystemMonitor()
{
    return startDetachedExecutable(QStringLiteral("plasma-systemmonitor"),
        {QStringLiteral("--page-id"), QStringLiteral("applications.page")});
}

bool KdeToolLauncher::openSettingsModule(const QString &moduleId) const
{
    if (!settingsModuleSupported(moduleId)) return false;
    if (moduleId == QStringLiteral("kcm_energyinfo"))
        return startDetachedExecutable(QStringLiteral("kinfocenter"), {moduleId});
    return startDetachedExecutable(QStringLiteral("kcmshell6"), {moduleId});
}

bool KdeToolLauncher::kwinEffectEnabled(const QString &pluginKey) const
{
    static const QStringList kAllowedPlugins = {
        QStringLiteral("cube"),
        QStringLiteral("overview"),
    };
    if (!kAllowedPlugins.contains(pluginKey)) return false;
    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    if (configDir.isEmpty()) return false;
    QSettings kwinSettings(configDir + QStringLiteral("/kwinrc"), QSettings::IniFormat);
    kwinSettings.beginGroup(QStringLiteral("Plugins"));
    return kwinSettings.value(pluginKey + QStringLiteral("Enabled"), false).toBool();
}

bool KdeToolLauncher::invokeKwinShortcut(const QString &shortcutName) const
{
    static const QStringList kAllowedShortcuts = {
        QStringLiteral("Overview"),
        QStringLiteral("Grid"),
        QStringLiteral("Cube"),
    };
    if (!kAllowedShortcuts.contains(shortcutName)) return false;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()
            || !bus.interface()->isServiceRegistered(QStringLiteral("org.kde.kglobalaccel"))) {
        return false;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.kglobalaccel"),
        QStringLiteral("/component/kwin"),
        QStringLiteral("org.kde.kglobalaccel.Component"),
        QStringLiteral("invokeShortcut"));
    message << shortcutName;
    return bus.send(message);
}

namespace {
bool isSupportedWallpaperImage(const QString &suffix)
{
    static const QStringList kExtensions = {
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("webp"), QStringLiteral("bmp"), QStringLiteral("avif"),
    };
    return kExtensions.contains(suffix.toLower());
}

QString resolveWallpaperPackageImage(const QString &packageDir, bool preferDark)
{
    static const QRegularExpression sizePattern(QStringLiteral("^(\\d+)x(\\d+)\\.[^.]+$"));
    const QStringList subdirs = preferDark
        ? QStringList{QStringLiteral("contents/images_dark"), QStringLiteral("contents/images")}
        : QStringList{QStringLiteral("contents/images")};
    for (const QString &sub : subdirs) {
        const QDir dir(packageDir + QLatin1Char('/') + sub);
        if (!dir.exists()) continue;
        const QFileInfoList entries = dir.entryInfoList(QDir::Files | QDir::Readable, QDir::Name);
        QString bestPath;
        qint64 bestScore = -1;
        bool bestAtLeastTarget = false;
        for (const QFileInfo &entry : entries) {
            if (!isSupportedWallpaperImage(entry.suffix())) continue;
            const QString canonical = entry.canonicalFilePath();
            if (canonical.isEmpty()) continue;
            const QRegularExpressionMatch m = sizePattern.match(entry.fileName());
            if (m.hasMatch()) {
                const qint64 w = m.captured(1).toLongLong();
                const qint64 h = m.captured(2).toLongLong();
                // Prefer landscape candidates with at least thumbnail dimensions.
                const bool landscape = w >= h;
                const bool atLeast = w >= 240 && h >= 135;
                const qint64 area = w * h;
                if (bestPath.isEmpty()
                    || (atLeast && !bestAtLeastTarget)
                    || (atLeast == bestAtLeastTarget && landscape && area < bestScore)
                    || (bestScore < 0)) {
                    bestPath = canonical;
                    bestScore = area;
                    bestAtLeastTarget = atLeast;
                }
            } else if (bestPath.isEmpty()) {
                bestPath = canonical;
            }
        }
        if (!bestPath.isEmpty())
            return QUrl::fromLocalFile(bestPath).toString();
    }
    return QString();
}

QString resolveWallpaperPath(const QString &rawValue, bool preferDark)
{
    const QString trimmed = rawValue.trimmed();
    if (trimmed.isEmpty() || trimmed.size() > 4096) return QString();
    QString localPath;
    if (trimmed.startsWith(QStringLiteral("file://"))) {
        const QUrl url(trimmed);
        if (!url.isLocalFile()) return QString();
        localPath = url.toLocalFile();
    } else if (QDir::isAbsolutePath(trimmed)) {
        localPath = trimmed;
    } else {
        return QString();
    }
    const QFileInfo info(localPath);
    if (!info.exists()) return QString();
    const QString canonical = info.canonicalFilePath();
    if (canonical.isEmpty()) return QString();
    if (info.isDir())
        return resolveWallpaperPackageImage(canonical, preferDark);
    if (info.isFile() && info.isReadable() && isSupportedWallpaperImage(info.suffix()))
        return QUrl::fromLocalFile(canonical).toString();
    return QString();
}
} // namespace

QString KdeToolLauncher::desktopWallpaperUrl(int screenIndex, bool preferDark) const
{
    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    if (configDir.isEmpty()) return QString();
    QFile file(configDir + QStringLiteral("/plasma-org.kde.plasma.desktop-appletsrc"));
    if (!file.exists() || !file.open(QIODevice::ReadOnly | QIODevice::Text)
        || file.size() > 2 * 1024 * 1024) {
        return QString();
    }

    struct ContainmentInfo {
        int lastScreen = -1;
        QString plugin;
        QString activityId;
        QString wallpaperPlugin = QStringLiteral("org.kde.image");
        QHash<QString, QString> wallpaperImages;
    };

    static const QRegularExpression containmentRe(QStringLiteral("^\\[Containments\\]\\[([0-9]+)\\]$"));
    static const QRegularExpression wallpaperRe(
        QStringLiteral("^\\[Containments\\]\\[([0-9]+)\\]\\[Wallpaper\\]\\[([^\\]]+)\\]\\[General\\]$"));

    QHash<QString, ContainmentInfo> containments;
    QStringList order;
    QString activeCid;
    QString activeWallpaperPlugin;

    QTextStream stream(&file);
    int lines = 0;
    while (!stream.atEnd() && lines < 30000) {
        const QString line = stream.readLine().trimmed();
        ++lines;
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) continue;
        if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
            activeCid.clear();
            activeWallpaperPlugin.clear();
            const QRegularExpressionMatch cm = containmentRe.match(line);
            if (cm.hasMatch()) {
                activeCid = cm.captured(1);
                if (!containments.contains(activeCid)) order.append(activeCid);
                continue;
            }
            const QRegularExpressionMatch wm = wallpaperRe.match(line);
            if (wm.hasMatch()) {
                activeCid = wm.captured(1);
                activeWallpaperPlugin = wm.captured(2);
                if (!containments.contains(activeCid)) order.append(activeCid);
            }
            continue;
        }
        if (activeCid.isEmpty()) continue;
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0) continue;
        const QString key = line.left(eq).trimmed();
        const QString val = line.mid(eq + 1).trimmed();
        auto &info = containments[activeCid];
        if (activeWallpaperPlugin.isEmpty()) {
            if (key == QLatin1String("lastScreen")) {
                bool ok = false;
                const int screen = val.toInt(&ok);
                if (ok) info.lastScreen = screen;
            } else if (key == QLatin1String("plugin")) {
                info.plugin = val;
            } else if (key == QLatin1String("activityId")) {
                info.activityId = val;
            } else if (key == QLatin1String("wallpaperplugin") && !val.isEmpty()) {
                info.wallpaperPlugin = val;
            }
        } else if (key == QLatin1String("Image") && !val.isEmpty()) {
            info.wallpaperImages.insert(activeWallpaperPlugin, val);
        }
    }

    const auto findBestUrl = [&](int targetScreen, bool requireActivity) -> QString {
        for (const QString &cid : order) {
            const auto &c = containments[cid];
            if (c.plugin == QLatin1String("org.kde.panel")) continue;
            if (requireActivity && c.activityId.isEmpty()) continue;
            if (targetScreen >= 0 && c.lastScreen != targetScreen) continue;
            const QString raw = c.wallpaperImages.value(c.wallpaperPlugin,
                c.wallpaperImages.value(QStringLiteral("org.kde.image")));
            const QString resolved = resolveWallpaperPath(raw, preferDark);
            if (!resolved.isEmpty()) return resolved;
        }
        return QString();
    };

    const int normalizedScreen = screenIndex >= 0 ? screenIndex : 0;
    QString url = findBestUrl(normalizedScreen, true);
    if (url.isEmpty()) url = findBestUrl(normalizedScreen, false);
    if (url.isEmpty() && normalizedScreen != 0) url = findBestUrl(0, true);
    if (url.isEmpty()) url = findBestUrl(-1, true);
    if (url.isEmpty()) url = findBestUrl(-1, false);
    return url;
}
