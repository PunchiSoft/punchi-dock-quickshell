// SPDX-License-Identifier: GPL-3.0-or-later
#include "globalshortcuthints.h"
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusServiceWatcher>
#include <KGlobalAccel>

namespace {
bool isBareHardwareKey(const QKeySequence &seq)
{
    return !seq.isEmpty() && seq[0].keyboardModifiers() == Qt::NoModifier;
}

bool isGlobalAccelAvailable()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    return bus.isConnected() && bus.interface()
        && bus.interface()->isServiceRegistered(QStringLiteral("org.kde.kglobalaccel"));
}

struct TabBoxActionSpec {
    const char *id;
    const char *actionName;
};

constexpr TabBoxActionSpec kMainTabBoxActions[] = {
    {"forward", "Walk Through Windows"},
    {"reverse", "Walk Through Windows (Reverse)"},
    {"currentAppForward", "Walk Through Windows of Current Application"},
    {"currentAppReverse", "Walk Through Windows of Current Application (Reverse)"},
};

constexpr TabBoxActionSpec kAltTabBoxActions[] = {
    {"altForward", "Walk Through Windows Alternative"},
    {"altReverse", "Walk Through Windows Alternative (Reverse)"},
    {"altCurrentAppForward", "Walk Through Windows of Current Application Alternative"},
    {"altCurrentAppReverse", "Walk Through Windows of Current Application Alternative (Reverse)"},
};
}

GlobalShortcutHints::GlobalShortcutHints(QObject *parent)
    : QObject(parent)
{
    m_serviceWatcher = new QDBusServiceWatcher(
        QStringLiteral("org.kde.kglobalaccel"),
        QDBusConnection::sessionBus(),
        QDBusServiceWatcher::WatchForOwnerChange,
        this);
    connect(m_serviceWatcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
        [this](const QString &, const QString &, const QString &) {
            if (m_active)
                refresh();
        });
    connect(KGlobalAccel::self(), &KGlobalAccel::globalShortcutChanged, this,
        [this](QAction *, const QKeySequence &) {
            if (m_active)
                refresh();
        });
}

void GlobalShortcutHints::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active)
        refresh();
}

QString GlobalShortcutHints::formatBestShortcut(const QList<QKeySequence> &sequences)
{
    QString fallback;
    for (const QKeySequence &seq : sequences) {
        if (seq.isEmpty())
            continue;
        const QString text = seq.toString(QKeySequence::NativeText);
        if (text.isEmpty())
            continue;
        if (fallback.isEmpty())
            fallback = text;
        if (!isBareHardwareKey(seq))
            return text;
    }
    return fallback;
}

QStringList GlobalShortcutHints::formatAllShortcuts(const QList<QKeySequence> &sequences)
{
    QStringList result;
    for (const QKeySequence &seq : sequences) {
        if (seq.isEmpty())
            continue;
        const QString text = seq.toString(QKeySequence::NativeText).trimmed();
        if (!text.isEmpty() && !result.contains(text))
            result.append(text);
    }
    return result;
}

QVariantMap GlobalShortcutHints::buildShortcutEntry(const QString &id, const QStringList &bindings, bool available)
{
    QVariantMap entry;
    entry.insert(QStringLiteral("id"), id);
    entry.insert(QStringLiteral("available"), available);
    entry.insert(QStringLiteral("bindings"), available ? bindings : QStringList());
    entry.insert(QStringLiteral("assigned"), available && !bindings.isEmpty());
    return entry;
}

QString GlobalShortcutHints::lookup(const QString &componentName, const QString &actionId) const
{
    if (!m_active || componentName.isEmpty() || actionId.isEmpty())
        return QString();
    return formatBestShortcut(KGlobalAccel::self()->globalShortcut(componentName, actionId));
}

void GlobalShortcutHints::refresh()
{
    const QString nextMonitor = m_active
        ? lookup(QStringLiteral("org.kde.plasma-systemmonitor.desktop"), QStringLiteral("_launch"))
        : QString();
    const QString nextSuspend = m_active
        ? lookup(QStringLiteral("org_kde_powerdevil"), QStringLiteral("Sleep"))
        : QString();
    const QString nextRestart = m_active
        ? lookup(QStringLiteral("ksmserver"), QStringLiteral("Reboot"))
        : QString();
    const QString nextShutdown = m_active
        ? lookup(QStringLiteral("ksmserver"), QStringLiteral("Shut Down"))
        : QString();
    const QString nextLock = m_active
        ? lookup(QStringLiteral("ksmserver"), QStringLiteral("Lock Session"))
        : QString();
    QString nextLogout;
    if (m_active) {
        nextLogout = lookup(QStringLiteral("ksmserver"), QStringLiteral("Log Out"));
        if (nextLogout.isEmpty())
            nextLogout = lookup(QStringLiteral("ksmserver"), QStringLiteral("LogOut"));
    }
    const QString nextPowerProfile = m_active
        ? lookup(QStringLiteral("org_kde_powerdevil"), QStringLiteral("powerProfile"))
        : QString();

    const bool nextProviderAvailable = m_active && isGlobalAccelAvailable();
    QVariantList nextMain;
    QVariantList nextAlt;
    if (m_active) {
        const auto buildGroup = [nextProviderAvailable](const TabBoxActionSpec *specs, size_t count) {
            QVariantList list;
            list.reserve(static_cast<qsizetype>(count));
            for (size_t i = 0; i < count; ++i) {
                const QString id = QString::fromLatin1(specs[i].id);
                const QStringList bindings = nextProviderAvailable
                    ? formatAllShortcuts(KGlobalAccel::self()->globalShortcut(
                        QStringLiteral("kwin"), QString::fromLatin1(specs[i].actionName)))
                    : QStringList();
                list.append(buildShortcutEntry(id, bindings, nextProviderAvailable));
            }
            return list;
        };
        nextMain = buildGroup(kMainTabBoxActions, std::size(kMainTabBoxActions));
        nextAlt = buildGroup(kAltTabBoxActions, std::size(kAltTabBoxActions));
    }

    if (nextMonitor == m_systemMonitorShortcut
        && nextSuspend == m_suspendShortcut
        && nextRestart == m_restartShortcut
        && nextShutdown == m_shutdownShortcut
        && nextLock == m_lockShortcut
        && nextLogout == m_logoutShortcut
        && nextPowerProfile == m_powerProfileShortcut
        && nextProviderAvailable == m_providerAvailable
        && nextMain == m_windowSwitcherMainShortcuts
        && nextAlt == m_windowSwitcherAlternativeShortcuts) {
        return;
    }

    m_systemMonitorShortcut = nextMonitor;
    m_suspendShortcut = nextSuspend;
    m_restartShortcut = nextRestart;
    m_shutdownShortcut = nextShutdown;
    m_lockShortcut = nextLock;
    m_logoutShortcut = nextLogout;
    m_powerProfileShortcut = nextPowerProfile;
    m_providerAvailable = nextProviderAvailable;
    m_windowSwitcherMainShortcuts = nextMain;
    m_windowSwitcherAlternativeShortcuts = nextAlt;
    emit shortcutsChanged();
}
