// SPDX-License-Identifier: GPL-3.0-or-later
#include "desktoplauncher.h"
#include "desktopentry.h"
#include "recentdocuments.h"
#include <KApplicationTrader>

#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KIO/CopyJob>
#include <KIO/OpenFileManagerWindowJob>
#include <KProtocolManager>
#include <QMimeDatabase>
#include <QStorageInfo>
#include <KWaylandExtras>
#include <kwindowsystem_version.h>
#include <algorithm>
#include <memory>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTimer>
#include <QStandardPaths>
#include <QFileInfo>
#include <QDir>
#include <QProcess>
#include <QSet>

void DesktopLauncher::setActivationItem(QQuickItem *item)
{
    if (m_activationItem == item) return;
    m_activationItem = item;
    emit activationItemChanged();
}

KService::Ptr DesktopLauncher::resolve(const QString &desktopId) const
{
    return resolveDesktopApplication(desktopId);
}

bool DesktopLauncher::canLaunchNewWindow(const QString &desktopId) const
{
    const auto service = resolve(desktopId);
    if (!service || service->noDisplay() || service->property<bool>(QStringLiteral("SingleMainWindow"))
        || service->property<bool>(QStringLiteral("X-GNOME-SingleWindow"))) return false;
    for (const auto &action : service->actions()) {
        if ((action.name().startsWith(QLatin1String("new"), Qt::CaseInsensitive)
                && action.name().endsWith(QLatin1String("window"), Qt::CaseInsensitive))
            || action.name() == QLatin1String("WindowNew")) return false;
    }
    return true;
}

bool DesktopLauncher::canEditApplication(const QString &desktopId) const
{
    const auto service = resolve(desktopId);
    return service && service->isApplication()
        && KService::serviceByDesktopName(QStringLiteral("org.kde.kmenuedit"));
}

bool DesktopLauncher::editApplication(const QString &desktopId)
{
    const auto service = resolve(desktopId);
    const auto editor = KService::serviceByDesktopName(QStringLiteral("org.kde.kmenuedit"));
    if (!service || !service->isApplication() || !editor || editor->exec().isEmpty()) return false;
    // Kicker passes the menu id, and collapses the editor tree when the entry
    // has none. KMenuEdit receives it as one argument, never through a shell.
    const auto menuId = service->menuId().isEmpty() ? QStringLiteral("/") : service->menuId();
    auto *job = new KIO::CommandLauncherJob(editor->exec(), {menuId}, this);
    job->setDesktopName(editor->desktopEntryName());
    job->setUiDelegate(nullptr);
    job->start();
    return true;
}

bool DesktopLauncher::openRecent(RecentDocuments *documents, const QString &resource)
{
    if (!documents) return false;
    const auto index = documents->indexForResource(resource);
    if (!index.isValid()) return false;
    if (documents->acrossApplications()) {
        const auto service = KApplicationTrader::preferredService(documents->mimeType(index));
        return service && enqueue(service, service->storageId(), {}, {RecentDocuments::documentUrl(resource)});
    }
    auto service = resolve(documents->desktopId());
    if (!service) return false;
    const auto mime = documents->mimeType(index);
    if (!mime.isEmpty() && mime != QLatin1String("application/octet-stream") && !service->hasMimeType(mime))
        service = KApplicationTrader::preferredService(mime);
    return enqueue(service, documents->desktopId(), {}, {RecentDocuments::documentUrl(resource)});
}

bool DesktopLauncher::openPlace(FilePlaces *places, const QString &resource)
{
    if (!places) return false;
    const auto service = resolve(places->desktopId());
    const auto url = places->urlForResource(resource);
    if (!service || !service->categories().contains(QStringLiteral("FileManager")) || url.isEmpty()) return false;
    return enqueue(service, places->desktopId(), {}, {url});
}

bool DesktopLauncher::openTrash()
{
    const auto service = KApplicationTrader::preferredService(QStringLiteral("inode/directory"));
    return service && enqueue(service, service->storageId(), {}, {QUrl(QStringLiteral("trash:/"))});
}

