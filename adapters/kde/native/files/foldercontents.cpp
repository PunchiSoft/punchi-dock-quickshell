// SPDX-License-Identifier: GPL-3.0-or-later
#include "foldercontents.h"
#include <KDirLister>
#include <KIO/Job>
#include <QStandardPaths>
#include <QDir>
#include <QCollator>
#include <QDateTime>
#include <QSet>

namespace {
QSet<QString> xdgUserDirs()
{
    const QString home = QDir::cleanPath(QStandardPaths::writableLocation(QStandardPaths::HomeLocation));
    const QList<QStandardPaths::StandardLocation> locations = {
        QStandardPaths::DesktopLocation, QStandardPaths::DocumentsLocation,
        QStandardPaths::DownloadLocation, QStandardPaths::MusicLocation,
        QStandardPaths::MoviesLocation, QStandardPaths::PicturesLocation,
        QStandardPaths::PublicShareLocation, QStandardPaths::TemplatesLocation};
    QSet<QString> dirs;
    for (const auto location : locations) {
        const QString path = QStandardPaths::writableLocation(location);
        if (path.isEmpty()) continue;
        const QString clean = QDir::cleanPath(path);
        if (!home.isEmpty() && clean == home) continue;
        dirs.insert(clean);
    }
    return dirs;
}
}

class FolderContents::FolderSortModel : public KDirSortFilterProxyModel
{
public:
    explicit FolderSortModel(QObject *parent = nullptr) : KDirSortFilterProxyModel(parent) {}
    QString mode = QStringLiteral("modified");
    // Names the popup must skip. Filtering lives in the proxy so the model the
    // settings preview reads stays complete.
    void setHidden(const QSet<QString> &names)
    {
        if (hidden == names) return;
        beginFilterUpdate();
        hidden = names;
        endFilterUpdate();
    }
    // Home shows only the standard KDE/XDG user folders. The owner enables it
    // at the home root; entering a child directory clears the flag.
    void setStandardUserDirs(bool only, const QSet<QString> &dirs)
    {
        if (standardUserDirsOnly == only && standardUserDirs == dirs) return;
        beginFilterUpdate();
        standardUserDirsOnly = only;
        standardUserDirs = dirs;
        endFilterUpdate();
    }
protected:
    bool filterAcceptsRow(int row, const QModelIndex &parent) const override
    {
        if (!KDirSortFilterProxyModel::filterAcceptsRow(row, parent)) return false;
        if (hidden.isEmpty() && !standardUserDirsOnly) return true;
        const auto index = sourceModel()->index(row, 0, parent);
        const auto item = index.data(KDirModel::FileItemRole).value<KFileItem>();
        if (!item.isNull() && hidden.contains(item.text())) return false;
        if (!standardUserDirsOnly) return true;
        return !item.isNull() && item.isDir()
            && standardUserDirs.contains(QDir::cleanPath(item.url().toLocalFile()));
    }
    QSet<QString> hidden;
    QSet<QString> standardUserDirs;
    bool standardUserDirsOnly = false;

    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override
    {
        if (mode != QLatin1String("created")) return KDirSortFilterProxyModel::lessThan(left, right);
        const auto leftItem = left.data(KDirModel::FileItemRole).value<KFileItem>();
        const auto rightItem = right.data(KDirModel::FileItemRole).value<KFileItem>();
        const auto leftTime = leftItem.time(KFileItem::CreationTime);
        const auto rightTime = rightItem.time(KFileItem::CreationTime);
        if (leftTime != rightTime) return leftTime > rightTime;
        QCollator collator;
        collator.setNumericMode(true);
        return collator.compare(leftItem.text(), rightItem.text()) < 0;
    }
private:
    void beginFilterUpdate()
    {
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
        beginFilterChange();
#endif
    }
    void endFilterUpdate()
    {
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
        endFilterChange(Direction::Rows);
#else
        invalidateFilter();
#endif
    }
};

