// SPDX-License-Identifier: GPL-3.0-or-later
#include "folderactions.h"

#include <KJob>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <kio/copyjob.h>
#include <kio/mkdirjob.h>
#include <kio/simplejob.h>

namespace {
const QString kFileManagerService = QStringLiteral("org.freedesktop.FileManager1");
const QString kFileManagerPath = QStringLiteral("/org/freedesktop/FileManager1");
const QString kFileManagerInterface = QStringLiteral("org.freedesktop.FileManager1");
constexpr int kFileManagerTimeoutMs = 3000;

bool localUrl(const QUrl &url)
{
    return url.isValid() && url.isLocalFile() && !url.toLocalFile().isEmpty();
}

bool validName(const QString &name)
{
    const QString trimmed = name.trimmed();
    return !trimmed.isEmpty() && trimmed != QLatin1String(".")
        && trimmed != QLatin1String("..") && !trimmed.contains(QLatin1Char('/'))
        && !trimmed.contains(QChar::Null);
}

QUrl childUrl(const QUrl &parent, const QString &name)
{
    return QUrl::fromLocalFile(QDir(parent.toLocalFile()).filePath(name.trimmed()));
}

QUrl parentUrl(const QUrl &item)
{
    return QUrl::fromLocalFile(QFileInfo(item.toLocalFile()).absolutePath());
}
} // namespace

FolderActions::FolderActions(QObject *parent)
    : QObject(parent)
{
}

bool FolderActions::dolphinAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("dolphin")).isEmpty();
}

bool FolderActions::arkAvailable() const
{
    return !QStandardPaths::findExecutable(QStringLiteral("ark")).isEmpty();
}

void FolderActions::beginPending()
{
    ++m_pending;
    if (m_pending == 1) emit busyChanged();
}

void FolderActions::endPending()
{
    if (m_pending == 0) return;
    --m_pending;
    if (m_pending == 0) emit busyChanged();
}

void FolderActions::trackJob(const QString &operation, KJob *job,
    std::function<void()> onSuccess)
{
    if (!job) { reportFailure(operation); return; }
    beginPending();
    connect(job, &KJob::result, this, [this, operation, onSuccess = std::move(onSuccess)](KJob *finished) {
        const QString error = finished->error() == 0 ? QString()
            : finished->errorText();
        if (error != m_lastError) {
            m_lastError = error;
            emit lastErrorChanged();
        }
        if (finished->error() == 0 && onSuccess) onSuccess();
        endPending();
        emit operationFinished(operation, finished->error() == 0, error);
    });
}

void FolderActions::reportFailure(const QString &operation)
{
    emit operationFinished(operation, false, QString());
}

void FolderActions::reportProcessResult(const QString &operation, bool started)
{
    if (!started) { reportFailure(operation); return; }
    if (!m_lastError.isEmpty()) {
        m_lastError.clear();
        emit lastErrorChanged();
    }
    emit operationFinished(operation, true, QString());
}

bool FolderActions::launchDolphin(const QString &program, const QStringList &arguments,
    const QString &operation)
{
    const QString executable = QStandardPaths::findExecutable(program);
    if (executable.isEmpty()) { reportFailure(operation); return false; }
    const bool started = QProcess::startDetached(executable, arguments);
    reportProcessResult(operation, started);
    return started;
}

bool FolderActions::openInDolphin(const QUrl &location)
{
    if (!localUrl(location)) { reportFailure(QStringLiteral("open")); return false; }
    return launchDolphin(QStringLiteral("dolphin"),
        {location.toLocalFile()}, QStringLiteral("open"));
}

bool FolderActions::openInNewDolphinWindow(const QUrl &location)
{
    if (!localUrl(location)) { reportFailure(QStringLiteral("open-new-window")); return false; }
    return launchDolphin(QStringLiteral("dolphin"),
        {QStringLiteral("--new-window"), location.toLocalFile()},
        QStringLiteral("open-new-window"));
}

