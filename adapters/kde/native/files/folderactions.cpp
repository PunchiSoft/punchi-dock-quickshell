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

void FolderActions::trackJob(const QString &operation, KJob *job)
{
    if (!job) { reportFailure(operation); return; }
    beginPending();
    connect(job, &KJob::result, this, [this, operation](KJob *finished) {
        const QString error = finished->error() == 0 ? QString()
            : finished->errorText();
        if (error != m_lastError) {
            m_lastError = error;
            emit lastErrorChanged();
        }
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

bool FolderActions::duplicate(const QUrl &itemUrl)
{
    if (!localUrl(itemUrl)) { reportFailure(QStringLiteral("duplicate")); return false; }
    const QFileInfo info(itemUrl.toLocalFile());
    const QString base = info.completeBaseName();
    const QString suffix = info.suffix();
    const QDir directory = info.absoluteDir();
    QString candidate;
    for (int attempt = 1; attempt <= 1000; ++attempt) {
        const QString name = attempt == 1
            ? base + QStringLiteral(" copy")
            : base + QStringLiteral(" copy (%1)").arg(attempt);
        candidate = directory.filePath(suffix.isEmpty() ? name : name + QLatin1Char('.') + suffix);
        if (!QFileInfo::exists(candidate)) break;
    }
    if (candidate.isEmpty()) { reportFailure(QStringLiteral("duplicate")); return false; }
    const QUrl destination = QUrl::fromLocalFile(candidate);
    trackJob(QStringLiteral("duplicate"), KIO::copy(itemUrl, destination));
    return true;
}

bool FolderActions::createLink(const QUrl &itemUrl)
{
    if (!localUrl(itemUrl)) { reportFailure(QStringLiteral("link")); return false; }
    // A link in the same folder needs a distinct name; KIO::link() would reuse
    // the source name and collide with the entry itself.
    const QFileInfo info(itemUrl.toLocalFile());
    const QString base = info.completeBaseName();
    const QString suffix = info.suffix();
    const QDir directory = info.absoluteDir();
    QString candidate;
    for (int attempt = 1; attempt <= 1000; ++attempt) {
        const QString name = attempt == 1
            ? base + QStringLiteral(" (link)")
            : base + QStringLiteral(" (link %1)").arg(attempt);
        candidate = directory.filePath(suffix.isEmpty() ? name : name + QLatin1Char('.') + suffix);
        if (!QFileInfo::exists(candidate) && !QFileInfo(candidate).isSymLink()) break;
    }
    if (candidate.isEmpty()) { reportFailure(QStringLiteral("link")); return false; }
    trackJob(QStringLiteral("link"), KIO::linkAs(itemUrl, QUrl::fromLocalFile(candidate)));
    return true;
}

bool FolderActions::compress(const QUrl &itemUrl)
{
    if (!localUrl(itemUrl)) { reportFailure(QStringLiteral("compress")); return false; }
    const QString ark = QStandardPaths::findExecutable(QStringLiteral("ark"));
    if (ark.isEmpty()) { reportFailure(QStringLiteral("compress")); return false; }
    const bool started = QProcess::startDetached(ark,
        {QStringLiteral("--add"), itemUrl.toLocalFile()});
    reportProcessResult(QStringLiteral("compress"), started);
    return started;
}