FolderContents::FolderContents(QObject *parent) : QIdentityProxyModel(parent)
{
    m_location = downloadsUrl();
    m_sorted = new FolderSortModel(this);
    m_sorted->setSourceModel(&m_directory);
    m_sorted->setSortFoldersFirst(false);
    m_standardUserDirs = xdgUserDirs();
    setSourceModel(m_sorted);
    setSortMode(QStringLiteral("modified"));
    updateStandardDirFilter();
    auto *lister = m_directory.dirLister();
    lister->setAutoErrorHandlingEnabled(false);
    lister->setDelayedMimeTypes(true);
    lister->setShowHiddenFiles(false);
    lister->setAutoUpdate(false);
    connect(lister, &KCoreDirLister::started, this, [this] {
        m_loading = true;
        m_error.clear();
        emit stateChanged();
    });
    connect(lister, qOverload<>(&KCoreDirLister::completed), this, [this] {
        m_loading = false;
        if (m_active && m_error.isEmpty())
            m_ready = true;
        m_listed = m_ready;
        emit stateChanged();
    });
    connect(lister, qOverload<>(&KCoreDirLister::canceled), this, [this] {
        m_loading = false;
        // A failed incremental update may only signal cancellation. Reload once
        // outside KIO's callback to clear stale rows and obtain the native error.
        if (m_active && m_listed) {
            m_listed = false;
            m_ready = false;
            m_loading = true;
            m_reloadPending = true;
            QMetaObject::invokeMethod(this, [this] {
                if (m_reloadPending && m_active) refresh();
            }, Qt::QueuedConnection);
        }
        emit stateChanged();
    });
    // Root removal can race a reopen. KIO clears the directory without a
    // completion signal in that case. Check its cached root after the clear.
    connect(lister, &KCoreDirLister::clear, this, [this, lister] {
        if (m_active && m_listed && lister->rootItem().isNull()) refresh();
    }, Qt::QueuedConnection);
    connect(lister, &KCoreDirLister::jobError, this, [this](KIO::Job *job) {
        m_error = job->errorString();
        m_loading = false;
        m_ready = false;
        m_listed = false;
        emit stateChanged();
    });
    // Stop the source once it has produced one row past the ceiling. A huge
    // directory or an accidental mount point must not keep every item and its
    // metadata in memory just because the view hides the excess rows.
    connect(&m_directory, &QAbstractItemModel::rowsInserted, this, [this] {
        if (!m_loading || m_directory.rowCount() <= MaximumEntries) return;
        if (auto *source = m_directory.dirLister()) {
            m_listed = false;
            source->stop();
            m_loading = false;
            if (m_active && m_error.isEmpty())
                m_ready = true;
            emit stateChanged();
        }
    });
    connect(this, &QAbstractItemModel::rowsInserted, this, &FolderContents::changed);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &FolderContents::changed);
    connect(this, &QAbstractItemModel::modelReset, this, &FolderContents::changed);
    connect(this, &QAbstractItemModel::layoutChanged, this, &FolderContents::changed);
    connect(this, &QAbstractItemModel::dataChanged, this, &FolderContents::changed);
}
void FolderContents::setHiddenEntries(const QStringList &names)
{
    // The stored list is untrusted input: bound it and drop anything that could
    // name a path instead of a sibling entry.
    QStringList bounded;
    for (const auto &name : names) {
        if (name.isEmpty() || name.size() > 200 || name == QLatin1String(".")
            || name == QLatin1String("..") || name.contains(QLatin1Char('/'))
            || name.contains(QLatin1Char('\\')))
            continue;
        if (!bounded.contains(name)) bounded.append(name);
        if (bounded.size() >= 2000) break;
    }
    if (bounded == m_hiddenEntries) return;
    m_hiddenEntries = bounded;
    m_sorted->setHidden(QSet<QString>(bounded.cbegin(), bounded.cend()));
    emit hiddenEntriesChanged();
}
void FolderContents::setSortMode(const QString &mode)
{
    if (mode != QLatin1String("name") && mode != QLatin1String("modified")
        && mode != QLatin1String("created") && mode != QLatin1String("kind")
        && mode != QLatin1String("size")) return;
    if (m_sortMode == mode) return;
    m_sortMode = mode;
    m_sorted->mode = mode;
    if (mode == QLatin1String("name")) m_sorted->sort(KDirModel::Name, Qt::AscendingOrder);
    else if (mode == QLatin1String("size")) m_sorted->sort(KDirModel::Size, Qt::DescendingOrder);
    else if (mode == QLatin1String("modified")) m_sorted->sort(KDirModel::ModifiedTime, Qt::DescendingOrder);
    else if (mode == QLatin1String("created")) m_sorted->sort(KDirModel::Name, Qt::AscendingOrder);
    else m_sorted->sort(KDirModel::Type, Qt::AscendingOrder);
    emit sortModeChanged();
}
QUrl FolderContents::downloadsUrl() const
{
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
}
QUrl FolderContents::homeUrl() const
{
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::HomeLocation));
}
QUrl FolderContents::urlForPath(const QString &path) const
{
    return QUrl::fromLocalFile(path);
}
void FolderContents::setStandardUserDirsOnly(bool value)
{
    if (m_standardUserDirsOnly == value) return;
    m_standardUserDirsOnly = value;
    updateStandardDirFilter();
    emit standardUserDirsOnlyChanged();
}
void FolderContents::updateStandardDirFilter()
{
    if (!m_sorted) return;
    m_sorted->setStandardUserDirs(m_standardUserDirsOnly && m_location == homeUrl(),
        m_standardUserDirs);
}
bool FolderContents::localUrl(const QUrl &url)
{
    return url.isValid() && url.isLocalFile() && url.host().isEmpty()
        && QDir::isAbsolutePath(url.toLocalFile()) && !url.hasQuery() && !url.hasFragment();
}
void FolderContents::setLocation(const QUrl &url)
{
    if (!localUrl(url) || url == m_location) return;
    m_location = url;
    m_listed = false;
    updateStandardDirFilter();
    emit locationChanged();
    if (m_active) refresh();
}
void FolderContents::scheduleClear()
{
    m_listed = false;
    const quint64 generation = ++m_clearGeneration;
    QMetaObject::invokeMethod(this, [this, generation] {
        if (generation != m_clearGeneration || m_active || m_keepRows) return;
        m_directory.dirLister()->clear();
        changed();
    }, Qt::QueuedConnection);
}
void FolderContents::setActive(bool value)
{
    if (m_active == value) return;
    m_active = value;
    m_directory.dirLister()->setAutoUpdate(value);
    if (value) refresh();
    else {
        m_directory.dirLister()->stop();
        m_loading = false;
        m_ready = false;
        if (!m_keepRows) scheduleClear();
        emit stateChanged();
    }
    emit activeChanged();
}
void FolderContents::setKeepRows(bool value)
{
    if (m_keepRows == value) return;
    m_keepRows = value;
    emit keepRowsChanged();
    if (!m_keepRows && !m_active && m_listed) scheduleClear();
}
void FolderContents::refresh()
{
    ++m_clearGeneration;
    m_reloadPending = false;
    auto *lister = m_directory.dirLister();
    // A watcher can drop the directory while leaving its URL on the lister.
    if (m_keepRows && m_listed && lister->url() == m_location && !lister->rootItem().isNull()) {
        m_error.clear();
        m_ready = true;
        emit stateChanged();
        lister->updateDirectory(m_location);
        return;
    }
    m_listed = false;
    lister->stop();
    m_error.clear();
    m_loading = true;
    m_ready = false;
    emit stateChanged();
    // Reload never shows a stale closed-folder cache. When FolderPrefetch holds
    // this folder, KIO first emits the rows it already has and then re-reads
    // the folder in the background, so the popup still fills at once.
    m_directory.openUrl(m_location, KDirModel::Reload);
}
void FolderContents::changed() { ++m_revision; emit entriesChanged(); }
QHash<int, QByteArray> FolderContents::roleNames() const
{
    return {{EntryUrl, "entryUrl"}, {EntryName, "entryName"}, {EntryIcon, "entryIcon"},
            {Directory, "directory"}, {Description, "description"}};
}
int FolderContents::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    // The source lister still owns every row, but a view never publishes more
    // than the ceiling and so never asks for their icons or delegates.
    return qMin(QIdentityProxyModel::rowCount(parent), MaximumEntries);
}
QVariant FolderContents::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= count()) return {};
    const auto item = QIdentityProxyModel::data(index, KDirModel::FileItemRole).value<KFileItem>();
    if (item.isNull()) return {};
    switch (role) {
    case EntryUrl: return item.url();
    case EntryName: return item.text();
    case EntryIcon: {
        const auto icon = item.iconName();
        const QUrl iconUrl(icon);
        if (iconUrl.scheme().isEmpty() || localUrl(iconUrl)) return icon;
        return item.currentMimeType().iconName();
    }
    case Directory: return item.isDir();
    case Description: return item.mimeComment();
    default: return QIdentityProxyModel::data(index, role);
    }
}
QVariantMap FolderContents::get(int row) const
{
    if (row < 0 || row >= count()) return {};
    QVariantMap result;
    const auto item = index(row, 0);
    const auto roles = roleNames();
    for (auto it = roles.begin(); it != roles.end(); ++it)
        result.insert(QString::fromUtf8(it.value()), data(item, it.key()));
    return result;
}
int FolderContents::indexOfUrl(const QUrl &url) const
{
    const auto original = m_directory.indexForUrl(url);
    return original.isValid() ? m_sorted->mapFromSource(original).row() : -1;
}
KFileItem FolderContents::itemForUrl(const QUrl &url) const
{
    if (!m_active || !localUrl(url) || indexOfUrl(url) < 0) return {};
    return m_directory.dirLister()->findByUrl(url);
}

