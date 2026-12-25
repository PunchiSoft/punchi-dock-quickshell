// SPDX-License-Identifier: GPL-3.0-or-later
#include "systemtrayhostcontrol.h"
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QDateTime>
#include <algorithm>

namespace {
constexpr auto kMenuIface = "com.canonical.dbusmenu";
constexpr int kMaxMenuDepth = 4;
constexpr int kMaxMenuNodes = 256;

QVariantList parseDBusMenuChildren(const QDBusArgument &childrenArray, int depth, int &budget);

QVariantMap parseDBusMenuNode(const QDBusArgument &nodeArg, int depth, int &budget)
{
    if (budget <= 0 || depth > kMaxMenuDepth || nodeArg.currentType() != QDBusArgument::StructureType)
        return {};

    --budget;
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

    const bool enabled = props.value(QStringLiteral("enabled"), true).toBool();
    const QString childrenDisplay = props.value(QStringLiteral("children-display")).toString();
    const bool hasSubmenu = (childrenDisplay == QLatin1String("submenu")) || !children.isEmpty();
    const QString toggleType = props.value(QStringLiteral("toggle-type")).toString();
    const int toggleState = props.value(QStringLiteral("toggle-state"), -1).toInt();

    QString iconSource = TrayParser::sanitizeIconSource(
        props.value(QStringLiteral("icon-name")).toString());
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
    while (budget > 0 && depth <= kMaxMenuDepth && !childrenArray.atEnd()) {
        QDBusVariant childVar;
        childrenArray >> childVar;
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
    const quint64 serial = ++m_menuUpdateSerial;
    fetchMenuLayout(m_menuItemId, rec.service, rec.menuPath, parentId, serial, rec.generation, false);
}

void SystemTrayHostControl::onMenuItemsPropertiesUpdated(const QVariantList &, const QVariantList &)
{
    onMenuLayoutUpdated(0, 0);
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

bool SystemTrayHostControl::menuTargetMatches(const QString &key, const QString &menuPath,
                                             quint64 generation) const
{
    const auto record = m_records.constFind(key);
    return m_active && record != m_records.cend() && record->admitted
        && record->generation == generation && record->menuPath == menuPath;
}

void SystemTrayHostControl::failMenuRequest(QString key)
{
    if (m_pendingMenuKey != key)
        return;
    const int requestId = m_pendingMenuRequestId;
    cancelPendingMenu();
    emit menuRequestFinished(key, requestId, false);
}

void SystemTrayHostControl::fetchMenuLayout(const QString &key, const QString &service,
                                           const QString &menuPath, int parentId,
                                           quint64 serial, quint64 generation, bool opening)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(
        service, menuPath, QString::fromLatin1(kMenuIface), QStringLiteral("GetLayout"));
    msg << parentId << -1 << QStringList{};
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
            [this, watcher, key, service, menuPath, parentId, serial, generation, opening]() {
        watcher->deleteLater();
        if (opening ? serial != m_menuRequestSerial : (serial != m_menuUpdateSerial || m_menuItemId != key))
            return;
        if (!menuTargetMatches(key, menuPath, generation))
            return;
        const QList<QVariant> args = watcher->reply().arguments();
        if (watcher->isError() || args.size() < 2) {
            if (opening)
                failMenuRequest(key);
            return;
        }

        const QVariantList parsed = parseDBusMenuLayout(args.at(1));
        if (parentId != 0) {
            patchSubmenuChildren(m_menuItems, parentId, parsed);
            ++m_menuSerial;
            emit submenuLoaded(key, parentId, parsed);
            emit menuItemsChanged();
            sendMenuEvent(service, menuPath, parentId, QStringLiteral("opened"));
            return;
        }

        const bool actionable = std::any_of(parsed.cbegin(), parsed.cend(), [](const QVariant &entry) {
            const auto row = entry.toMap();
            return !row.value(QStringLiteral("separator")).toBool()
                && row.value(QStringLiteral("enabled")).toBool();
        });
        if (!actionable) {
            if (opening)
                failMenuRequest(key);
            else
                closeMenu(key);
            return;
        }

        const int requestId = m_pendingMenuRequestId;
        if (opening) {
            m_pendingMenuKey.clear();
            m_pendingMenuRequestId = 0;
            if (!m_menuItemId.isEmpty())
                closeMenu(m_menuItemId);
            m_openMenuRequestId = requestId;
        }
        m_menuItemId = key;
        m_menuItems = parsed;
        ++m_menuSerial;
        if (opening) {
            watchMenuSignals(service, menuPath);
            sendMenuEvent(service, menuPath, 0, QStringLiteral("opened"));
        }
        emit menuItemsChanged();
        if (opening)
            emit menuRequestFinished(key, requestId, true);
    });
}

bool SystemTrayHostControl::requestMenu(const QString &key, int requestId)
{
    const auto record = m_records.constFind(key);
    if (!m_active || record == m_records.cend() || !record->admitted
        || record->menuPath.isEmpty() || record->menuPath == QLatin1String("/"))
        return false;

    if (!m_pendingMenuKey.isEmpty())
        failMenuRequest(m_pendingMenuKey);
    const quint64 serial = ++m_menuRequestSerial;
    m_pendingMenuKey = key;
    m_pendingMenuRequestId = requestId;
    const QString service = record->service;
    const QString path = record->menuPath;
    const quint64 generation = record->generation;
    QDBusMessage about = QDBusMessage::createMethodCall(
        service, path, QString::fromLatin1(kMenuIface), QStringLiteral("AboutToShow"));
    about << 0;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(about, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, key, service, path, serial, generation]() {
        watcher->deleteLater();
        if (serial != m_menuRequestSerial || !menuTargetMatches(key, path, generation))
            return;
        // Some exporters omit AboutToShow but still serve GetLayout.
        if (watcher->error().type() == QDBusError::NoReply) {
            failMenuRequest(key);
            return;
        }
        fetchMenuLayout(key, service, path, 0, serial, generation, true);
    });
    return true;
}

