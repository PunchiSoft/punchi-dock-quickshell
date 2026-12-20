// SPDX-License-Identifier: GPL-3.0-or-later

#include "keyboardlockscontrol.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>

namespace
{
constexpr int kInputMethodCheckEveryTicks = 26; // ~4 s while polling LEDs at 150 ms
}

KeyboardLocksControl::KeyboardLocksControl(QObject *parent)
    : QObject(parent)
    , m_inputMethodConfigTool(findInputMethodConfigTool())
    , m_inputMethodConfigAvailable(!m_inputMethodConfigTool.isEmpty())
    , m_accessibilitySettingsAvailable(!QStandardPaths::findExecutable(QStringLiteral("kcmshell6")).isEmpty())
    , m_keyboardSettingsAvailable(m_accessibilitySettingsAvailable)
{
    m_pollTimer.setInterval(kPollIntervalMs);
    m_pollTimer.setSingleShot(false);
    connect(&m_pollTimer, &QTimer::timeout, this, &KeyboardLocksControl::pollHardware);
    connect(&m_dirWatcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        if (m_active) {
            rescanLeds();
            pollHardware();
        }
    });
}

KeyboardLocksControl::~KeyboardLocksControl()
{
    m_pollTimer.stop();
}

void KeyboardLocksControl::setActive(bool active)
{
    if (m_active == active) {
        return;
    }
    m_active = active;
    Q_EMIT activeChanged();
    if (m_active) {
        const QString ledsPath = QString::fromLatin1(kLedsDir);
        if (QDir(ledsPath).exists() && !m_dirWatcher.directories().contains(ledsPath)) {
            m_dirWatcher.addPath(ledsPath);
        }
        rescanLeds();
        m_imPollCounter = 0;
        pollHardware();
        m_pollTimer.start();
    } else {
        m_pollTimer.stop();
        m_initialized = false;
        const QStringList watched = m_dirWatcher.directories();
        if (!watched.isEmpty()) {
            m_dirWatcher.removePaths(watched);
        }
        m_capsPaths.clear();
        m_numPaths.clear();
    }
}

void KeyboardLocksControl::refresh()
{
    if (!m_active) {
        return;
    }
    rescanLeds();
    m_imPollCounter = 0;
    pollHardware();
}

void KeyboardLocksControl::rescanLeds()
{
    m_capsPaths.clear();
    m_numPaths.clear();
    QDir dir(QString::fromLatin1(kLedsDir));
    if (!dir.exists()) {
        return;
    }
    const QStringList entries = dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    int counted = 0;
    for (const QString &entry : entries) {
        if (counted >= kMaxLedFiles) {
            break;
        }
        if (entry.endsWith(QLatin1String("::capslock"))) {
            const QString brightness = dir.filePath(entry + QStringLiteral("/brightness"));
            if (QFile::exists(brightness)) {
                m_capsPaths.append(brightness);
                ++counted;
            }
        } else if (entry.endsWith(QLatin1String("::numlock"))) {
            const QString brightness = dir.filePath(entry + QStringLiteral("/brightness"));
            if (QFile::exists(brightness)) {
                m_numPaths.append(brightness);
                ++counted;
            }
        }
    }
}

bool KeyboardLocksControl::parseBrightnessValue(const QByteArray &data)
{
    bool ok = false;
    const int value = data.trimmed().toInt(&ok);
    return ok && value > 0;
}

bool KeyboardLocksControl::readAnyLedOn(const QStringList &paths)
{
    for (const QString &path : paths) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QByteArray data = file.read(16);
        if (parseBrightnessValue(data)) {
            return true;
        }
    }
    return false;
}

QString KeyboardLocksControl::detectRunningInputMethod()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()) {
        return {};
    }
    QDBusConnectionInterface *iface = bus.interface();
    // Passive registration check only — never auto-activates an IM daemon.
    if (iface->isServiceRegistered(QStringLiteral("org.fcitx.Fcitx5"))) {
        return QStringLiteral("Fcitx5");
    }
    if (iface->isServiceRegistered(QStringLiteral("org.freedesktop.IBus"))) {
        return QStringLiteral("IBus");
    }
    return {};
}

