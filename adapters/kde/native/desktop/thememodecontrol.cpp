// SPDX-License-Identifier: GPL-3.0-or-later
#include "thememodecontrol.h"
#include <KConfigGroup>
#include <KSharedConfig>
#include <QProcess>
#include <QStandardPaths>

namespace {
const QString kFallbackLight = QStringLiteral("org.kde.breeze.desktop");
const QString kFallbackDark = QStringLiteral("org.kde.breezedark.desktop");
}

ThemeModeControl::ThemeModeControl(QObject *parent)
    : QObject(parent)
{
}

ThemeModeControl::~ThemeModeControl()
{
    if (m_process && m_process->state() != QProcess::NotRunning) {
        m_process->kill();
        m_process->waitForFinished(1000);
    }
}

void ThemeModeControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active)
        refresh();
}

bool ThemeModeControl::inferDarkMode(const QString &currentPackage, const QString &darkPackage,
    const QString &lightPackage, const QString &colorScheme)
{
    if (!darkPackage.isEmpty() && currentPackage == darkPackage)
        return true;
    if (!lightPackage.isEmpty() && currentPackage == lightPackage)
        return false;
    const QString combined = currentPackage + QLatin1Char(' ') + colorScheme;
    return combined.contains(QStringLiteral("dark"), Qt::CaseInsensitive)
        || combined.contains(QStringLiteral("mocha"), Qt::CaseInsensitive)
        || combined.contains(QStringLiteral("night"), Qt::CaseInsensitive);
}

void ThemeModeControl::refresh()
{
    if (!m_active)
        return;
    m_toolPath = QStandardPaths::findExecutable(QStringLiteral("plasma-apply-lookandfeel"));
    m_available = !m_toolPath.isEmpty();

    KSharedConfig::Ptr cfg = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::SimpleConfig);
    cfg->reparseConfiguration();
    const KConfigGroup kdeGroup = cfg->group(QStringLiteral("KDE"));
    const KConfigGroup generalGroup = cfg->group(QStringLiteral("General"));

    m_currentPackage = kdeGroup.readEntry(QStringLiteral("LookAndFeelPackage"), kFallbackLight);
    m_lightPackage = kdeGroup.readEntry(QStringLiteral("DefaultLightLookAndFeel"), kFallbackLight);
    m_darkPackage = kdeGroup.readEntry(QStringLiteral("DefaultDarkLookAndFeel"), kFallbackDark);
    const QString colorScheme = generalGroup.readEntry(QStringLiteral("ColorScheme"), QString());

    m_darkMode = inferDarkMode(m_currentPackage, m_darkPackage, m_lightPackage, colorScheme);
    emit stateChanged();
}

bool ThemeModeControl::toggle()
{
    if (!m_active || !m_available || m_pending)
        return false;
    const QString nextPackage = targetPackage();
    if (nextPackage.isEmpty() || m_toolPath.isEmpty())
        return false;

    if (!m_process) {
        m_process = new QProcess(this);
        connect(m_process, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this](int exitCode, QProcess::ExitStatus exitStatus) {
                m_pending = false;
                emit pendingChanged();
                if (exitStatus == QProcess::NormalExit && exitCode == 0) {
                    m_lastError.clear();
                    refresh();
                } else {
                    m_lastError = QString::fromUtf8(m_process->readAllStandardError()).trimmed();
                    if (m_lastError.isEmpty())
                        m_lastError = QStringLiteral("plasma-apply-lookandfeel failed");
                    emit stateChanged();
                }
            });
    }

    m_lastError.clear();
    m_pending = true;
    emit pendingChanged();
    m_process->start(m_toolPath, {QStringLiteral("-a"), nextPackage});
    if (!m_process->waitForStarted(1000)) {
        m_pending = false;
        m_lastError = QStringLiteral("Failed to launch plasma-apply-lookandfeel");
        emit pendingChanged();
        emit stateChanged();
        return false;
    }
    return true;
}