bool DesktopLauncher::openStandardLocation(QStandardPaths::StandardLocation standardLocation)
{
    const auto location = QUrl::fromLocalFile(QStandardPaths::writableLocation(standardLocation));
    const auto service = KApplicationTrader::preferredService(QStringLiteral("inode/directory"));
    return FolderContents::localUrl(location) && service && enqueue(service, service->storageId(), {}, {location});
}

bool DesktopLauncher::openDownloads()
{
    return openStandardLocation(QStandardPaths::DownloadLocation);
}

bool DesktopLauncher::openHome()
{
    return openStandardLocation(QStandardPaths::HomeLocation);
}

bool DesktopLauncher::openFolderUrl(FolderContents *contents, const QUrl &url)
{
    if (!contents || !contents->active() || !FolderContents::localUrl(url)) return false;
    QString mime;
    if (url == contents->location()) mime = QStringLiteral("inode/directory");
    else {
        const auto item = contents->itemForUrl(url);
        if (item.isNull()) return false;
        mime = item.mimetype();
    }
    const auto service = KApplicationTrader::preferredService(mime);
    return service && enqueue(service, service->storageId(), {}, {url});
}

bool DesktopLauncher::openFolderLocation(const QUrl &url)
{
    if (!FolderContents::localUrl(url) || !QFileInfo(url.toLocalFile()).isDir()) return false;
    const auto service = KApplicationTrader::preferredService(QStringLiteral("inode/directory"));
    return service && enqueue(service, service->storageId(), {}, {url});
}

bool DesktopLauncher::openFolderPath(const QString &path)
{
    if (!QDir::isAbsolutePath(path)) return false;
    return openFolderLocation(QUrl::fromLocalFile(QDir::cleanPath(path)));
}

QVariantList DesktopLauncher::actions(const QString &desktopId) const
{
    QVariantList result;
    const auto service = resolve(desktopId);
    if (!service) return result;
    for (const auto &action : service->actions()) {
        if (action.noDisplay() || action.isSeparator() || action.name().isEmpty() || action.exec().isEmpty()) continue;
        result.append(QVariantMap{{QStringLiteral("actionId"), action.name()},
            {QStringLiteral("name"), action.text()}, {QStringLiteral("icon"), action.icon()}});
    }
    return result;
}

bool DesktopLauncher::launch(const QString &desktopId)
{
    return enqueue(resolve(desktopId), desktopId);
}

bool DesktopLauncher::launchAction(const QString &desktopId, const QString &actionId)
{
    const auto service = resolve(desktopId);
    if (!service || actionId.isEmpty()) return false;
    for (const auto &action : service->actions()) {
        if (action.name() == actionId && !action.noDisplay() && !action.isSeparator() && !action.exec().isEmpty())
            return enqueue(service, desktopId, action);
    }
    return false;
}

