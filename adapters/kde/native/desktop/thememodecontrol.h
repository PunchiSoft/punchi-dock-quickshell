// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QProcess;
class QTimer;

// Global Plasma light/dark look-and-feel toggle backed by kdeglobals and
// plasma-apply-lookandfeel.
class ThemeModeControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool darkMode READ darkMode NOTIFY stateChanged)
    Q_PROPERTY(bool pending READ pending NOTIFY pendingChanged)
    Q_PROPERTY(QString currentPackage READ currentPackage NOTIFY stateChanged)
    Q_PROPERTY(QString lightPackage READ lightPackage NOTIFY stateChanged)
    Q_PROPERTY(QString darkPackage READ darkPackage NOTIFY stateChanged)
    Q_PROPERTY(QString targetPackage READ targetPackage NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)

public:
    explicit ThemeModeControl(QObject *parent = nullptr);
    ~ThemeModeControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    bool darkMode() const { return m_darkMode; }
    bool pending() const { return m_pending; }
    QString currentPackage() const { return m_currentPackage; }
    QString lightPackage() const { return m_lightPackage; }
    QString darkPackage() const { return m_darkPackage; }
    QString targetPackage() const { return m_darkMode ? m_lightPackage : m_darkPackage; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool toggle();

    static bool inferDarkMode(const QString &currentPackage, const QString &darkPackage,
        const QString &lightPackage, const QString &colorScheme);

signals:
    void activeChanged();
    void stateChanged();
    void pendingChanged();

private:
    bool m_active = false;
    bool m_available = false;
    bool m_darkMode = false;
    bool m_pending = false;
    QString m_currentPackage;
    QString m_lightPackage;
    QString m_darkPackage;
    QString m_lastError;
    QString m_toolPath;
    QProcess *m_process = nullptr;
    QTimer *m_timeoutTimer = nullptr;
};
