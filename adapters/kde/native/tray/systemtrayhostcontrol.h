// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QString>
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
    Q_PROPERTY(bool available READ available NOTIFY itemsChanged)
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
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
    QVariantList items() const { return m_items; }
    QVariantList menuItems() const { return m_menuItems; }
    QString menuItemId() const { return m_menuItemId; }
    int menuSerial() const { return m_menuSerial; }

    Q_INVOKABLE bool activate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool secondaryActivate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool contextMenu(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool scroll(const QString &key, int delta, bool horizontal = false);
    Q_INVOKABLE bool requestMenu(const QString &key);
    Q_INVOKABLE bool requestSubmenu(const QString &key, int menuId);
    Q_INVOKABLE bool triggerMenuItem(const QString &key, int commandId);
    Q_INVOKABLE void closeMenu(const QString &key = QString());
    Q_INVOKABLE void cancelPendingMenu();

public slots:
    Q_INVOKABLE void refresh();

signals:
    void activeChanged();
    void itemsChanged();
    void menuItemsChanged();
    void submenuLoaded(const QString &key, int menuId, const QVariantList &children);

private slots:
    void onItemRegistered(const QString &registration);
    void onItemUnregistered(const QString &registration);
    void onMenuLayoutUpdated(uint revision, int parentId);
    void onMenuItemsPropertiesUpdated(const QVariantList &updatedProps, const QVariantList &removedProps);

private:
    struct TrayRecord {
        QString key;
        QString service;
        QString path;
        QString itemId;
        QString title;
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
        bool visible = false;
    };

    void startHost();
    void stopHost();
    void fetchItem(const QString &registration);
    void watchItemSignals(const QString &service, const QString &path, const QString &key);
    void unwatchItemSignals(const QString &key);
    void watchMenuSignals(const QString &service, const QString &menuPath);
    void unwatchMenuSignals();
    void sendMenuEvent(const QString &service, const QString &menuPath, int commandId, const QString &eventId);
    void fetchMenuLayout(const QString &key, const QString &service, const QString &menuPath,
                         int parentId, quint64 serial, bool isSubmenu);
    void rebuildItems();

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    QString m_hostServiceName;
    bool m_active = false;
    bool m_available = false;
    bool m_watcherConnected = false;
    QHash<QString, TrayRecord> m_records;
    QHash<QString, QObject *> m_itemWatchers;
    QStringList m_order;
    QVariantList m_items;
    QVariantList m_menuItems;
    QString m_menuItemId;
    QString m_watchedMenuService;
    QString m_watchedMenuPath;
    int m_menuSerial = 0;
    quint64 m_menuRequestSerial = 0;
};
