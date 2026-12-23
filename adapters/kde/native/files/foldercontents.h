// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QIdentityProxyModel>
#include <QConcatenateTablesProxyModel>
#include <QSet>
#include <QStandardItemModel>
#include <QUrl>
#include <QPointer>
#include <QtQml/qqmlregistration.h>
#include <KDirModel>
#include <KDirSortFilterProxyModel>
#include <KFileItem>

// Native directory rows remain owned by KDirModel; this exposes a flat QML view.
class FolderContents : public QIdentityProxyModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QUrl downloadsUrl READ downloadsUrl CONSTANT)
    Q_PROPERTY(QUrl homeUrl READ homeUrl CONSTANT)
    // At the home root, keep only the standard KDE/XDG user folders. The
    // filter turns itself off when navigation enters another directory.
    Q_PROPERTY(bool standardUserDirsOnly READ standardUserDirsOnly
        WRITE setStandardUserDirsOnly NOTIFY standardUserDirsOnlyChanged)
    Q_PROPERTY(QUrl location READ location WRITE setLocation NOTIFY locationChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // Reopening a folder kept in memory updates its rows in place instead of
    // listing it again, so the views keep their delegates.
    Q_PROPERTY(bool keepRows READ keepRows WRITE setKeepRows NOTIFY keepRowsChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY stateChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY stateChanged)
    Q_PROPERTY(QString error READ error NOTIFY stateChanged)
    Q_PROPERTY(int count READ count NOTIFY entriesChanged)
    Q_PROPERTY(int revision READ revision NOTIFY entriesChanged)
    Q_PROPERTY(QString sortMode READ sortMode WRITE setSortMode NOTIFY sortModeChanged)
    // File names this listing skips. Empty shows every entry, so a container
    // that receives new files keeps showing them without a new choice.
    Q_PROPERTY(QStringList hiddenEntries READ hiddenEntries WRITE setHiddenEntries
        NOTIFY hiddenEntriesChanged)
public:
    enum Role { EntryUrl = Qt::UserRole + 400, EntryName, EntryIcon, Directory, Description };
    // A single listing never publishes more rows than this. A huge directory or
    // an accidental mount point must not fill every view and icon request.
    static constexpr int MaximumEntries = 5000;
    explicit FolderContents(QObject *parent = nullptr);
    QUrl downloadsUrl() const;
    QUrl homeUrl() const;
    bool standardUserDirsOnly() const { return m_standardUserDirsOnly; }
    void setStandardUserDirsOnly(bool value);
    QUrl location() const { return m_location; }
    void setLocation(const QUrl &url);
    bool active() const { return m_active; }
    void setActive(bool value);
    bool keepRows() const { return m_keepRows; }
    void setKeepRows(bool value);
    bool loading() const { return m_loading; }
    bool ready() const { return m_ready; }
    QString error() const { return m_error; }
    int count() const { return rowCount(); }
    int revision() const { return m_revision; }
    QString sortMode() const { return m_sortMode; }
    void setSortMode(const QString &mode);
    QStringList hiddenEntries() const { return m_hiddenEntries; }
    void setHiddenEntries(const QStringList &names);
    QHash<int, QByteArray> roleNames() const override;
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfUrl(const QUrl &url) const;
    // A configured container path can contain '#', '?' or spaces; encode it
    // through QUrl instead of concatenating a "file://" prefix in QML.
    Q_INVOKABLE QUrl urlForPath(const QString &path) const;
    KFileItem itemForUrl(const QUrl &url) const;
    static bool localUrl(const QUrl &url);
Q_SIGNALS:
    void standardUserDirsOnlyChanged();
    void locationChanged();
    void activeChanged();
    void keepRowsChanged();
    void stateChanged();
    void entriesChanged();
    void sortModeChanged();
    void hiddenEntriesChanged();
private:
    void refresh();
    void scheduleClear();
    void changed();
    void updateStandardDirFilter();
    quint64 m_clearGeneration = 0;
    KDirModel m_directory;
    class FolderSortModel;
    FolderSortModel *m_sorted = nullptr;
    QString m_sortMode;
    QUrl m_location;
    QStringList m_hiddenEntries;
    QSet<QString> m_standardUserDirs;
    bool m_standardUserDirsOnly = false;
    bool m_active = false, m_loading = false, m_ready = false;
    bool m_keepRows = false;
    // Every row of m_location was listed, so an update can replace the listing.
    bool m_listed = false;
    bool m_reloadPending = false;
    QString m_error;
    int m_revision = 0;
};

// Append the open-location cell to Grid without inventing a filesystem entry.
class FolderEntriesModel : public QConcatenateTablesProxyModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(FolderContents *contents READ contents WRITE setContents NOTIFY contentsChanged)
public:
    enum { LocationAction = Qt::UserRole + 450 };
    explicit FolderEntriesModel(QObject *parent = nullptr);
    FolderContents *contents() const { return m_contents; }
    void setContents(FolderContents *contents);
    QHash<int, QByteArray> roleNames() const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QModelIndex index(int row, int column, const QModelIndex &parent = {}) const override;
Q_SIGNALS:
    void contentsChanged();
private:
    // Rows the sources expose right now. The base proxy keeps its own count,
    // which lags behind a listing that changes while a delegate is created.
    int liveRowCount() const;
    QPointer<FolderContents> m_contents;
    QStandardItemModel m_action;
};
