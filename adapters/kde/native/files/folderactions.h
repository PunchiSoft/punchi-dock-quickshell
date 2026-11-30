// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QString>
#include <QStringList>
#include <QUrl>
#include <QList>
#include <QtQml/qqmlregistration.h>
#include <functional>

class KJob;
class QFileInfo;

// File actions a folder container can start from its entry menu. KIO owns the
// filesystem jobs and the KDE file manager owns its editor and dialogs: this
// boundary only creates folders, renames, copies, links, compresses and asks
// Dolphin to reveal or show properties. It never writes configuration and never
// deletes anything without an explicit user action.
class FolderActions : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool dolphinAvailable READ dolphinAvailable CONSTANT)
    Q_PROPERTY(bool arkAvailable READ arkAvailable CONSTANT)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)
    // The container owns its own file clipboard: Cut and Copy only record the
    // selection, and Paste starts the KIO move or copy into a folder.
    Q_PROPERTY(bool canPaste READ canPaste NOTIFY clipboardChanged)
    Q_PROPERTY(int clipboardCount READ clipboardCount NOTIFY clipboardChanged)
    Q_PROPERTY(bool clipboardCut READ clipboardCut NOTIFY clipboardChanged)
public:
    explicit FolderActions(QObject *parent = nullptr);

    bool dolphinAvailable() const;
    bool arkAvailable() const;
    bool busy() const { return m_pending > 0; }
    QString lastError() const { return m_lastError; }
    bool canPaste() const { return !m_clipboard.isEmpty(); }
    int clipboardCount() const { return m_clipboard.size(); }
    bool clipboardCut() const { return m_clipboardCut; }

    // Open a folder in Dolphin, in a new window, or reveal an entry there.
    Q_INVOKABLE bool openInDolphin(const QUrl &location);
    Q_INVOKABLE bool openInNewDolphinWindow(const QUrl &location);
    Q_INVOKABLE bool revealInDolphin(const QUrl &itemUrl);
    Q_INVOKABLE bool showProperties(const QUrl &itemUrl);
    // Filesystem jobs. A name is rejected when it is empty, "." or ".." or
    // contains a path separator; the caller keeps its input dialog open on
    // false without changing anything.
    Q_INVOKABLE bool newFolder(const QUrl &parentUrl, const QString &name);
    Q_INVOKABLE bool rename(const QUrl &itemUrl, const QString &name);
    Q_INVOKABLE bool duplicate(const QList<QUrl> &itemUrls);
    Q_INVOKABLE bool createLink(const QList<QUrl> &itemUrls);
    Q_INVOKABLE bool compress(const QList<QUrl> &itemUrls);
    // Batch operations. A batch is rejected as a whole when any URL is not
    // local, and each accepted job reports its own result.
    Q_INVOKABLE bool copy(const QList<QUrl> &itemUrls);
    Q_INVOKABLE bool cut(const QList<QUrl> &itemUrls);
    Q_INVOKABLE bool paste(const QUrl &destinationUrl);
    Q_INVOKABLE bool newFolderWithSelection(const QUrl &parentUrl,
        const QString &name, const QList<QUrl> &itemUrls);
    Q_INVOKABLE bool moveToTrash(const QList<QUrl> &itemUrls);

Q_SIGNALS:
    void busyChanged();
    void lastErrorChanged();
    void clipboardChanged();
    void operationFinished(const QString &operation, bool success, const QString &error);

private:
    void trackJob(const QString &operation, KJob *job,
        std::function<void()> onSuccess = {});
    void beginPending();
    void endPending();
    void reportProcessResult(const QString &operation, bool started);
    void reportFailure(const QString &operation);
    void setClipboard(const QList<QUrl> &itemUrls, bool cut);
    void clearClipboard();
    bool allLocal(const QList<QUrl> &itemUrls) const;
    QString duplicateName(const QFileInfo &info) const;
    QString linkName(const QFileInfo &info) const;
    bool launchDolphin(const QString &program, const QStringList &arguments,
        const QString &operation);
    void callFileManager(const QString &method, const QUrl &url);

    int m_pending = 0;
    QString m_lastError;
    QList<QUrl> m_clipboard;
    bool m_clipboardCut = false;
};
