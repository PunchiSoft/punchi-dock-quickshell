// SPDX-License-Identifier: GPL-3.0-or-later
#include "systemtrayhostcontrol.h"
#include "trayparser.h"
#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDateTime>
#include <QSet>
#include <algorithm>

namespace {
constexpr auto kWatcherService = "org.kde.StatusNotifierWatcher";
constexpr auto kWatcherPath = "/StatusNotifierWatcher";
constexpr auto kWatcherIface = "org.kde.StatusNotifierWatcher";
constexpr auto kItemIface = "org.kde.StatusNotifierItem";
constexpr auto kMenuIface = "com.canonical.dbusmenu";
constexpr auto kPropsIface = "org.freedesktop.DBus.Properties";
constexpr int kMaxTrayItems = 48;
constexpr int kMaxMenuItems = 64;

struct SniPixmap {
    int width = 0;
    int height = 0;
    QByteArray bytes;
};

struct DBusMenuNode {
    int id = 0;
    QVariantMap properties;
    QList<QVariant> children;
};

QDBusArgument &operator<<(QDBusArgument &arg, const SniPixmap &p)
{
    arg.beginStructure();
    arg << p.width << p.height << p.bytes;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, SniPixmap &p)
{
    arg.beginStructure();
    arg >> p.width >> p.height >> p.bytes;
    arg.endStructure();
    return arg;
}

void registerTrayMetaTypes()
{
    static const bool registered = []() {
        qDBusRegisterMetaType<SniPixmap>();
        qDBusRegisterMetaType<QList<SniPixmap>>();
        return true;
    }();
    Q_UNUSED(registered);
}

QList<TrayPixmapData> extractPixmaps(const QVariant &raw)
{
    QList<TrayPixmapData> result;
    if (raw.canConvert<QDBusArgument>()) {
        const QDBusArgument arg = raw.value<QDBusArgument>();
        if (arg.currentType() == QDBusArgument::ArrayType) {
            arg.beginArray();
            while (!arg.atEnd()) {
                SniPixmap item;
                arg >> item;
                result.append({item.width, item.height, item.bytes});
            }
            arg.endArray();
        }
    }
    return result;
}

QString extractTooltipText(const QVariant &raw)
{
    if (!raw.canConvert<QDBusArgument>())
        return {};
    const QDBusArgument arg = raw.value<QDBusArgument>();
    if (arg.currentType() != QDBusArgument::StructureType)
        return {};
    QString iconName;
    QString title;
    QString body;
    arg.beginStructure();
    arg >> iconName;
    if (arg.currentType() == QDBusArgument::ArrayType) {
        arg.beginArray();
        while (!arg.atEnd()) {
            SniPixmap dummy;
            arg >> dummy;
        }
        arg.endArray();
    }
    arg >> title >> body;
    arg.endStructure();
    const QString cleanTitle = TrayParser::cleanDisplayText(title);
    const QString cleanBody = TrayParser::cleanDisplayText(body);
    if (!cleanTitle.isEmpty() && !cleanBody.isEmpty() && cleanBody != cleanTitle)
        return cleanTitle + QStringLiteral(" — ") + cleanBody;
    return cleanTitle.isEmpty() ? cleanBody : cleanTitle;
}

QVariantList parseDBusMenuLayout(const QVariant &raw)
{
    QVariantList items;
    if (!raw.canConvert<QDBusArgument>())
        return items;
    const QDBusArgument rootArg = raw.value<QDBusArgument>();
    if (rootArg.currentType() != QDBusArgument::StructureType)
        return items;
    int rootId = 0;
    QVariantMap rootProps;
    rootArg.beginStructure();
    rootArg >> rootId >> rootProps;
    if (rootArg.currentType() == QDBusArgument::ArrayType) {
        rootArg.beginArray();
        while (!rootArg.atEnd() && items.size() < kMaxMenuItems) {
            QDBusVariant childVar;
            rootArg >> childVar;
            const QVariant inner = childVar.variant();
            if (!inner.canConvert<QDBusArgument>())
                continue;
            const QDBusArgument childArg = inner.value<QDBusArgument>();
            if (childArg.currentType() != QDBusArgument::StructureType)
                continue;
            int childId = 0;
            QVariantMap props;
            childArg.beginStructure();
            childArg >> childId >> props;
            if (childArg.currentType() == QDBusArgument::ArrayType) {
                childArg.beginArray();
                while (!childArg.atEnd()) {
                    QDBusVariant skip;
                    childArg >> skip;
                }
                childArg.endArray();
            }
            childArg.endStructure();

            if (!props.value(QStringLiteral("visible"), true).toBool())
                continue;
            const QString type = props.value(QStringLiteral("type")).toString();
            const QString rawLabel = props.value(QStringLiteral("label")).toString();
            const QString label = TrayParser::cleanDisplayText(rawLabel).replace(QLatin1Char('_'), QLatin1Char('\0')).remove(QLatin1Char('\0'));
            const bool enabled = props.value(QStringLiteral("enabled"), true).toBool();
            if (type == QLatin1String("separator")) {
                items.append(QVariantMap{{QStringLiteral("id"), childId},
                                         {QStringLiteral("separator"), true},
                                         {QStringLiteral("label"), QString()},
                                         {QStringLiteral("enabled"), false}});
                continue;
            }
            if (label.isEmpty())
                continue;
            items.append(QVariantMap{{QStringLiteral("id"), childId},
                                     {QStringLiteral("separator"), false},
                                     {QStringLiteral("label"), label},
                                     {QStringLiteral("enabled"), enabled}});
        }
        rootArg.endArray();
    }
    rootArg.endStructure();
    return items;
}
}