bool DesktopLauncher::enqueue(const KService::Ptr &service, const QString &desktopId, const KServiceAction &action,
    const QList<QUrl> &urls, bool highlight)
{
    if (!service || m_pending >= 16) return false;

    const bool wayland = QGuiApplication::platformName() == QLatin1String("wayland");
    QWindow *window = m_activationItem ? m_activationItem->window() : nullptr;
    if (wayland && (!window || !window->isVisible())) return false;
    ++m_pending;
    if (!wayland) {
        startJob(service, desktopId, {}, action, urls, highlight);
        return true;
    }

    // Capture the input serial synchronously inside the user's activation handler.
    const quint32 serial = KWaylandExtras::lastInputSerial(window);
#if KWINDOWSYSTEM_VERSION >= QT_VERSION_CHECK(6, 19, 0)
    auto *watcher = new QFutureWatcher<QString>(this);
    auto *timeout = new QTimer(watcher);
    timeout->setSingleShot(true);
    connect(timeout, &QTimer::timeout, this, [this, watcher, desktopId] {
        disconnect(watcher, nullptr, this, nullptr);
        watcher->deleteLater();
        --m_pending;
        emit launchFinished(desktopId, false, QStringLiteral("Wayland activation request timed out"));
    });
    connect(watcher, &QFutureWatcher<QString>::finished, this, [this, watcher, timeout, service, desktopId, action, urls, highlight] {
        timeout->stop();
        const QString token = !watcher->future().isCanceled() && watcher->future().resultCount() > 0
            ? watcher->result() : QString();
        watcher->deleteLater();
        if (token.isEmpty()) {
            --m_pending;
            emit launchFinished(desktopId, false, QStringLiteral("Wayland activation token was unavailable"));
            return;
        }
        startJob(service, desktopId, token.toUtf8(), action, urls, highlight);
    });
    timeout->start(2000);
    watcher->setFuture(KWaylandExtras::xdgActivationToken(window, serial, service->desktopEntryName()));
#else
    auto *timeout = new QTimer(this);
    timeout->setSingleShot(true);
    auto connection = std::make_shared<QMetaObject::Connection>();
    auto cleanup = [this, timeout, connection] {
        timeout->stop();
        timeout->deleteLater();
        QObject::disconnect(*connection);
    };
    *connection = connect(KWaylandExtras::self(), &KWaylandExtras::xdgActivationTokenArrived, this,
        [this, cleanup, service, desktopId, action, urls, highlight, serial](int arrivedSerial, const QString &token) {
            if (serial != 0 && static_cast<quint32>(arrivedSerial) != serial) return;
            cleanup();
            if (token.isEmpty()) {
                --m_pending;
                emit launchFinished(desktopId, false, QStringLiteral("Wayland activation token was unavailable"));
                return;
            }
            startJob(service, desktopId, token.toUtf8(), action, urls, highlight);
        });
    connect(timeout, &QTimer::timeout, this, [this, cleanup, desktopId] {
        cleanup();
        --m_pending;
        emit launchFinished(desktopId, false, QStringLiteral("Wayland activation request timed out"));
    });
    timeout->start(2000);
    KWaylandExtras::requestXdgActivationToken(window, serial, service->desktopEntryName());
#endif
    return true;
}

void DesktopLauncher::startJob(const KService::Ptr &service, const QString &desktopId,
    const QByteArray &token, const KServiceAction &action, const QList<QUrl> &urls, bool highlight)
{
    const auto finish = [this, desktopId](KJob *finished) {
        --m_pending;
        emit launchFinished(desktopId, finished->error() == 0, finished->errorString());
    };
    if (highlight) {
        auto *job = new KIO::OpenFileManagerWindowJob(this);
        job->setHighlightUrls(urls);
        job->setStartupId(token);
        connect(job, &KJob::result, this, finish);
        job->start();
        return;
    }
    auto *job = action.name().isEmpty() ? new KIO::ApplicationLauncherJob(service, this)
        : new KIO::ApplicationLauncherJob(action, this);
    job->setUiDelegate(nullptr);
    if (!urls.isEmpty()) job->setUrls(urls);
    if (!token.isEmpty()) job->setStartupId(token);
    connect(job, &KJob::result, this, finish);
    job->start();
}

constexpr int kMaxDropUrls = 256;

QList<QUrl> DesktopLauncher::toUrls(const QVariantList &values)
{
    if (values.isEmpty() || values.size() > kMaxDropUrls) return {};
    QList<QUrl> urls;
    urls.reserve(values.size());
    for (const auto &value : values) {
        if (value.metaType().id() != QMetaType::QUrl) return {};
        const QUrl url = value.toUrl();
        if (!url.isValid() || url.isEmpty()) return {};
        urls.append(url);
    }
    return urls;
}

static bool execAcceptsFiles(const QString &exec)
{
    for (int i = 0; i + 1 < exec.size(); ++i) {
        if (exec.at(i) != QLatin1Char('%')) continue;
        const QChar next = exec.at(i + 1);
        // "%%" is a literal percent in the Desktop Entry specification.
        if (next == QLatin1Char('%')) { ++i; continue; }
        if (next == QLatin1Char('f') || next == QLatin1Char('F')
            || next == QLatin1Char('u') || next == QLatin1Char('U'))
            return true;
    }
    return false;
}

// The whole command without field codes. Comparing only the first word would
// make every Flatpak ("flatpak run ...") or "env ..." entry look like the same
// program and accept each other's file types.
static QStringList commandOf(const QString &exec)
{
    QStringList command;
    for (const auto &argument : QProcess::splitCommand(exec)) {
        if (argument.size() == 2 && argument.startsWith(QLatin1Char('%'))) continue;
        command.append(argument);
    }
    return command;
}

