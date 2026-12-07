// SPDX-License-Identifier: GPL-3.0-or-later
#include "globalshortcuthints.h"
#include <KGlobalAccel>

namespace {
bool isBareHardwareKey(const QKeySequence &seq)
{
    return !seq.isEmpty() && seq[0].keyboardModifiers() == Qt::NoModifier;
}
}

GlobalShortcutHints::GlobalShortcutHints(QObject *parent)
    : QObject(parent)
{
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

    if (nextMonitor == m_systemMonitorShortcut
        && nextSuspend == m_suspendShortcut
        && nextRestart == m_restartShortcut
        && nextShutdown == m_shutdownShortcut
        && nextLock == m_lockShortcut
        && nextLogout == m_logoutShortcut
        && nextPowerProfile == m_powerProfileShortcut) {
        return;
    }

    m_systemMonitorShortcut = nextMonitor;
    m_suspendShortcut = nextSuspend;
    m_restartShortcut = nextRestart;
    m_shutdownShortcut = nextShutdown;
    m_lockShortcut = nextLock;
    m_logoutShortcut = nextLogout;
    m_powerProfileShortcut = nextPowerProfile;
    emit shortcutsChanged();
}