SystemTrayHostControl::SystemTrayHostControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent)
    , m_bus(bus)
{
    registerTrayMetaTypes();
}

SystemTrayHostControl::~SystemTrayHostControl()
{
    stopHost();
}

void SystemTrayHostControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active)
        startHost();
    else
        stopHost();
}

void SystemTrayHostControl::startHost()
{
    if (!m_watcher) {
        m_watcher = new QDBusServiceWatcher(
            QString::fromLatin1(kWatcherService), m_bus,
            QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
            this);
        connect(m_watcher, &QDBusServiceWatcher::serviceRegistered, this, [this]() { refresh(); });
        connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this]() {
            m_available = false;
            m_records.clear();
            m_order.clear();
            m_items.clear();
            emit itemsChanged();
        });
    }
    if (!m_watcherConnected) {
        m_watcherConnected = true;
        m_bus.connect(QString::fromLatin1(kWatcherService), QString::fromLatin1(kWatcherPath),
                      QString::fromLatin1(kWatcherIface), QStringLiteral("StatusNotifierItemRegistered"),
                      this, SLOT(onItemRegistered(QString)));
        m_bus.connect(QString::fromLatin1(kWatcherService), QString::fromLatin1(kWatcherPath),
                      QString::fromLatin1(kWatcherIface), QStringLiteral("StatusNotifierItemUnregistered"),
                      this, SLOT(onItemUnregistered(QString)));
    }
    if (m_hostServiceName.isEmpty()) {
        m_hostServiceName = QStringLiteral("org.kde.StatusNotifierHost-%1")
                                .arg(QCoreApplication::applicationPid());
        m_bus.registerService(m_hostServiceName);
    }
    QDBusMessage reg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kWatcherService),
        QString::fromLatin1(kWatcherPath),
        QString::fromLatin1(kWatcherIface),
        QStringLiteral("RegisterStatusNotifierHost"));
    reg << m_hostServiceName;
    m_bus.asyncCall(reg);
    refresh();
}

void SystemTrayHostControl::stopHost()
{
    if (!m_hostServiceName.isEmpty()) {
        m_bus.unregisterService(m_hostServiceName);
        m_hostServiceName.clear();
    }
    m_available = false;
    m_records.clear();
    m_order.clear();
    if (!m_items.isEmpty()) {
        m_items.clear();
        emit itemsChanged();
    }
    if (!m_menuItems.isEmpty() || !m_menuItemId.isEmpty()) {
        m_menuItems.clear();
        m_menuItemId.clear();
        emit menuItemsChanged();
    }
}

void SystemTrayHostControl::refresh()
{
    if (!m_active)
        return;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kWatcherService),
        QString::fromLatin1(kWatcherPath),
        QString::fromLatin1(kPropsIface),
        QStringLiteral("Get"));
    msg << QString::fromLatin1(kWatcherIface) << QStringLiteral("RegisteredStatusNotifierItems");

    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        QDBusPendingReply<QDBusVariant> reply = *watcher;
        if (reply.isError()) {
            m_available = false;
            m_records.clear();
            m_order.clear();
            rebuildItems();
            return;
        }
        m_available = true;
        const QStringList regs = reply.value().variant().toStringList();
        QSet<QString> incoming;
        for (const QString &reg : regs) {
            if (incoming.size() >= kMaxTrayItems)
                break;
            incoming.insert(reg);
            fetchItem(reg);
        }
        for (auto it = m_records.begin(); it != m_records.end();) {
            if (!incoming.contains(it.key())) {
                m_order.removeAll(it.key());
                it = m_records.erase(it);
            } else {
                ++it;
            }
        }
        rebuildItems();
    });
}

void SystemTrayHostControl::onItemRegistered(const QString &registration)
{
    if (!m_active || m_records.size() >= kMaxTrayItems)
        return;
    m_available = true;
    fetchItem(registration);
}

void SystemTrayHostControl::onItemUnregistered(const QString &registration)
{
    if (!m_records.contains(registration))
        return;
    m_records.remove(registration);
    m_order.removeAll(registration);
    rebuildItems();
}

