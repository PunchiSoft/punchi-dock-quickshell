// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QStandardPaths>
#include <QtQml/qqmlregistration.h>
#include <KService>
#include "recentdocuments.h"
#include "fileplaces.h"
#include "foldercontents.h"

class DesktopLauncher : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickItem *activationItem READ activationItem WRITE setActivationItem NOTIFY activationItemChanged)
public:
    explicit DesktopLauncher(QObject *parent = nullptr) : QObject(parent) {}
    QQuickItem *activationItem() const { return m_activationItem; }
    void setActivationItem(QQuickItem *item);
    Q_INVOKABLE bool launch(const QString &desktopId);
    Q_INVOKABLE QVariantList actions(const QString &desktopId) const;
    Q_INVOKABLE bool launchAction(const QString &desktopId, const QString &actionId);
    Q_INVOKABLE bool canLaunchNewWindow(const QString &desktopId) const;
    Q_INVOKABLE bool canEditApplication(const QString &desktopId) const;
    Q_INVOKABLE bool editApplication(const QString &desktopId);
    Q_INVOKABLE bool openPlace(FilePlaces *places, const QString &resource);
    Q_INVOKABLE bool openRecent(RecentDocuments *documents, const QString &resource);
    Q_INVOKABLE bool openTrash();
    Q_INVOKABLE bool openDownloads();
    Q_INVOKABLE bool openHome();
    Q_INVOKABLE bool openFolderUrl(FolderContents *contents, const QUrl &url);
    Q_INVOKABLE bool openFolderLocation(const QUrl &url);
    Q_INVOKABLE bool openFolderPath(const QString &path);
    // File drops: open files with an application, move them to the trash, or
    // transfer them into a folder through KIO. Failures are logged; there is no
    // undo action in the shell.
    Q_INVOKABLE bool canOpenUrls(const QString &desktopId, const QVariantList &urls) const;
    Q_INVOKABLE QStringList openableDesktopIds(const QStringList &desktopIds, const QVariantList &urls) const;
    Q_INVOKABLE bool openUrls(const QString &desktopId, const QVariantList &urls);
    Q_INVOKABLE bool canTrashUrls(const QVariantList &urls) const;
    Q_INVOKABLE bool trashUrls(const QVariantList &urls);
    Q_INVOKABLE bool canTransferUrls(const QVariantList &urls, const QUrl &destination) const;
    // Moves within one filesystem and copies across filesystems, like a plain drop in Dolphin or Files.
    Q_INVOKABLE bool transferUrls(const QVariantList &urls, const QUrl &destination);
    Q_INVOKABLE QUrl folderUrl(const QString &containerId, const QString &path) const;
signals:
    void activationItemChanged();
    void launchFinished(const QString &desktopId, bool success, const QString &error);
    void fileOperationFailed(const QString &operation, const QString &error);
private:
    static QList<QUrl> toUrls(const QVariantList &values);
    KService::Ptr resolve(const QString &desktopId) const;
    bool openStandardLocation(QStandardPaths::StandardLocation location);
    bool enqueue(const KService::Ptr &service, const QString &desktopId, const KServiceAction &action = {},
        const QList<QUrl> &urls = {}, bool highlight = false);
    void startJob(const KService::Ptr &service, const QString &desktopId, const QByteArray &token,
        const KServiceAction &action, const QList<QUrl> &urls, bool highlight);
    QPointer<QQuickItem> m_activationItem;
    int m_pending = 0;
};