FolderEntriesModel::FolderEntriesModel(QObject *parent) : QConcatenateTablesProxyModel(parent)
{
    m_action.setItemRoleNames(roleNames());
    auto *row = new QStandardItem;
    row->setData(QUrl(), FolderContents::EntryUrl);
    row->setData(QString(), FolderContents::EntryName);
    row->setData(QStringLiteral("folder-open"), FolderContents::EntryIcon);
    row->setData(false, FolderContents::Directory);
    row->setData(QString(), FolderContents::Description);
    m_action.appendRow(row);
    addSourceModel(&m_action);
}
void FolderEntriesModel::setContents(FolderContents *contents)
{
    if (m_contents == contents) return;
    if (m_contents) removeSourceModel(m_contents);
    removeSourceModel(&m_action);
    m_contents = contents;
    if (contents) addSourceModel(contents);
    addSourceModel(&m_action);
    emit contentsChanged();
}
QHash<int, QByteArray> FolderEntriesModel::roleNames() const
{
    return {{FolderContents::EntryUrl, "entryUrl"}, {FolderContents::EntryName, "entryName"},
            {FolderContents::EntryIcon, "entryIcon"}, {FolderContents::Directory, "directory"},
            {FolderContents::Description, "description"}, {LocationAction, "locationAction"}};
}
QVariant FolderEntriesModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= liveRowCount()) return {};
    if (role == LocationAction) return index.row() == (m_contents ? m_contents->count() : 0);
    return QConcatenateTablesProxyModel::data(index, role);
}

int FolderEntriesModel::liveRowCount() const
{
    return (m_contents ? m_contents->rowCount() : 0) + m_action.rowCount();
}

QModelIndex FolderEntriesModel::index(int row, int column, const QModelIndex &parent) const
{
    // Qt Quick asks for a row while it applies a model change, so the listing
    // can already have fewer rows than the concatenated proxy still counts.
    // The base implementation then dereferences the missing source model.
    if (!hasIndex(row, column, parent) || row >= liveRowCount()) return {};
    return QConcatenateTablesProxyModel::index(row, column, parent);
}