bool SystemTrayHostControl::requestSubmenu(const QString &key, int menuId)
{
    const auto record = m_records.constFind(key);
    if (!m_active || m_menuItemId != key || record == m_records.cend() || menuId == 0)
        return false;

    const quint64 serial = ++m_menuUpdateSerial;
    const QString service = record->service;
    const QString path = record->menuPath;
    const quint64 generation = record->generation;
    QDBusMessage about = QDBusMessage::createMethodCall(
        service, path, QString::fromLatin1(kMenuIface), QStringLiteral("AboutToShow"));
    about << menuId;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(about, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, key, service, path, menuId, serial, generation]() {
        watcher->deleteLater();
        if (serial != m_menuUpdateSerial || m_menuItemId != key || !menuTargetMatches(key, path, generation))
            return;
        fetchMenuLayout(key, service, path, menuId, serial, generation, false);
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

void SystemTrayHostControl::closeMenu(const QString &key, int requestId)
{
    if (key.isEmpty() || key == m_pendingMenuKey)
        cancelPendingMenu(requestId);
    if (m_menuItemId.isEmpty() || (!key.isEmpty() && key != m_menuItemId)
        || (requestId != 0 && requestId != m_openMenuRequestId))
        return;
    ++m_menuUpdateSerial;
    if (!m_watchedMenuService.isEmpty() && !m_watchedMenuPath.isEmpty())
        sendMenuEvent(m_watchedMenuService, m_watchedMenuPath, 0, QStringLiteral("closed"));
    unwatchMenuSignals();
    m_menuItems.clear();
    m_menuItemId.clear();
    m_openMenuRequestId = 0;
    ++m_menuSerial;
    emit menuItemsChanged();
}

void SystemTrayHostControl::cancelPendingMenu(int requestId)
{
    if (requestId != 0 && requestId != m_pendingMenuRequestId)
        return;
    ++m_menuRequestSerial;
    m_pendingMenuKey.clear();
    m_pendingMenuRequestId = 0;
}
