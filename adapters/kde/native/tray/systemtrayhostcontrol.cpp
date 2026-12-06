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
#include <functional>

namespace {
constexpr auto kWatcherService = "org.kde.StatusNotifierWatcher";
constexpr auto kWatcherPath = "/StatusNotifierWatcher";
constexpr auto kWatcherIface = "org.kde.StatusNotifierWatcher";
constexpr auto kItemIface = "org.kde.StatusNotifierItem";
constexpr auto kMenuIface = "com.canonical.dbusmenu";
constexpr auto kPropsIface = "org.freedesktop.DBus.Properties";
constexpr int kMaxTrayItems = 48;
constexpr int kMaxMenuDepth = 4;
constexpr int kMaxMenuNodes = 256;

struct SniPixmap {
    int width = 0;
    int height = 0;
    QByteArray bytes;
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

QVariantList parseDBusMenuChildren(const QDBusArgument &childrenArray, int depth, int &budget);

QVariantMap parseDBusMenuNode(const QDBusArgument &nodeArg, int depth, int &budget)
{
    if (budget <= 0 || depth > kMaxMenuDepth || nodeArg.currentType() != QDBusArgument::StructureType)
        return {};

    int nodeId = 0;
    QVariantMap props;
    QVariantList children;
    nodeArg.beginStructure();
    nodeArg >> nodeId >> props;
    if (nodeArg.currentType() == QDBusArgument::ArrayType)
        children = parseDBusMenuChildren(nodeArg, depth + 1, budget);
    nodeArg.endStructure();

    if (!props.value(QStringLiteral("visible"), true).toBool())
        return {};

    const QString type = props.value(QStringLiteral("type")).toString();
    if (type == QLatin1String("separator")) {
        --budget;
        return QVariantMap{
            {QStringLiteral("id"), nodeId},
            {QStringLiteral("separator"), true},
            {QStringLiteral("label"), QString()},
            {QStringLiteral("enabled"), false},
            {QStringLiteral("hasSubmenu"), false},
            {QStringLiteral("children"), QVariantList{}},
            {QStringLiteral("toggleType"), QString()},
            {QStringLiteral("toggleState"), -1},
            {QStringLiteral("iconSource"), QString()},
            {QStringLiteral("shortcut"), QString()},
            {QStringLiteral("disposition"), QString()},
        };
    }

    const QString rawLabel = props.value(QStringLiteral("label")).toString();
    const QString label = TrayParser::unescapeMenuMnemonic(rawLabel);
    if (label.isEmpty())
        return {};

    --budget;
    const bool enabled = props.value(QStringLiteral("enabled"), true).toBool();
    const QString childrenDisplay = props.value(QStringLiteral("children-display")).toString();
    const bool hasSubmenu = (childrenDisplay == QLatin1String("submenu")) || !children.isEmpty();
    const QString toggleType = props.value(QStringLiteral("toggle-type")).toString();
    const int toggleState = props.value(QStringLiteral("toggle-state"), -1).toInt();

    QString iconSource = props.value(QStringLiteral("icon-name")).toString().trimmed();
    if (iconSource.isEmpty() && props.contains(QStringLiteral("icon-data"))) {
        iconSource = TrayParser::encodePngBytesToDataUri(
            props.value(QStringLiteral("icon-data")).toByteArray());
    }
    const QString shortcut = props.contains(QStringLiteral("shortcut"))
        ? TrayParser::formatMenuShortcut(props.value(QStringLiteral("shortcut")))
        : QString();
    const QString disposition = props.value(QStringLiteral("disposition")).toString();

    return QVariantMap{
        {QStringLiteral("id"), nodeId},
        {QStringLiteral("separator"), false},
        {QStringLiteral("label"), label},
        {QStringLiteral("enabled"), enabled},
        {QStringLiteral("hasSubmenu"), hasSubmenu},
        {QStringLiteral("children"), children},
        {QStringLiteral("toggleType"), toggleType},
        {QStringLiteral("toggleState"), toggleState},
        {QStringLiteral("iconSource"), iconSource},
        {QStringLiteral("shortcut"), shortcut},
        {QStringLiteral("disposition"), disposition},
    };
}

QVariantList parseDBusMenuChildren(const QDBusArgument &childrenArray, int depth, int &budget)
{
    QVariantList items;
    if (childrenArray.currentType() != QDBusArgument::ArrayType)
        return items;
    childrenArray.beginArray();
    while (!childrenArray.atEnd()) {
        QDBusVariant childVar;
        childrenArray >> childVar;
        if (budget <= 0 || depth > kMaxMenuDepth)
            continue;
        const QVariant inner = childVar.variant();
        if (!inner.canConvert<QDBusArgument>())
            continue;
        const QDBusArgument childArg = inner.value<QDBusArgument>();
        const QVariantMap node = parseDBusMenuNode(childArg, depth, budget);
        if (!node.isEmpty())
            items.append(node);
    }
    childrenArray.endArray();
    return items;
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
    int budget = kMaxMenuNodes;
    rootArg.beginStructure();
    rootArg >> rootId >> rootProps;
    if (rootArg.currentType() == QDBusArgument::ArrayType)
        items = parseDBusMenuChildren(rootArg, 1, budget);
    rootArg.endStructure();
    return items;
}

bool patchSubmenuChildren(QVariantList &nodes, int targetId, const QVariantList &children)
{
    for (int i = 0; i < nodes.size(); ++i) {
        QVariantMap node = nodes.at(i).toMap();
        if (node.value(QStringLiteral("id")).toInt() == targetId) {
            node.insert(QStringLiteral("hasSubmenu"), true);
            node.insert(QStringLiteral("children"), children);
            nodes[i] = node;
            return true;
        }
        QVariantList nested = node.value(QStringLiteral("children")).toList();
        if (!nested.isEmpty() && patchSubmenuChildren(nested, targetId, children)) {
            node.insert(QStringLiteral("children"), nested);
            nodes[i] = node;
            return true;
        }
    }
    return false;
}

class TrayItemSignalRelay : public QObject
{
    Q_OBJECT
public:
    explicit TrayItemSignalRelay(std::function<void()> callback, QObject *parent = nullptr)
        : QObject(parent)
        , m_callback(std::move(callback))
    {}

public slots:
    void trigger()
    {
        if (m_callback)
            m_callback();
    }

private:
    std::function<void()> m_callback;
};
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
            for (auto it = m_itemWatchers.begin(); it != m_itemWatchers.end(); ++it)
                it.value()->deleteLater();
            m_itemWatchers.clear();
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
    closeMenu();
    for (auto it = m_itemWatchers.begin(); it != m_itemWatchers.end(); ++it)
        it.value()->deleteLater();
    m_itemWatchers.clear();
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
            for (auto it = m_itemWatchers.begin(); it != m_itemWatchers.end(); ++it)
                it.value()->deleteLater();
            m_itemWatchers.clear();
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
                unwatchItemSignals(it.key());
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
    if (m_menuItemId == registration)
        closeMenu(registration);
    unwatchItemSignals(registration);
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
        rec.tooltipText = !tooltip.isEmpty() ? tooltip : rec.title;
        rec.status = props.value(QStringLiteral("Status"), QStringLiteral("Active")).toString();