void FolderActions::callFileManager(const QString &method, const QUrl &url)
{
    const QString operation = method == QLatin1String("ShowItemProperties")
        ? QStringLiteral("properties") : QStringLiteral("reveal");
    if (!localUrl(url)) { reportFailure(operation); return; }
    QDBusMessage message = QDBusMessage::createMethodCall(kFileManagerService,
        kFileManagerPath, kFileManagerInterface, method);
    message << QStringList{url.toString()} << QString();
    beginPending();
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::sessionBus().asyncCall(message, kFileManagerTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, operation, watcher](QDBusPendingCallWatcher *call) {
            const QString error = call->isError() ? call->error().message() : QString();
            if (error != m_lastError) {
                m_lastError = error;
                emit lastErrorChanged();
            }
            endPending();
            emit operationFinished(operation, !call->isError(), error);
            watcher->deleteLater();
        });
}

bool FolderActions::revealInDolphin(const QUrl &itemUrl)
{
    callFileManager(QStringLiteral("ShowItems"), itemUrl);
    return localUrl(itemUrl);
}

bool FolderActions::showProperties(const QUrl &itemUrl)
{
    callFileManager(QStringLiteral("ShowItemProperties"), itemUrl);
    return localUrl(itemUrl);
}

bool FolderActions::newFolder(const QUrl &parent, const QString &name)
{
    if (!localUrl(parent) || !validName(name)) {
        reportFailure(QStringLiteral("new-folder"));
        return false;
    }
    const QUrl target = childUrl(parent, name);
    if (QFileInfo::exists(target.toLocalFile())) {
        reportFailure(QStringLiteral("new-folder"));
        return false;
    }
    trackJob(QStringLiteral("new-folder"), KIO::mkdir(target));
    return true;
}

bool FolderActions::rename(const QUrl &itemUrl, const QString &name)
{
    if (!localUrl(itemUrl) || !validName(name)) {
        reportFailure(QStringLiteral("rename"));
        return false;
    }
    const QUrl target = childUrl(parentUrl(itemUrl), name);
    if (target.toLocalFile() == itemUrl.toLocalFile()) return true;
    if (QFileInfo::exists(target.toLocalFile())) {
        reportFailure(QStringLiteral("rename"));
        return false;
    }
    trackJob(QStringLiteral("rename"), KIO::rename(itemUrl, target));
    return true;
}

QString FolderActions::duplicateName(const QFileInfo &info) const
{
    const QString base = info.completeBaseName();
    const QString suffix = info.suffix();
    const QDir directory = info.absoluteDir();
    for (int attempt = 1; attempt <= 1000; ++attempt) {
        const QString name = attempt == 1
            ? base + QStringLiteral(" copy")
            : base + QStringLiteral(" copy (%1)").arg(attempt);
        const QString candidate = directory.filePath(suffix.isEmpty()
            ? name : name + QLatin1Char('.') + suffix);
        if (!QFileInfo::exists(candidate)) return candidate;
    }
    return QString();
}

QString FolderActions::linkName(const QFileInfo &info) const
{
    const QString base = info.completeBaseName();
    const QString suffix = info.suffix();
    const QDir directory = info.absoluteDir();
    for (int attempt = 1; attempt <= 1000; ++attempt) {
        const QString name = attempt == 1
            ? base + QStringLiteral(" (link)")
            : base + QStringLiteral(" (link %1)").arg(attempt);
        const QString candidate = directory.filePath(suffix.isEmpty()
            ? name : name + QLatin1Char('.') + suffix);
        if (!QFileInfo::exists(candidate) && !QFileInfo(candidate).isSymLink())
            return candidate;
    }
    return QString();
}

bool FolderActions::allLocal(const QList<QUrl> &itemUrls) const
{
    if (itemUrls.isEmpty()) return false;
    for (const QUrl &url : itemUrls) {
        if (!localUrl(url)) return false;
    }
    return true;
}

void FolderActions::setClipboard(const QList<QUrl> &itemUrls, bool cut)
{
    m_clipboard = itemUrls;
    m_clipboardCut = cut;
    emit clipboardChanged();
}

void FolderActions::clearClipboard()
{
    if (m_clipboard.isEmpty()) return;
    m_clipboard.clear();
    m_clipboardCut = false;
    emit clipboardChanged();
}

