// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QKeySequence>
#include <QList>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

class QDBusServiceWatcher;

// Read-only lookup of existing KDE Plasma global shortcuts via KGlobalAccel.
// Never registers, alters, or intercepts shortcuts.
class GlobalShortcutHints : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QString systemMonitorShortcut READ systemMonitorShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString suspendShortcut READ suspendShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString restartShortcut READ restartShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString shutdownShortcut READ shutdownShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString lockShortcut READ lockShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString logoutShortcut READ logoutShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(QString powerProfileShortcut READ powerProfileShortcut NOTIFY shortcutsChanged)
    Q_PROPERTY(bool providerAvailable READ providerAvailable NOTIFY shortcutsChanged)
    Q_PROPERTY(QVariantList windowSwitcherMainShortcuts READ windowSwitcherMainShortcuts NOTIFY shortcutsChanged)
    Q_PROPERTY(QVariantList windowSwitcherAlternativeShortcuts READ windowSwitcherAlternativeShortcuts NOTIFY shortcutsChanged)

public:
    explicit GlobalShortcutHints(QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);

    QString systemMonitorShortcut() const { return m_systemMonitorShortcut; }
    QString suspendShortcut() const { return m_suspendShortcut; }
    QString restartShortcut() const { return m_restartShortcut; }
    QString shutdownShortcut() const { return m_shutdownShortcut; }
    QString lockShortcut() const { return m_lockShortcut; }
    QString logoutShortcut() const { return m_logoutShortcut; }
    QString powerProfileShortcut() const { return m_powerProfileShortcut; }
    bool providerAvailable() const { return m_providerAvailable; }
    QVariantList windowSwitcherMainShortcuts() const { return m_windowSwitcherMainShortcuts; }
    QVariantList windowSwitcherAlternativeShortcuts() const { return m_windowSwitcherAlternativeShortcuts; }

    Q_INVOKABLE QString lookup(const QString &componentName, const QString &actionId) const;
    Q_INVOKABLE void refresh();

    static QString formatBestShortcut(const QList<QKeySequence> &sequences);
    static QStringList formatAllShortcuts(const QList<QKeySequence> &sequences);
    static QVariantMap buildShortcutEntry(const QString &id, const QStringList &bindings, bool available);

signals:
    void activeChanged();
    void shortcutsChanged();

private:
    bool m_active = false;
    QString m_systemMonitorShortcut;
    QString m_suspendShortcut;
    QString m_restartShortcut;
    QString m_shutdownShortcut;
    QString m_lockShortcut;
    QString m_logoutShortcut;
    QString m_powerProfileShortcut;
    bool m_providerAvailable = false;
    QVariantList m_windowSwitcherMainShortcuts;
    QVariantList m_windowSwitcherAlternativeShortcuts;
    QDBusServiceWatcher *m_serviceWatcher = nullptr;
};