        rec.iconName = props.value(QStringLiteral("IconName")).toString().trimmed();
        if (rec.iconName.isEmpty()) {
            rec.iconDataUri = TrayParser::encodePixmapsToDataUri(
                extractPixmaps(props.value(QStringLiteral("IconPixmap"))));
        }
        rec.attentionIconName = props.value(QStringLiteral("AttentionIconName")).toString().trimmed();
        if (rec.attentionIconName.isEmpty()) {
            rec.attentionIconDataUri = TrayParser::encodePixmapsToDataUri(
                extractPixmaps(props.value(QStringLiteral("AttentionIconPixmap"))));
        }
        rec.overlayIconName = props.value(QStringLiteral("OverlayIconName")).toString().trimmed();
        if (rec.overlayIconName.isEmpty()) {
            rec.overlayIconDataUri = TrayParser::encodePixmapsToDataUri(
                extractPixmaps(props.value(QStringLiteral("OverlayIconPixmap"))), 16);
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
    if (m_itemWatchers.contains(key))
        return;
    auto *relay = new TrayItemSignalRelay([this, key]() {
        if (m_active)
            fetchItem(key);
    }, this);
    for (const char *sig : {"NewTitle", "NewIcon", "NewAttentionIcon", "NewOverlayIcon",
                            "NewStatus", "NewToolTip", "NewMenu"}) {
        m_bus.connect(service, path, QString::fromLatin1(kItemIface), QString::fromLatin1(sig),
                      relay, SLOT(trigger()));
    }
    m_itemWatchers.insert(key, relay);
}

void SystemTrayHostControl::unwatchItemSignals(const QString &key)
{
    QObject *relay = m_itemWatchers.take(key);
    if (relay)
        relay->deleteLater();
}

void SystemTrayHostControl::watchMenuSignals(const QString &service, const QString &menuPath)
{
    if (m_watchedMenuService == service && m_watchedMenuPath == menuPath)
        return;
    unwatchMenuSignals();
    m_watchedMenuService = service;
    m_watchedMenuPath = menuPath;
    m_bus.connect(service, menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("LayoutUpdated"),
                  this, SLOT(onMenuLayoutUpdated(uint,int)));
    m_bus.connect(service, menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("ItemsPropertiesUpdated"),
                  this, SLOT(onMenuItemsPropertiesUpdated(QVariantList,QVariantList)));
}

void SystemTrayHostControl::unwatchMenuSignals()
{
    if (m_watchedMenuService.isEmpty() || m_watchedMenuPath.isEmpty())
        return;
    m_bus.disconnect(m_watchedMenuService, m_watchedMenuPath, QString::fromLatin1(kMenuIface),
                     QStringLiteral("LayoutUpdated"), this, SLOT(onMenuLayoutUpdated(uint,int)));
    m_bus.disconnect(m_watchedMenuService, m_watchedMenuPath, QString::fromLatin1(kMenuIface),
                     QStringLiteral("ItemsPropertiesUpdated"),
                     this, SLOT(onMenuItemsPropertiesUpdated(QVariantList,QVariantList)));
    m_watchedMenuService.clear();
    m_watchedMenuPath.clear();
}

void SystemTrayHostControl::onMenuLayoutUpdated(uint, int parentId)
{
    if (!m_active || m_menuItemId.isEmpty() || !m_records.contains(m_menuItemId))
        return;
    const TrayRecord rec = m_records.value(m_menuItemId);
    if (rec.menuPath.isEmpty() || rec.menuPath == QLatin1String("/"))
        return;
    const quint64 serial = ++m_menuRequestSerial;
    fetchMenuLayout(m_menuItemId, rec.service, rec.menuPath, parentId, serial, parentId != 0);
}

void SystemTrayHostControl::onMenuItemsPropertiesUpdated(const QVariantList &, const QVariantList &)
{
    if (!m_active || m_menuItemId.isEmpty() || !m_records.contains(m_menuItemId))
        return;
    const TrayRecord rec = m_records.value(m_menuItemId);
    if (rec.menuPath.isEmpty() || rec.menuPath == QLatin1String("/"))
        return;
    const quint64 serial = ++m_menuRequestSerial;
    fetchMenuLayout(m_menuItemId, rec.service, rec.menuPath, 0, serial, false);
}

void SystemTrayHostControl::rebuildItems()
{
    QVariantList next;
    for (const QString &key : m_order) {
        const TrayRecord rec = m_records.value(key);
        if (!rec.visible)
            continue;
        const bool needsAttention = rec.status.compare(QLatin1String("NeedsAttention"), Qt::CaseInsensitive) == 0;
        const QString normalIcon = !rec.iconName.isEmpty() ? rec.iconName : rec.iconDataUri;
        const QString attentionIcon = !rec.attentionIconName.isEmpty()
            ? rec.attentionIconName : rec.attentionIconDataUri;
        const QString effectiveIcon = needsAttention && !attentionIcon.isEmpty() ? attentionIcon : normalIcon;
        const QString overlayIcon = !rec.overlayIconName.isEmpty()
            ? rec.overlayIconName : rec.overlayIconDataUri;

        QVariantMap map;
        map.insert(QStringLiteral("id"), rec.key);
        map.insert(QStringLiteral("itemId"), rec.itemId);
        map.insert(QStringLiteral("title"), rec.title.isEmpty() ? rec.service : rec.title);
        map.insert(QStringLiteral("toolTipText"), rec.tooltipText.isEmpty()
            ? (rec.title.isEmpty() ? rec.service : rec.title) : rec.tooltipText);
        map.insert(QStringLiteral("status"), rec.status);
        map.insert(QStringLiteral("needsAttention"), needsAttention);
        map.insert(QStringLiteral("iconName"), rec.iconName);
        map.insert(QStringLiteral("iconSource"), effectiveIcon);
        map.insert(QStringLiteral("overlayIconSource"), overlayIcon);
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

bool SystemTrayHostControl::contextMenu(const QString &key, int x, int y)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.path, QString::fromLatin1(kItemIface), QStringLiteral("ContextMenu"));
    msg << x << y;
    m_bus.asyncCall(msg);
    return true;
}

bool SystemTrayHostControl::scroll(const QString &key, int delta, bool horizontal)
{
    if (!m_active || !m_records.contains(key) || delta == 0)
        return false;
    const TrayRecord rec = m_records.value(key);
    QDBusMessage msg = QDBusMessage::createMethodCall(
        rec.service, rec.path, QString::fromLatin1(kItemIface), QStringLiteral("Scroll"));
    msg << delta << (horizontal ? QStringLiteral("horizontal") : QStringLiteral("vertical"));
    m_bus.asyncCall(msg);
    return true;
}

void SystemTrayHostControl::sendMenuEvent(const QString &service, const QString &menuPath,
                                          int commandId, const QString &eventId)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(
        service, menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("Event"));
    const uint timestamp = static_cast<uint>(QDateTime::currentSecsSinceEpoch());
    msg << commandId << eventId << QVariant::fromValue(QDBusVariant(QString())) << timestamp;
    m_bus.asyncCall(msg);
}

void SystemTrayHostControl::fetchMenuLayout(const QString &key, const QString &service,
                                            const QString &menuPath, int parentId,
                                            quint64 serial, bool isSubmenu)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(
        service, menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("GetLayout"));
    msg << parentId << -1 << QStringList{};
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
            [this, watcher, key, service, menuPath, parentId, serial, isSubmenu]() {
        watcher->deleteLater();
        if (!m_active || serial != m_menuRequestSerial || watcher->isError())
            return;
        const QList<QVariant> args = watcher->reply().arguments();
        if (args.size() < 2)
            return;
        const QVariantList parsed = parseDBusMenuLayout(args.at(1));
        if (isSubmenu && parentId != 0) {
            if (m_menuItemId == key) {
                patchSubmenuChildren(m_menuItems, parentId, parsed);
                ++m_menuSerial;
                emit submenuLoaded(key, parentId, parsed);
                emit menuItemsChanged();
            }
            sendMenuEvent(service, menuPath, parentId, QStringLiteral("opened"));
            return;
        }
        m_menuItemId = key;
        m_menuItems = parsed;
        ++m_menuSerial;
        watchMenuSignals(service, menuPath);
        sendMenuEvent(service, menuPath, 0, QStringLiteral("opened"));
        emit menuItemsChanged();
    });
}