// A file operation runs without a dialog: report its failure instead of losing it.
static void warnOnFailure(DesktopLauncher *launcher, KJob *job, const char *operation)
{
    const QPointer<DesktopLauncher> alive(launcher);
    const QString op = QString::fromLatin1(operation);
    QObject::connect(job, &KJob::result, job, [alive, op](KJob *finished) {
        if (finished->error() && finished->error() != KIO::ERR_USER_CANCELED) {
            qWarning().noquote() << "Punchi Dock Quickshell:" << op << "failed:" << finished->errorString();
            if (alive) emit alive->fileOperationFailed(op, finished->errorString());
        }
    });
}

static bool isFileManager(const KService::Ptr &service)
{
    return service->categories().contains(QStringLiteral("FileManager"));
}

QStringList DesktopLauncher::openableDesktopIds(
    const QStringList &desktopIds, const QVariantList &values) const
{
    const auto urls = toUrls(values);
    if (urls.isEmpty() || desktopIds.isEmpty() || desktopIds.size() > kMaxDropUrls) return {};

    // Compute unique MIME types and listing capability once per drag instead of
    // repeating disk/database lookups for every dock item.
    const bool allListable = std::all_of(urls.cbegin(), urls.cend(),
        [](const QUrl &url) { return KProtocolManager::supportsListing(url); });
    QMimeDatabase database;
    QList<QMimeType> uniqueMimes;
    QSet<QString> seenMimes;
    for (const auto &url : urls) {
        const auto mime = url.isLocalFile() ? database.mimeTypeForFile(url.toLocalFile())
                                            : database.mimeTypeForUrl(url);
        if (!seenMimes.contains(mime.name())) {
            seenMimes.insert(mime.name());
            uniqueMimes.append(mime);
        }
    }
    QHash<QString, QList<QStringList>> auxiliaryCommandsByMime;
    auto hiddenCommandsForMime = [&auxiliaryCommandsByMime](const QString &mimeName) -> const QList<QStringList> & {
        auto it = auxiliaryCommandsByMime.constFind(mimeName);
        if (it != auxiliaryCommandsByMime.cend()) return it.value();
        QList<QStringList> commands;
        for (const auto &other : KApplicationTrader::queryByMimeType(mimeName)) {
            if (!other->noDisplay()) continue;
            const QStringList cmd = commandOf(other->exec());
            if (!cmd.isEmpty()) commands.append(cmd);
        }
        return auxiliaryCommandsByMime.insert(mimeName, commands).value();
    };

    QStringList acceptedIds;
    for (const QString &desktopId : desktopIds) {
        const auto service = resolve(desktopId);
        if (!service || !execAcceptsFiles(service->exec())) continue;
        if (isFileManager(service)) {
            if (allListable) acceptedIds.append(desktopId);
            continue;
        }
        const auto accepted = service->mimeTypes();
        if (accepted.isEmpty()) continue;
        const QStringList command = commandOf(service->exec());
        bool supportsAll = true;
        for (const auto &mime : std::as_const(uniqueMimes)) {
            bool supported = false;
            for (const auto &name : accepted) {
                if (name == QLatin1String("all/all") || name == QLatin1String("all/allfiles")
                    || name == QLatin1String("application/octet-stream") || mime.inherits(name)) {
                    supported = true;
                    break;
                }
            }
            // Some applications (Okular) declare their types in hidden auxiliary
            // entries that run the same command: accept those too.
            if (!supported && !command.isEmpty()) {
                for (const auto &auxCommand : hiddenCommandsForMime(mime.name())) {
                    if (auxCommand == command) {
                        supported = true;
                        break;
                    }
                }
            }
            if (!supported) {
                supportsAll = false;
                break;
            }
        }
        if (supportsAll) acceptedIds.append(desktopId);
    }
    return acceptedIds;
}

bool DesktopLauncher::canOpenUrls(const QString &desktopId, const QVariantList &values) const
{
    return !openableDesktopIds({desktopId}, values).isEmpty();
}

