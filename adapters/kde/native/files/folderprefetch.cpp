// SPDX-License-Identifier: GPL-3.0-or-later
#include "folderprefetch.h"
#include "foldercontents.h"
#include <KCoreDirLister>
#include <KMountPoint>
#include <kio_version.h>
#include <QDir>
#include <QDirListing>
#include <QElapsedTimer>
#include <QStandardPaths>
#include <QtConcurrentRun>

namespace {
// KIO caches unfiltered entries even after the last lister is released.
// Count names off the UI thread before admitting a root to that cache.
int folderSize(const QString &path, int limit)
{
    const auto mount = KMountPoint::currentMountPoints().findByPath(path);
    if (!mount) return -1;
#if KIO_VERSION >= QT_VERSION_CHECK(6, 32, 0)
    if (mount->isOnRemoteStorage()) return -1;
#else
    if (mount->probablySlow()) return -1;
#endif
    // Exclude the usual UDisks mount roots.
    const auto root = mount->mountPoint();
    if (root == QLatin1String("/media") || root.startsWith(QLatin1String("/media/"))
        || root == QLatin1String("/run/media") || root.startsWith(QLatin1String("/run/media/"))) return -1;
    QElapsedTimer elapsed;
    elapsed.start();
    int count = 0;
    for ([[maybe_unused]] const auto &entry : QDirListing(path, QDirListing::IteratorFlag::IncludeHidden)) {
        if (++count > limit || elapsed.elapsed() > 1000) return -1;
    }
    return count;
}
}

FolderPrefetch::FolderPrefetch(QObject *parent) : QObject(parent)
{
    connect(&m_check, &QFutureWatcher<int>::finished, this, [this] {
        const QUrl url = m_checking;
        m_checking.clear();
        if (!m_slots.contains(url)) {
            startNext();
            return;
        }
        const int count = m_check.result();
        if (count < 0 || count > remainingEntries()) skip(url);
        else hold(url);
    });
    m_start.setSingleShot(true);
    connect(&m_start, &QTimer::timeout, this, [this] {
        m_started = true;
        sync();
    });
}

FolderPrefetch::~FolderPrefetch()
{
    for (auto *lister : std::as_const(m_listers)) delete lister;
}

QUrl FolderPrefetch::locationFor(const QVariantMap &container)
{
    const QString path = container.value(QStringLiteral("path")).toString();
    if (!path.isEmpty())
        return QDir::isAbsolutePath(path) ? QUrl::fromLocalFile(QDir::cleanPath(path)) : QUrl();
    const bool home = container.value(QStringLiteral("id")).toString() == QLatin1String("home");
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(
        home ? QStandardPaths::HomeLocation : QStandardPaths::DownloadLocation));
}

void FolderPrefetch::noteOpened(const QVariantMap &container)
{
    const QUrl url = locationFor(container);
    if (!m_active || !FolderContents::localUrl(url)) return;
    const QString id = container.value(QStringLiteral("id")).toString();
    if (id.isEmpty()) return;
    for (const auto &value : std::as_const(m_containers)) {
        const auto pin = value.toMap();
        if (pin.value(QStringLiteral("id")).toString() != id || locationFor(pin) != url) continue;
        const auto mode = pin.value(QStringLiteral("memoryMode")).toString();
        if (mode != QLatin1String("afterOpen") && mode != QLatin1String("startup")) return;
        const bool alreadyOpened = (m_opened.value(id) == url);
        // Allow one explicit retry when a previously skipped root is opened
        // again (with no active check/listing already running for it).
        if (alreadyOpened && !m_skipped.contains(url)) return;
        if (m_checking == url || m_listing == url) return;
        if (m_skipped.contains(url)) {
            if (m_listers.contains(url)) return;
            m_skipped.remove(url);
        }
        m_opened.insert(id, url);
        sync();
        return;
    }
}

void FolderPrefetch::setContainers(const QVariantList &containers)
{
    if (m_containers == containers) return;
    QHash<QString, QUrl> pins;
    for (const auto &value : containers) {
        const auto pin = value.toMap();
        pins.insert(pin.value(QStringLiteral("id")).toString(), locationFor(pin));
    }
    m_opened.removeIf([&pins](auto it) { return pins.value(it.key()) != it.value(); });
    m_containers = containers;
    // A pending skip must still release its lister if a pin changes before
    // the queued sync. A subsequent edit can retry already released roots.
    m_skipped.removeIf([this](const QUrl &url) { return !m_listers.contains(url); });
    emit containersChanged();
    sync();
}

void FolderPrefetch::setActive(bool value)
{
    if (m_active == value) return;
    m_active = value;
    emit activeChanged();
    if (!value) {
        m_opened.clear();
        m_skipped.clear();
    }
    sync();
}