bool SystemTrayHostControl::requestMenu(const QString &key)
{
    if (!m_active || !m_records.contains(key))
        return false;
    const TrayRecord rec = m_records.value(key);
    if (rec.menuPath.isEmpty() || rec.menuPath == QLatin1String("/"))
        return false;

    const quint64 serial = ++m_menuRequestSerial;
    QDBusMessage about = QDBusMessage::createMethodCall(
        rec.service, rec.menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("AboutToShow"));
    about << 0;
    auto *aboutWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(about), this);
    connect(aboutWatcher, &QDBusPendingCallWatcher::finished, this,
            [this, aboutWatcher, key, rec, serial]() {
        aboutWatcher->deleteLater();
        if (!m_active || serial != m_menuRequestSerial)
            return;
        fetchMenuLayout(key, rec.service, rec.menuPath, 0, serial, false);
    });
    return true;
}

bool SystemTrayHostControl::requestSubmenu(const QString &key, int menuId)
{
    if (!m_active || !m_records.contains(key) || menuId == 0)
        return false;
    const TrayRecord rec = m_records.value(key);
    if (rec.menuPath.isEmpty() || rec.menuPath == QLatin1String("/"))
        return false;

    const quint64 serial = ++m_menuRequestSerial;
    QDBusMessage about = QDBusMessage::createMethodCall(
        rec.service, rec.menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("AboutToShow"));
    about << menuId;
    auto *aboutWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(about), this);
    connect(aboutWatcher, &QDBusPendingCallWatcher::finished, this,
            [this, aboutWatcher, key, rec, menuId, serial]() {
        aboutWatcher->deleteLater();
        if (!m_active || serial != m_menuRequestSerial)
            return;
        fetchMenuLayout(key, rec.service, rec.menuPath, menuId, serial, true);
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
    sendMenuEvent(rec.service, rec.menuPath, commandId, QStringLiteral("clicked"));
    return true;
}

void SystemTrayHostControl::closeMenu(const QString &key)
{
    ++m_menuRequestSerial;
    const QString targetKey = key.isEmpty() ? m_menuItemId : key;
    if (!targetKey.isEmpty() && m_records.contains(targetKey)) {
        const TrayRecord rec = m_records.value(targetKey);
        if (!rec.menuPath.isEmpty() && rec.menuPath != QLatin1String("/"))
            sendMenuEvent(rec.service, rec.menuPath, 0, QStringLiteral("closed"));
    }
    unwatchMenuSignals();
    if (!m_menuItems.isEmpty() || !m_menuItemId.isEmpty()) {
        m_menuItems.clear();
        m_menuItemId.clear();
        ++m_menuSerial;
        emit menuItemsChanged();
    }
}

void SystemTrayHostControl::cancelPendingMenu()
{
    ++m_menuRequestSerial;
}

#include "systemtrayhostcontrol.moc"
