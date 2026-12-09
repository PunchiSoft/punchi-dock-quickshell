// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// Opens KWin's native tiling editor, the same editor the "Edit Tiles" global
// shortcut (Meta+T by default) opens. KWin owns the editor and every layout
// change the user makes there; this boundary only invokes the documented
// KGlobalAccel action and never reads or writes kwinrc.
//
// Availability is resolved asynchronously. The button may enable only after the
// KGlobalAccel service is reachable and the kwin component lists the exact
// "Edit Tiles" action name. Both bus owners that decide that are watched, so a
// late KWin or KGlobalAccel start re-probes the action.
class KWinTilingEditor : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool availabilityKnown READ availabilityKnown NOTIFY availableChanged)
    Q_PROPERTY(QString shortcutText READ shortcutText NOTIFY shortcutTextChanged)
public:
    explicit KWinTilingEditor(QObject *parent = nullptr);

    bool available() const { return m_available; }
    bool availabilityKnown() const { return m_availabilityKnown; }
    QString shortcutText() const { return m_shortcutText; }

    // Invokes KWin's native action asynchronously and returns whether the
    // request was accepted. False when the action is unavailable or the session
    // bus is disconnected; false never means "the editor opened".
    Q_INVOKABLE bool open();

    // Re-runs the availability probe. The Windows settings page asks once when
    // it is created, which covers a probe that ran before KWin registered its
    // actions at session start.
    Q_INVOKABLE void refresh();

signals:
    void availableChanged();
    void shortcutTextChanged();

private:
    void refreshAvailability();
    void refreshShortcut(quint64 generation);
    void setAvailability(bool available, bool known);
    void setShortcutText(const QString &shortcutText);

    QDBusConnection m_bus = QDBusConnection::sessionBus();
    QDBusServiceWatcher *m_watcher = nullptr;
    quint64 m_probeGeneration = 0;
    bool m_available = false;
    bool m_availabilityKnown = false;
    QString m_shortcutText;
};