void FolderPrefetch::setDelay(int milliseconds)
{
    milliseconds = qMax(0, milliseconds);
    if (m_delay == milliseconds) return;
    m_delay = milliseconds;
    emit delayChanged();
}

int FolderPrefetch::remainingEntries() const
{
    int available = FolderContents::MaximumEntries;
    for (int count : m_counts) available -= count;
    return available;
}

void FolderPrefetch::sync()
{
    QList<QUrl> wanted;
    QStringList ready;
    bool startupPending = false;
    if (m_active) {
        for (const auto &value : std::as_const(m_containers)) {
            const auto pin = value.toMap();
            const auto mode = pin.value(QStringLiteral("memoryMode")).toString();
            if (mode != QLatin1String("startup") && mode != QLatin1String("afterOpen")) continue;
            if (mode == QLatin1String("startup") && !m_started) startupPending = true;
            const auto id = pin.value(QStringLiteral("id")).toString();
            const auto url = locationFor(pin);
            if (!(mode == QLatin1String("startup") && m_started) && m_opened.value(id) != url) continue;
            if (!FolderContents::localUrl(url) || m_skipped.contains(url)) continue;
            if (!wanted.contains(url)) {
                if (wanted.size() == MaximumLocations) continue;
                wanted.append(url);
            }
            if (m_listers.contains(url) && m_listing != url) ready.append(id);
        }
    }
    if (!startupPending) m_start.stop();
    else if (!m_start.isActive()) m_start.start(m_delay);
    for (const auto &url : m_listers.keys()) {
        if (!wanted.contains(url)) release(url);
    }
    if (m_slots != wanted) {
        m_slots = wanted;
        emit heldLocationsChanged();
    }
    if (m_readyIds != ready) {
        m_readyIds = ready;
        emit readyContainerIdsChanged();
    }
    startNext();
}

void FolderPrefetch::startNext()
{
    // Admit one root at a time in pin order against a shared entry budget.
    if (!m_checking.isEmpty() || !m_listing.isEmpty()) return;
    for (const auto &url : std::as_const(m_slots)) {
        if (m_listers.contains(url) || m_skipped.contains(url)) continue;
        m_checking = url;
        m_check.setFuture(QtConcurrent::run(folderSize, url.toLocalFile(), remainingEntries()));
        break;
    }
}

void FolderPrefetch::skip(const QUrl &url)
{
    if (m_skipped.contains(url)) return;
    m_skipped.insert(url);
    // Do not destroy a lister inside its own signal.
    QMetaObject::invokeMethod(this, [this] { sync(); }, Qt::QueuedConnection);
}

void FolderPrefetch::hold(const QUrl &url)
{
    auto *lister = new KCoreDirLister(this);
    lister->setAutoErrorHandlingEnabled(false);
    lister->setDelayedMimeTypes(true);
    // Only this background lister counts hidden entries. The popup filters them.
    lister->setShowHiddenFiles(true);
    lister->setAutoUpdate(true);
    m_listing = url;
    m_listers.insert(url, lister);
    m_counts.insert(url, 0);
    connect(lister, &KCoreDirLister::itemsAdded, this, [this, url](const QUrl &, const KFileItemList &items) {
        if (items.size() > remainingEntries()) skip(url);
        else m_counts[url] += int(items.size());
    });
    connect(lister, &KCoreDirLister::itemsDeleted, this, [this, url](const KFileItemList &items) {
        for (const auto &item : items) {
            if (item.url() == url) {
                skip(url);
                return;
            }
        }
        m_counts[url] = qMax(0, m_counts.value(url) - int(items.size()));
    });
    connect(lister, &KCoreDirLister::jobError, this, [this, url] { skip(url); });
    connect(lister, &KCoreDirLister::canceled, this, [this, url] { skip(url); });
    connect(lister, &KCoreDirLister::redirection, this, [this, url] { skip(url); });
    connect(lister, &KCoreDirLister::completed, this, [this, url] {
        if (m_listing != url) return;
        m_listing.clear();
        QMetaObject::invokeMethod(this, [this] { sync(); }, Qt::QueuedConnection);
    });
    if (!lister->openUrl(url)) skip(url);
    // openUrl clears the initial listing synchronously. A subsequent clear
    // invalidates the watched root, even if it had no visible children.
    connect(lister, &KCoreDirLister::clear, this, [this, url] { skip(url); });
}

void FolderPrefetch::release(const QUrl &url)
{
    if (m_listing == url) m_listing.clear();
    m_counts.remove(url);
    if (auto *lister = m_listers.take(url)) {
        lister->disconnect(this);
        lister->stop();
        lister->deleteLater();
    }
}
