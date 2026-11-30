// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QString>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

class KJob;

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
public:
    explicit FolderActions(QObject *parent = nullptr);

    bool dolphinAvailable() const;
    bool arkAvailable() const;
    bool busy() const { return m_pending > 0; }
    QString lastError() const { return m_lastError; }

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
    Q_INVOKABLE bool duplicate(const QUrl &itemUrl);
    Q_INVOKABLE bool createLink(const QUrl &itemUrl);
    Q_INVOKABLE bool compress(const QUrl &itemUrl);

Q_SIGNALS:
    void busyChanged();
    void lastErrorChanged();
    void operationFinished(const QString &operation, bool success, const QString &error);

private:
    void trackJob(const QString &operation, KJob *job);
    void beginPending();
    void endPending();
    void reportProcessResult(const QString &operation, bool started);
    void reportFailure(const QString &operation);
    bool launchDolphin(const QString &program, const QStringList &arguments,
        const QString &operation);
    void callFileManager(const QString &method, const QUrl &url);

    int m_pending = 0;
    QString m_lastError;
};
