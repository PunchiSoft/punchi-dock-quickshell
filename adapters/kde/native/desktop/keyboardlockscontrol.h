// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <qqmlintegration.h>

// Passive sysfs keyboard lock monitor (Caps Lock / Num Lock) and input-method /
// accessibility launcher for the top panel. Reads /sys/class/leds/*::capslock
// and *::numlock without grabbing keyboard input or launching daemons, and
// checks passively whether IBus or Fcitx5 is registered on the session bus.
class KeyboardLocksControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool capsLock READ capsLock NOTIFY stateChanged)
    Q_PROPERTY(bool numLock READ numLock NOTIFY stateChanged)
    Q_PROPERTY(bool anyLockOn READ anyLockOn NOTIFY stateChanged)
    Q_PROPERTY(QString badgeText READ badgeText NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString inputMethodName READ inputMethodName NOTIFY stateChanged)
    Q_PROPERTY(bool inputMethodConfigAvailable READ inputMethodConfigAvailable CONSTANT)
    Q_PROPERTY(bool accessibilitySettingsAvailable READ accessibilitySettingsAvailable CONSTANT)
    Q_PROPERTY(bool keyboardSettingsAvailable READ keyboardSettingsAvailable CONSTANT)
public:
    explicit KeyboardLocksControl(QObject *parent = nullptr);
    ~KeyboardLocksControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    bool capsLock() const { return m_capsLock; }
    bool numLock() const { return m_numLock; }
    bool anyLockOn() const { return m_capsLock || m_numLock; }
    QString badgeText() const { return m_badgeText; }
    QString statusText() const { return m_statusText; }
    QString inputMethodName() const { return m_inputMethodName; }
    bool inputMethodConfigAvailable() const { return m_inputMethodConfigAvailable; }
    bool accessibilitySettingsAvailable() const { return m_accessibilitySettingsAvailable; }
    bool keyboardSettingsAvailable() const { return m_keyboardSettingsAvailable; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool openInputMethodSettings() const;
    Q_INVOKABLE bool openAccessibilitySettings() const;
    Q_INVOKABLE bool openKeyboardSettings() const;

    // Pure helpers shared by the sysfs reader and deterministic unit tests.
    static QString formatBadge(bool capsLock, bool numLock);
    static QString formatStatus(bool available, bool capsLock, bool numLock, const QString &inputMethod);
    static bool parseBrightnessValue(const QByteArray &data);

    void applyState(bool available, bool capsLock, bool numLock, const QString &inputMethodName);

signals:
    void activeChanged();
    void stateChanged();
    void lockToggled(const QString &kind, bool enabled);

private:
    static constexpr int kPollIntervalMs = 150;
    static constexpr int kMaxLedFiles = 32;
    static constexpr const char *kLedsDir = "/sys/class/leds";

    void rescanLeds();
    void pollHardware();
    static bool readAnyLedOn(const QStringList &paths);
    static QString detectRunningInputMethod();
    static QString findInputMethodConfigTool();

    QFileSystemWatcher m_dirWatcher;
    QTimer m_pollTimer;
    QStringList m_capsPaths;
    QStringList m_numPaths;
    QString m_inputMethodConfigTool;
    bool m_active = false;
    bool m_initialized = false;
    bool m_available = false;
    bool m_capsLock = false;
    bool m_numLock = false;
    bool m_inputMethodConfigAvailable = false;
    bool m_accessibilitySettingsAvailable = false;
    bool m_keyboardSettingsAvailable = false;
    int m_imPollCounter = 0;
    QString m_badgeText;
    QString m_statusText;
    QString m_inputMethodName;
};
