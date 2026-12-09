// SPDX-License-Identifier: GPL-3.0-or-later
#include "notificationhistorylauncher.h"

#include <KConfig>
#include <KConfigGroup>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QFileInfo>
#include <QKeySequence>
#include <QStandardPaths>

namespace {
const auto accelService = QStringLiteral("org.kde.kglobalaccel");
const auto plasmaService = QStringLiteral("org.kde.plasmashell");
const auto componentPath = QStringLiteral("/component/plasmashell");
const auto componentInterface = QStringLiteral("org.kde.kglobalaccel.Component");
const auto desktopConfig = QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc");
const auto shortcutsConfig = QStringLiteral("kglobalshortcutsrc");
constexpr int timeoutMs = 1500;
constexpr qint64 maxConfigBytes = 4 * 1024 * 1024;

void addAction(const QString &id, const KConfigGroup &applet, QStringList &actions)
{
    if (applet.readEntry("plugin", QString()) != QStringLiteral("org.kde.plasma.notifications"))
        return;
    const auto shortcut = applet.group("Shortcuts").readEntry("global", QString());
    if (QKeySequence::fromString(shortcut, QKeySequence::PortableText).isEmpty())
        return;
    bool valid = false;
    const uint appletId = id.toUInt(&valid);
    if (valid && appletId > 0 && id == QString::number(appletId))
        actions.append(QStringLiteral("activate widget %1").arg(appletId));
}

QStringList configuredActions(const QString &path)
{
    const QFileInfo info(path);
    if (!info.isFile() || info.size() > maxConfigBytes)
        return {};
    const KConfig config(path, KConfig::SimpleConfig);
    const auto containments = config.group("Containments");
    QStringList actions;
    for (const QString &id : containments.groupList()) {
        const auto applets = containments.group(id).group("Applets");
        for (const QString &appletId : applets.groupList()) {
            const auto applet = applets.group(appletId);
            addAction(appletId, applet, actions);
            // Plasma stores the embedded tray's widgets under its applet group.
            if (applet.readEntry("plugin", QString()) == QStringLiteral("org.kde.plasma.systemtray")) {
                const auto nested = applet.group("Applets");
                for (const QString &nestedId : nested.groupList())
                    addAction(nestedId, nested.group(nestedId), actions);
            }
        }
    }
    actions.removeDuplicates();
    return actions;
}

QDBusMessage componentCall(const QString &method)
{
    auto message = QDBusMessage::createMethodCall(accelService, componentPath, componentInterface, method);
    message.setAutoStartService(false);
    return message;
}
}

NotificationHistoryLauncher::NotificationHistoryLauncher(QObject *parent)
    : QObject(parent)
{
    m_refresh.setSingleShot(true);
    m_refresh.setInterval(150);
    connect(&m_refresh, &QTimer::timeout, this, &NotificationHistoryLauncher::refresh);
    connect(&m_files, &QFileSystemWatcher::fileChanged, this, [this] { m_refresh.start(); });
    connect(&m_files, &QFileSystemWatcher::directoryChanged, this, [this] { m_refresh.start(); });

    auto *owners = new QDBusServiceWatcher(this);
    owners->setConnection(m_bus);
    owners->setWatchMode(QDBusServiceWatcher::WatchForOwnerChange);
    owners->setWatchedServices({accelService, plasmaService});
    connect(owners, &QDBusServiceWatcher::serviceOwnerChanged, this, [this] {
        ++m_generation;
        setAction({});
        m_refresh.start();
    });
    refresh();
}

void NotificationHistoryLauncher::setAction(const QString &action)
{
    const bool availableBefore = available();
    m_action = action;
    if (availableBefore != available())
        emit availableChanged();
}

void NotificationHistoryLauncher::refresh()
{
    const auto generation = ++m_generation;
    const auto directory = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const auto layout = directory + u'/' + desktopConfig;
    const auto shortcuts = directory + u'/' + shortcutsConfig;
    bool missing = false;
    for (const auto &path : {layout, shortcuts}) {
        if (!QFileInfo::exists(path))
            missing = true;
        else if (!m_files.files().contains(path))
            m_files.addPath(path);
    }
    if (missing && !m_files.directories().contains(directory))
        m_files.addPath(directory);
    else if (!missing && m_files.directories().contains(directory))
        m_files.removePath(directory);

    const auto candidates = configuredActions(layout);
    if (!candidates.contains(m_action))
        setAction({});
    if (candidates.isEmpty() || !m_bus.isConnected())
        return;

    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(componentCall(QStringLiteral("shortcutNames")), timeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation, candidates](QDBusPendingCallWatcher *call) {
        const QDBusPendingReply<QStringList> reply = *call;
        call->deleteLater();
        if (generation != m_generation)
            return;

        QStringList registered;
        if (!reply.isError()) {
            const QStringList names = reply.value();
            for (const auto &candidate : candidates) {
                if (names.contains(candidate))
                    registered.append(candidate);
            }
        }
        setAction(registered.size() == 1 ? registered.first() : QString());
    });
}

bool NotificationHistoryLauncher::open()
{
    if (!available() || !m_bus.isConnected())
        return false;
    auto message = componentCall(QStringLiteral("invokeShortcut"));
    message << m_action;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(message, timeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *call) {
        if (call->isError())
            refresh();
        call->deleteLater();
    });
    return true;
}
