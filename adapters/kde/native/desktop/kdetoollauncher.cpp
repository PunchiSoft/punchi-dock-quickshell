// SPDX-License-Identifier: GPL-3.0-or-later
#include "kdetoollauncher.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QProcess>
#include <QStandardPaths>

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
