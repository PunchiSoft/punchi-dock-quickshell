// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include "systemtrayitemmodel.h"
#include "trayparser.h"
#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <qqmlintegration.h>

// Read-only StatusNotifierHost client over KDE/Freedesktop StatusNotifierWatcher.
// Registers strictly as a consumer host when active; NEVER claims ownership of
// org.kde.StatusNotifierWatcher so Plasma's own tray stays untouched.
class SystemTrayHostControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(QAbstractItemModel* items READ items CONSTANT)
    Q_PROPERTY(QAbstractItemModel* allItems READ allItems CONSTANT)
    Q_PROPERTY(QVariantList menuItems READ menuItems NOTIFY menuItemsChanged)
    Q_PROPERTY(QString menuItemId READ menuItemId NOTIFY menuItemsChanged)
    Q_PROPERTY(int menuSerial READ menuSerial NOTIFY menuItemsChanged)
public:
    explicit SystemTrayHostControl(QObject *parent = nullptr,
                                   const QDBusConnection &bus = QDBusConnection::sessionBus());
    ~SystemTrayHostControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    QAbstractItemModel *items() { return &m_items; }
    QAbstractItemModel *allItems() { return &m_allItems; }
    QVariantList menuItems() const { return m_menuItems; }
    QString menuItemId() const { return m_menuItemId; }
    int menuSerial() const { return m_menuSerial; }

    Q_INVOKABLE bool activate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool secondaryActivate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool contextMenu(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool scroll(const QString &key, int delta, bool horizontal = false);
    Q_INVOKABLE bool requestMenu(const QString &key, int requestId = 0);
    Q_INVOKABLE bool requestSubmenu(const QString &key, int menuId);
    Q_INVOKABLE bool triggerMenuItem(const QString &key, int commandId);
    Q_INVOKABLE void closeMenu(const QString &key = QString(), int requestId = 0);
    Q_INVOKABLE void cancelPendingMenu(int requestId = 0);

public slots:
    Q_INVOKABLE void refresh();

signals:
    void activeChanged();
    void availableChanged();
    void menuRequestFinished(const QString &key, int requestId, bool opened);
    void menuItemsChanged();
    void submenuLoaded(const QString &key, int menuId, const QVariantList &children);

private slots:
    void onItemRegistered(const QString &registration);
    void onItemUnregistered(const QString &registration);
    void onMenuLayoutUpdated(uint revision, int parentId);
    void onMenuItemsPropertiesUpdated(const QVariantList &updatedProps, const QVariantList &removedProps);

private:
    static constexpr int kCallTimeoutMs = 2000;

    struct TrayRecord {
        QString service;
        QString path;
        QString itemId;
        QString title;
        QString tooltipTitle;
        QString tooltipText;
        QString status;
        QString iconName;
        QString iconDataUri;
        QString attentionIconName;
        QString attentionIconDataUri;
        QString overlayIconName;
        QString overlayIconDataUri;
        QString menuPath;
        bool itemIsMenu = false;
        bool admitted = false;
        bool visible = false;
        quint64 generation = 0;
        QObject *relay = nullptr;
        QTimer *refreshTimer = nullptr;
        bool fetching = false;
        bool dirty = false;
        TrayParser::PixmapCache iconCache;
        TrayParser::PixmapCache attentionIconCache;
        TrayParser::PixmapCache overlayIconCache;
    };

    void startHost();
    void stopHost();
    void setAvailable(bool available);
    void clearItems();
    void addItem(const QString &key);
    void removeItem(const QString &key);
    void scheduleItemRefresh(TrayRecord &record);
    void fetchItem(const QString &key);
    void updateItem(const QString &key, TrayRecord &record, const QVariantMap &properties);
    void publishItem(const QString &key, const TrayRecord &record);
    bool menuTargetMatches(const QString &key, const QString &menuPath, quint64 generation) const;
    void watchMenuSignals(const QString &service, const QString &menuPath);
    void unwatchMenuSignals();
    void sendMenuEvent(const QString &service, const QString &menuPath, int commandId, const QString &eventId);
    void fetchMenuLayout(const QString &key, const QString &service, const QString &menuPath,
                         int parentId, quint64 serial, quint64 generation, bool opening);
    void failMenuRequest(QString key);

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    QString m_hostServiceName;
    bool m_active = false;
    bool m_available = false;
    bool m_watcherConnected = false;
    QHash<QString, TrayRecord> m_records;
    QStringList m_order;
    SystemTrayItemModel m_items;
    SystemTrayItemModel m_allItems;
    quint64 m_nextItemGeneration = 0;
    quint64 m_discoveryGeneration = 0;
    quint64 m_membershipRevision = 0;
    bool m_discovering = false;
    bool m_discoveryDirty = false;
    QVariantList m_menuItems;
    QString m_menuItemId;
    QString m_watchedMenuService;
    QString m_watchedMenuPath;
    int m_menuSerial = 0;
    quint64 m_menuRequestSerial = 0;
    quint64 m_menuUpdateSerial = 0;
    QString m_pendingMenuKey;
    int m_pendingMenuRequestId = 0;
    int m_openMenuRequestId = 0;
};