void SystemTrayHostControl::fetchItem(const QString &registration)
{
    const auto split = TrayParser::splitServiceAndPath(registration);
    if (split.first.isEmpty() || split.second.isEmpty())
        return;

    watchItemSignals(split.first, split.second, registration);

    QDBusMessage msg = QDBusMessage::createMethodCall(
        split.first, split.second, QString::fromLatin1(kPropsIface), QStringLiteral("GetAll"));
    msg << QString::fromLatin1(kItemIface);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, registration, split]() {
        watcher->deleteLater();
        QDBusPendingReply<QVariantMap> reply = *watcher;
        if (reply.isError())
            return;
        const QVariantMap props = reply.value();
        TrayRecord rec;
        rec.key = registration;
        rec.service = split.first;
        rec.path = split.second;
        rec.itemId = props.value(QStringLiteral("Id")).toString();
        const QString title = TrayParser::cleanDisplayText(props.value(QStringLiteral("Title")).toString());
        const QString tooltip = extractTooltipText(props.value(QStringLiteral("ToolTip")));
        rec.title = !title.isEmpty() ? title : (!tooltip.isEmpty() ? tooltip : rec.itemId);
        rec.status = props.value(QStringLiteral("Status"), QStringLiteral("Active")).toString();
        rec.iconName = props.value(QStringLiteral("IconName")).toString().trimmed();
        if (rec.iconName.isEmpty()) {
            rec.iconDataUri = TrayParser::encodePixmapsToDataUri(
                extractPixmaps(props.value(QStringLiteral("IconPixmap"))));
        }
        rec.menuPath = props.value(QStringLiteral("Menu")).value<QDBusObjectPath>().path();
        if (rec.menuPath.isEmpty())
            rec.menuPath = props.value(QStringLiteral("Menu")).toString();
        rec.itemIsMenu = props.value(QStringLiteral("ItemIsMenu"), false).toBool();
        rec.visible = TrayParser::shouldDisplayStatus(rec.status)
            && !TrayParser::isBuiltinPlasmaItem(rec.itemId, rec.title, rec.service);

        if (!m_order.contains(registration))
            m_order.append(registration);
        m_records.insert(registration, rec);
        rebuildItems();
    });
}

void SystemTrayHostControl::watchItemSignals(const QString &service, const QString &path, const QString &key)
{
    if (m_records.contains(key))
        return;
    for (const char *sig : {"NewTitle", "NewIcon", "NewStatus", "NewToolTip"}) {
        m_bus.connect(service, path, QString::fromLatin1(kItemIface), QString::fromLatin1(sig),
                      this, SLOT(refresh()));
    }
}

void SystemTrayHostControl::rebuildItems()
{
    QVariantList next;
    for (const QString &key : m_order) {
        const TrayRecord rec = m_records.value(key);
        if (!rec.visible)
            continue;
        QVariantMap map;
        map.insert(QStringLiteral("id"), rec.key);
        map.insert(QStringLiteral("itemId"), rec.itemId);
        map.insert(QStringLiteral("title"), rec.title.isEmpty() ? rec.service : rec.title);
        map.insert(QStringLiteral("iconName"), rec.iconName);
        map.insert(QStringLiteral("iconSource"), !rec.iconName.isEmpty() ? rec.iconName : rec.iconDataUri);
        map.insert(QStringLiteral("hasMenu"), !rec.menuPath.isEmpty() && rec.menuPath != QLatin1String("/"));
        map.insert(QStringLiteral("itemIsMenu"), rec.itemIsMenu);
        next.append(map);
    }
    if (next == m_items)
        return;
    m_items = next;
    emit itemsChanged();
}

bool SystemTrayHostControl::activate(const QString &key, int x, int y)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.path, QString::fromLatin1(kItemIface), QStringLiteral("Activate"));
    msg << x << y;
    m_bus.asyncCall(msg);
    return true;
}

bool SystemTrayHostControl::secondaryActivate(const QString &key, int x, int y)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.path, QString::fromLatin1(kItemIface), QStringLiteral("SecondaryActivate"));
    msg << x << y;
    m_bus.asyncCall(msg);
    return true;
}

bool SystemTrayHostControl::requestMenu(const QString &key)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    if (rec.menuPath.isEmpty() || rec.menuPath == QLatin1String("/"))
        return false;

    QDBusMessage about = QDBusMessage::createMethodCall(
        rec.service, rec.menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("AboutToShow"));
    about << 0;
    m_bus.asyncCall(about);

    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("GetLayout"));
    msg << 0 << 1 << QStringList{};
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, key]() {
        watcher->deleteLater();
        if (watcher->isError())
            return;
        const QList<QVariant> args = watcher->reply().arguments();
        if (args.size() < 2)
            return;
        m_menuItemId = key;
        m_menuItems = parseDBusMenuLayout(args.at(1));
        emit menuItemsChanged();
    });
    return true;
}

bool SystemTrayHostControl::triggerMenuItem(const QString &key, int commandId)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    if (rec.menuPath.isEmpty())
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("Event"));
    const uint timestamp = static_cast<uint>(QDateTime::currentSecsSinceEpoch());
    msg << commandId << QStringLiteral("clicked") << QVariant::fromValue(QDBusVariant(QString())) << timestamp;
    m_bus.asyncCall(msg);
    return true;
}