QString KeyboardLocksControl::findInputMethodConfigTool()
{
    const QString fcitx = QStandardPaths::findExecutable(QStringLiteral("fcitx5-configtool"));
    if (!fcitx.isEmpty()) {
        return fcitx;
    }
    const QString ibus = QStandardPaths::findExecutable(QStringLiteral("ibus-setup"));
    if (!ibus.isEmpty()) {
        return ibus;
    }
    return {};
}

void KeyboardLocksControl::pollHardware()
{
    const bool available = !m_capsPaths.isEmpty() || !m_numPaths.isEmpty();
    const bool caps = !m_capsPaths.isEmpty() && readAnyLedOn(m_capsPaths);
    const bool num = !m_numPaths.isEmpty() && readAnyLedOn(m_numPaths);
    QString imName = m_inputMethodName;
    if (m_imPollCounter == 0) {
        imName = detectRunningInputMethod();
    }
    m_imPollCounter = (m_imPollCounter + 1) % kInputMethodCheckEveryTicks;
    applyState(available, caps, num, imName);
}

QString KeyboardLocksControl::formatBadge(bool capsLock, bool numLock)
{
    if (capsLock && numLock) {
        return QStringLiteral("CAPS · NUM");
    }
    if (capsLock) {
        return QStringLiteral("CAPS");
    }
    if (numLock) {
        return QStringLiteral("NUM");
    }
    return {};
}

QString KeyboardLocksControl::formatStatus(bool available, bool capsLock, bool numLock,
                                           const QString &inputMethod)
{
    if (!available) {
        return QStringLiteral("Keyboard lock LEDs unavailable");
    }
    QStringList parts;
    if (capsLock) {
        parts.append(QStringLiteral("Caps Lock on"));
    }
    if (numLock) {
        parts.append(QStringLiteral("Num Lock on"));
    }
    if (parts.isEmpty()) {
        parts.append(QStringLiteral("Locks off"));
    }
    if (!inputMethod.isEmpty()) {
        parts.append(inputMethod + QStringLiteral(" active"));
    }
    return parts.join(QStringLiteral(" · "));
}

void KeyboardLocksControl::applyState(bool available, bool capsLock, bool numLock,
                                      const QString &inputMethodName)
{
    const QString nextBadge = available ? formatBadge(capsLock, numLock) : QString();
    const QString nextStatus = formatStatus(available, capsLock, numLock, inputMethodName);
    if (m_available == available
        && m_capsLock == capsLock
        && m_numLock == numLock
        && m_inputMethodName == inputMethodName
        && m_badgeText == nextBadge
        && m_statusText == nextStatus) {
        return;
    }
    const bool wasInitialized = m_initialized;
    const bool prevCaps = m_capsLock;
    const bool prevNum = m_numLock;
    m_initialized = available;
    m_available = available;
    m_capsLock = capsLock;
    m_numLock = numLock;
    m_inputMethodName = inputMethodName;
    m_badgeText = nextBadge;
    m_statusText = nextStatus;
    Q_EMIT stateChanged();
    if (wasInitialized && available) {
        if (prevCaps != capsLock) {
            Q_EMIT lockToggled(QStringLiteral("caps"), capsLock);
        }
        if (prevNum != numLock) {
            Q_EMIT lockToggled(QStringLiteral("num"), numLock);
        }
    }
}

bool KeyboardLocksControl::openInputMethodSettings() const
{
    if (m_inputMethodConfigTool.isEmpty()) {
        return false;
    }
    return QProcess::startDetached(m_inputMethodConfigTool, {});
}

bool KeyboardLocksControl::openAccessibilitySettings() const
{
    const QString exe = QStandardPaths::findExecutable(QStringLiteral("kcmshell6"));
    if (exe.isEmpty()) {
        return false;
    }
    return QProcess::startDetached(exe, { QStringLiteral("kcm_access") });
}

bool KeyboardLocksControl::openKeyboardSettings() const
{
    const QString exe = QStandardPaths::findExecutable(QStringLiteral("kcmshell6"));
    if (exe.isEmpty()) {
        return false;
    }
    return QProcess::startDetached(exe, { QStringLiteral("kcm_keyboard") });
}
