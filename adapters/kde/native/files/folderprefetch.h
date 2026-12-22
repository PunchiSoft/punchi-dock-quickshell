// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QFutureWatcher>
#include <QHash>
#include <QList>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class KCoreDirLister;

// Keeps the root folders of the dock's containers listed in the background, so
// opening a container reads KIO's in-process directory cache instead of
// listing the disk again. Each container chooses its own memory mode: "none"
// (the default) holds nothing, "afterOpen" holds the folder once it has been
// opened in this session, and "startup" holds it from shortly after launch.
// KIO watches retained roots for changes and owns its separate directory cache.
class FolderPrefetch : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // Container entries as stored in the settings: {id, path, memoryMode}. An
    // empty path resolves to Home for the "home" id and to Downloads otherwise;
    // a missing or unknown memoryMode means "none".
    Q_PROPERTY(QVariantList containers READ containers WRITE setContainers NOTIFY containersChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // Grace period before listing the first startup pin.
    Q_PROPERTY(int delay READ delay WRITE setDelay NOTIFY delayChanged)
    // Slots include pending checks. Only completed listings support fast reopen.
    Q_PROPERTY(QStringList readyContainerIds READ readyContainerIds NOTIFY readyContainerIdsChanged)
    Q_PROPERTY(QList<QUrl> heldLocations READ heldLocations NOTIFY heldLocationsChanged)
public:
    // Upper bound on folders held at once, whatever the settings contain.
    static constexpr int MaximumLocations = 4;
    explicit FolderPrefetch(QObject *parent = nullptr);
    ~FolderPrefetch() override;
    QVariantList containers() const { return m_containers; }
    void setContainers(const QVariantList &containers);
    bool active() const { return m_active; }
    void setActive(bool value);
    int delay() const { return m_delay; }
    void setDelay(int milliseconds);
    QList<QUrl> heldLocations() const { return m_slots; }
    QStringList readyContainerIds() const { return m_readyIds; }
    static QUrl locationFor(const QVariantMap &container);
    // Called when the dock opens a container.
    Q_INVOKABLE void noteOpened(const QVariantMap &container);
Q_SIGNALS:
    void containersChanged();
    void activeChanged();
    void delayChanged();
    void heldLocationsChanged();
    void readyContainerIdsChanged();
private:
    void sync();
    void startNext();
    void hold(const QUrl &url);
    void skip(const QUrl &url);
    int remainingEntries() const;
    void release(const QUrl &url);
    QVariantList m_containers;
    bool m_active = false;
    bool m_started = false;
    int m_delay = 4000;
    QTimer m_start;
    QList<QUrl> m_slots;
    QStringList m_readyIds;
    QUrl m_checking;
    QFutureWatcher<int> m_check;
    QUrl m_listing;
    QHash<QUrl, KCoreDirLister *> m_listers;
    QHash<QUrl, int> m_counts;
    // Folders dropped for exceeding the listing ceiling or failing to list;
    // retried only when the container list changes.
    QSet<QUrl> m_skipped;
    // Only current pins can remember an opening. Two pins can share a path.
    QHash<QString, QUrl> m_opened;
};
