// SPDX-License-Identifier: GPL-3.0-or-later
#include "folderprefetch.h"
#include "foldercontents.h"
#include <KCoreDirLister>
#include <QDir>
#include <QStandardPaths>

FolderPrefetch::FolderPrefetch(QObject *parent) : QObject(parent)
{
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
    if (!FolderContents::localUrl(url) || m_opened.contains(url)) return;
    m_opened.insert(url);
    sync();
}

void FolderPrefetch::setContainers(const QVariantList &containers)
{
    if (m_containers == containers) return;
    m_containers = containers;
    m_skipped.clear();
    emit containersChanged();
    sync();
}

void FolderPrefetch::setActive(bool value)
{
    if (m_active == value) return;
    m_active = value;
    emit activeChanged();
    if (value && !m_started) {
        m_start.start(m_delay);
        return;
    }
    if (!value) m_start.stop();
    sync();
}

void FolderPrefetch::setDelay(int milliseconds)
{
    milliseconds = qMax(0, milliseconds);
    if (m_delay == milliseconds) return;
    m_delay = milliseconds;
    emit delayChanged();
}

QList<QUrl> FolderPrefetch::heldLocations() const
{
    return m_listers.keys();
}

void FolderPrefetch::sync()
{
    QList<QUrl> wanted;
    if (m_active) {
        for (const auto &value : std::as_const(m_containers)) {
            const QVariantMap container = value.toMap();
            const QString mode = container.value(QStringLiteral("memoryMode")).toString();
            const QUrl url = locationFor(container);
            const bool held = (mode == QLatin1String("startup") && m_started)
                || ((mode == QLatin1String("afterOpen") || mode == QLatin1String("startup"))
                    && m_opened.contains(url));
            if (!held || !FolderContents::localUrl(url) || m_skipped.contains(url) || wanted.contains(url)) continue;
            wanted.append(url);
            if (wanted.size() == MaximumLocations) break;
        }
    }
    bool changed = false;
    for (const auto &url : m_listers.keys()) {
        if (!wanted.contains(url)) { release(url); changed = true; }
    }
    for (const auto &url : std::as_const(wanted)) {
        if (!m_listers.contains(url)) { hold(url); changed = true; }
    }
    if (changed) emit heldLocationsChanged();
}

void FolderPrefetch::hold(const QUrl &url)
{
    auto *lister = new KCoreDirLister;
    lister->setAutoErrorHandlingEnabled(false);
    lister->setDelayedMimeTypes(true);
    lister->setShowHiddenFiles(false);
    lister->setAutoUpdate(true);
    m_listers.insert(url, lister);
    m_counts.insert(url, 0);
    // A folder past the ceiling, or one that cannot be listed, is not worth
    // keeping: drop it after the signal returns, never inside it.
    auto skip = [this, url] {
        m_skipped.insert(url);
        QMetaObject::invokeMethod(this, [this] { sync(); }, Qt::QueuedConnection);
    };
    connect(lister, &KCoreDirLister::itemsAdded, this, [this, url, skip](const QUrl &, const KFileItemList &items) {
        int &count = m_counts[url];
        const bool wasOver = count > FolderContents::MaximumEntries;
        count += items.size();
        if (!wasOver && count > FolderContents::MaximumEntries) skip();
    });
    connect(lister, &KCoreDirLister::itemsDeleted, this, [this, url](const KFileItemList &items) {
        m_counts[url] = qMax(0, m_counts.value(url) - int(items.size()));
    });
    connect(lister, &KCoreDirLister::jobError, this, [skip](KIO::Job *) { skip(); });
    lister->openUrl(url);
}

void FolderPrefetch::release(const QUrl &url)
{
    m_counts.remove(url);
    if (auto *lister = m_listers.take(url)) {
        lister->disconnect(this);
        lister->stop();
        lister->deleteLater();
    }
}