bool FolderActions::duplicate(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("duplicate")); return false; }
    bool started = false;
    for (const QUrl &itemUrl : itemUrls) {
        const QString name = duplicateName(QFileInfo(itemUrl.toLocalFile()));
        if (name.isEmpty()) continue;
        trackJob(QStringLiteral("duplicate"),
            KIO::copy(itemUrl, QUrl::fromLocalFile(name)));
        started = true;
    }
    if (!started) reportFailure(QStringLiteral("duplicate"));
    return started;
}

bool FolderActions::createLink(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("link")); return false; }
    bool started = false;
    for (const QUrl &itemUrl : itemUrls) {
        const QString name = linkName(QFileInfo(itemUrl.toLocalFile()));
        if (name.isEmpty()) continue;
        trackJob(QStringLiteral("link"),
            KIO::linkAs(itemUrl, QUrl::fromLocalFile(name)));
        started = true;
    }
    if (!started) reportFailure(QStringLiteral("link"));
    return started;
}

bool FolderActions::compress(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("compress")); return false; }
    const QString ark = QStandardPaths::findExecutable(QStringLiteral("ark"));
    if (ark.isEmpty()) { reportFailure(QStringLiteral("compress")); return false; }
    QStringList arguments{QStringLiteral("--add")};
    for (const QUrl &url : itemUrls) arguments.append(url.toLocalFile());
    const bool started = QProcess::startDetached(ark, arguments);
    reportProcessResult(QStringLiteral("compress"), started);
    return started;
}

bool FolderActions::copy(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("copy")); return false; }
    setClipboard(itemUrls, false);
    emit operationFinished(QStringLiteral("copy"), true, QString());
    return true;
}

bool FolderActions::cut(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("cut")); return false; }
    setClipboard(itemUrls, true);
    emit operationFinished(QStringLiteral("cut"), true, QString());
    return true;
}

bool FolderActions::paste(const QUrl &destinationUrl)
{
    if (!canPaste() || !localUrl(destinationUrl)
            || !QFileInfo(destinationUrl.toLocalFile()).isDir()) {
        reportFailure(QStringLiteral("paste"));
        return false;
    }
    const bool cut = m_clipboardCut;
    if (cut) {
        trackJob(QStringLiteral("paste"), KIO::move(m_clipboard, destinationUrl),
            [this]() { clearClipboard(); });
    } else {
        trackJob(QStringLiteral("paste"), KIO::copy(m_clipboard, destinationUrl));
    }
    return true;
}

bool FolderActions::newFolderWithSelection(const QUrl &parentUrl,
    const QString &name, const QList<QUrl> &itemUrls)
{
    if (!localUrl(parentUrl) || !validName(name) || !allLocal(itemUrls)) {
        reportFailure(QStringLiteral("new-folder-selection"));
        return false;
    }
    const QUrl target = childUrl(parentUrl, name);
    if (QFileInfo::exists(target.toLocalFile())) {
        reportFailure(QStringLiteral("new-folder-selection"));
        return false;
    }
    beginPending();
    KJob *mkdir = KIO::mkdir(target);
    if (!mkdir) {
        endPending();
        reportFailure(QStringLiteral("new-folder-selection"));
        return false;
    }
    connect(mkdir, &KJob::result, this, [this, target, itemUrls](KJob *job) {
        if (job->error() != 0) {
            const QString error = job->errorText();
            if (error != m_lastError) { m_lastError = error; emit lastErrorChanged(); }
            endPending();
            emit operationFinished(QStringLiteral("new-folder-selection"), false, error);
            return;
        }
        // The mkdir phase ends before the move phase starts, so the busy count
        // never keeps a completed operation alive.
        endPending();
        trackJob(QStringLiteral("new-folder-selection"), KIO::move(itemUrls, target));
    });
    return true;
}

bool FolderActions::moveToTrash(const QList<QUrl> &itemUrls)
{
    if (!allLocal(itemUrls)) { reportFailure(QStringLiteral("trash")); return false; }
    trackJob(QStringLiteral("trash"), KIO::trash(itemUrls), [this]() { clearClipboard(); });
    return true;
}