bool DesktopLauncher::openUrls(const QString &desktopId, const QVariantList &values)
{
    if (!canOpenUrls(desktopId, values)) return false;
    const auto service = resolve(desktopId);
    auto urls = toUrls(values);
    const auto isFolder = [](const QUrl &url) { return url.isLocalFile() && QFileInfo(url.toLocalFile()).isDir(); };
    if (!isFileManager(service) || std::all_of(urls.cbegin(), urls.cend(), isFolder))
        return enqueue(service, desktopId, {}, urls);
    // A file manager would try to open a file as a folder. KIO's highlight job
    // only talks to the default one; any other gets the containing folders.
    const auto preferred = KApplicationTrader::preferredService(QStringLiteral("inode/directory"));
    if (preferred && preferred->storageId() == service->storageId())
        return enqueue(service, desktopId, {}, urls, true);
    QList<QUrl> folders;
    for (const auto &url : std::as_const(urls)) {
        const QUrl folder = isFolder(url) ? url : url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
        if (!folders.contains(folder)) folders.append(folder);
    }
    return enqueue(service, desktopId, {}, folders);
}

bool DesktopLauncher::canTrashUrls(const QVariantList &values) const
{
    const auto urls = toUrls(values);
    if (urls.isEmpty()) return false;
    for (const auto &url : urls) {
        // Only existing local files; anything already under trash:/ is rejected.
        if (!url.isLocalFile() || !QFileInfo::exists(url.toLocalFile())) return false;
    }
    return true;
}

bool DesktopLauncher::trashUrls(const QVariantList &values)
{
    if (!canTrashUrls(values)) return false;
    warnOnFailure(this, KIO::trash(toUrls(values)), "move to trash");
    return true;
}

bool DesktopLauncher::canTransferUrls(const QVariantList &values, const QUrl &destination) const
{
    const auto urls = toUrls(values);
    if (urls.isEmpty() || !destination.isLocalFile() || !QFileInfo(destination.toLocalFile()).isDir())
        return false;
    // Canonical paths, so a symlink cannot hide a folder dropped into itself.
    const QString target = QFileInfo(destination.toLocalFile()).canonicalFilePath();
    if (target.isEmpty()) return false;
    bool anyElsewhere = false;
    for (const auto &url : urls) {
        if (!url.isValid() || !url.isLocalFile()) return false;
        const QFileInfo info(url.toLocalFile());
        const QString source = info.canonicalFilePath();
        if (source.isEmpty()) return false;
        // A folder cannot be copied into itself (handle "/" without producing "//").
        const QString sourcePrefix = source.endsWith(QLatin1Char('/')) ? source : source + QLatin1Char('/');
        if (target == source || target.startsWith(sourcePrefix)) return false;
        if (QFileInfo(info.absolutePath()).canonicalFilePath() != target) anyElsewhere = true;
    }
    return anyElsewhere;
}

QUrl DesktopLauncher::folderUrl(const QString &containerId, const QString &path) const
{
    if (!path.isEmpty()) return QDir::isAbsolutePath(path) ? QUrl::fromLocalFile(QDir::cleanPath(path)) : QUrl();
    if (containerId == QLatin1String("home"))
        return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::HomeLocation));
    if (containerId == QLatin1String("downloads"))
        return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
    return {};
}

bool DesktopLauncher::transferUrls(const QVariantList &values, const QUrl &destination)
{
    if (!canTransferUrls(values, destination)) return false;
    const auto urls = toUrls(values);
    // Move within one known filesystem; copy across filesystems or when rootPath is unknown.
    const QString target = QStorageInfo(destination.toLocalFile()).rootPath();
    bool copy = target.isEmpty();
    if (!copy) {
        for (const auto &url : urls) {
            const QString sourceRoot = QStorageInfo(url.toLocalFile()).rootPath();
            if (!url.isLocalFile() || sourceRoot.isEmpty() || sourceRoot != target) { copy = true; break; }
        }
    }
    KIO::CopyJob *job = copy ? KIO::copy(urls, destination) : KIO::move(urls, destination);
    // An existing name gets a new one ("file (1).txt"); nothing is overwritten.
    job->setAutoRename(true);
    warnOnFailure(this, job, copy ? "copy" : "move");
    return true;
}
