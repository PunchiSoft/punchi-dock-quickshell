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

    Q_INVOKABLE bool activate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool secondaryActivate(const QString &key, int x = 0, int y = 0);
    Q_INVOKABLE bool requestMenu(const QString &key);
    Q_INVOKABLE bool triggerMenuItem(const QString &key, int commandId);

public slots:
    Q_INVOKABLE void refresh();

signals:
    void activeChanged();
    void itemsChanged();
    void menuItemsChanged();

private slots:
    void onItemRegistered(const QString &registration);
    void onItemUnregistered(const QString &registration);

private:
    struct TrayRecord {
        QString key;
        QString service;
        QString path;
        QString itemId;
        QString title;
        QString status;
        QString iconName;
        QString iconDataUri;
        QString menuPath;
        bool itemIsMenu = false;
        bool visible = false;
    };

    void startHost();
    void stopHost();
    void fetchItem(const QString &registration);
    void watchItemSignals(const QString &service, const QString &path, const QString &key);
    void rebuildItems();

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    QString m_hostServiceName;
    bool m_active = false;
    bool m_available = false;
    bool m_watcherConnected = false;
    QHash<QString, TrayRecord> m_records;
    QStringList m_order;
    QVariantList m_items;
    QVariantList m_menuItems;
    QString m_menuItemId;
};
