// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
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
// listing the disk again. A held folder stays current through KDirWatch
// (inotify), without polling. Releasing a folder only stops the watch: KIO
// keeps it briefly in its own cache and then frees it.
class FolderPrefetch : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // Container entries as stored in the settings: {id, path}. An empty path
    // resolves to Home for the "home" id and to Downloads otherwise.
    Q_PROPERTY(QVariantList containers READ containers WRITE setContainers NOTIFY containersChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // Milliseconds between activation and the first listing, so prefetching
    // never competes with the shell's own startup.
    Q_PROPERTY(int delay READ delay WRITE setDelay NOTIFY delayChanged)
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
    QList<QUrl> heldLocations() const;
    static QUrl locationFor(const QVariantMap &container);
Q_SIGNALS:
    void containersChanged();
    void activeChanged();
    void delayChanged();
    void heldLocationsChanged();
private:
    void sync();
    void hold(const QUrl &url);
    void release(const QUrl &url);
    QVariantList m_containers;
    bool m_active = false;
    bool m_started = false;
    int m_delay = 4000;
    QTimer m_start;
    QHash<QUrl, KCoreDirLister *> m_listers;
    QHash<QUrl, int> m_counts;
    // Folders dropped for exceeding the listing ceiling or failing to list;
    // retried only when the container list changes.
    QSet<QUrl> m_skipped;
};
