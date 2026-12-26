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
#include <QSet>
#include <functional>
#include <utility>

namespace {
constexpr auto kWatcherService = "org.kde.StatusNotifierWatcher";
constexpr auto kWatcherPath = "/StatusNotifierWatcher";
constexpr auto kWatcherIface = "org.kde.StatusNotifierWatcher";
constexpr auto kItemIface = "org.kde.StatusNotifierItem";
constexpr auto kPropsIface = "org.freedesktop.DBus.Properties";
constexpr int kMaxTrayItems = 48;
constexpr int kItemRefreshIntervalMs = 10;
constexpr auto kItemSignals = {"NewTitle", "NewIcon", "NewAttentionIcon", "NewOverlayIcon",
                               "NewStatus", "NewToolTip", "NewMenu"};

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

QList<TrayPixmapData> extractPixmaps(const QVariant &raw, bool &hasEntries)
{
    QList<TrayPixmapData> result;
    if (raw.canConvert<QDBusArgument>()) {
        const QDBusArgument arg = raw.value<QDBusArgument>();
        if (arg.currentType() == QDBusArgument::ArrayType) {
            arg.beginArray();
            hasEntries = !arg.atEnd();
            for (int count = 0; count < TrayParser::maxPixmapEntries && !arg.atEnd(); ++count) {
                SniPixmap item;
                arg >> item;
                if (TrayParser::isValidPixmap(item.width, item.height, item.bytes.size()))
                    result.append({item.width, item.height, item.bytes});
            }
            arg.endArray();
        }
    }
    return result;
}

QPair<QString, QString> extractTooltip(const QVariant &raw)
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
        // The tooltip bitmap is not used. Advance without decoding its payload.
        arg.asVariant();
    }
    arg >> title >> body;
    arg.endStructure();
    const QString cleanTitle = TrayParser::cleanDisplayText(title.left(512));
    QStringList lines;
    for (const QString &line : body.left(1024).split(QLatin1Char('\n'))) {
        const QString cleaned = TrayParser::cleanDisplayText(line);
        if (!cleaned.isEmpty() && cleaned != cleanTitle)
            lines.append(cleaned);
        if (lines.size() == 4)
            break;
    }
    return {cleanTitle, lines.join(QLatin1Char('\n'))};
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
            QDBusServiceWatcher::WatchForOwnerChange,
            this);
        connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
                [this](const QString &, const QString &oldOwner, const QString &newOwner) {
            if (!m_active)
                return;
            if (!oldOwner.isEmpty())
                clearItems();
            if (!newOwner.isEmpty())
                startHost();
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
    m_bus.asyncCall(reg, kCallTimeoutMs);
    refresh();
}

void SystemTrayHostControl::stopHost()
{
    clearItems();
    if (!m_hostServiceName.isEmpty()) {
        m_bus.unregisterService(m_hostServiceName);
        m_hostServiceName.clear();
    }
}

void SystemTrayHostControl::setAvailable(bool available)
{
    if (m_available == available)
        return;
    m_available = available;
    emit availableChanged();
}

void SystemTrayHostControl::clearItems()
{
    ++m_discoveryGeneration;
    m_discovering = false;
    m_discoveryDirty = false;
    closeMenu();
    const auto keys = m_order;
    for (const QString &key : keys)
        removeItem(key);
    setAvailable(false);
}

void SystemTrayHostControl::refresh()
{
    if (!m_active)
        return;
    if (m_discovering) {
        m_discoveryDirty = true;
        return;
    }
    m_discovering = true;
    const quint64 generation = m_discoveryGeneration;
    const quint64 revision = m_membershipRevision;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kWatcherService),
        QString::fromLatin1(kWatcherPath),
        QString::fromLatin1(kPropsIface),
        QStringLiteral("Get"));
    msg << QString::fromLatin1(kWatcherIface) << QStringLiteral("RegisteredStatusNotifierItems");

    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, generation, revision]() {
        watcher->deleteLater();
        if (!m_active || generation != m_discoveryGeneration)
            return;
        m_discovering = false;
        const bool refreshAgain = std::exchange(m_discoveryDirty, false);
        if (revision != m_membershipRevision) {
            refresh();
            return;
        }
        QDBusPendingReply<QDBusVariant> reply = *watcher;
        if (reply.isError()) {
            if (m_records.isEmpty())
                setAvailable(false);
        } else {
            setAvailable(true);
            const QStringList registrations = reply.value().variant().toStringList().mid(0, kMaxTrayItems);
            const QSet<QString> incoming(registrations.begin(), registrations.end());
            const auto existing = m_order;
            for (const QString &key : existing) {
                if (!incoming.contains(key))
                    removeItem(key);
            }
            for (const QString &key : registrations) {
                auto entry = m_records.find(key);
                if (entry == m_records.end())
                    addItem(key);
                else
                    scheduleItemRefresh(entry.value());
            }
        }
        if (refreshAgain)
            refresh();
    });
}

void SystemTrayHostControl::onItemRegistered(const QString &key)
{
    if (!m_active)
        return;
    ++m_membershipRevision;
    setAvailable(true);
    addItem(key);
}

void SystemTrayHostControl::onItemUnregistered(const QString &key)
{
    if (!m_active)
        return;
    ++m_membershipRevision;
    removeItem(key);
}

void SystemTrayHostControl::addItem(const QString &key)
{
    if (key.size() > 1024 || m_records.size() >= kMaxTrayItems || m_records.contains(key))
        return;
    const auto [service, path] = TrayParser::splitServiceAndPath(key);
    if (service.isEmpty() || path.isEmpty())
        return;

    TrayRecord record;
    record.service = service;
    record.path = path;
    const quint64 generation = ++m_nextItemGeneration;
    record.generation = generation;
    auto *relay = new TrayItemSignalRelay([this, key, generation]() {
        auto entry = m_records.find(key);
        if (entry != m_records.end() && entry->generation == generation)
            scheduleItemRefresh(entry.value());
    }, this);
    record.relay = relay;
    record.refreshTimer = new QTimer(relay);
    record.refreshTimer->setSingleShot(true);
    record.refreshTimer->setTimerType(Qt::PreciseTimer);
    record.refreshTimer->setInterval(kItemRefreshIntervalMs);
    connect(record.refreshTimer, &QTimer::timeout, relay, [this, key]() { fetchItem(key); });
    for (const char *signal : kItemSignals)
        m_bus.connect(service, path, QString::fromLatin1(kItemIface), QString::fromLatin1(signal),
                      relay, SLOT(trigger()));

    m_order.append(key);
    m_records.insert(key, std::move(record));
    fetchItem(key);
}

void SystemTrayHostControl::removeItem(const QString &key)
{
    auto entry = m_records.find(key);
    if (entry == m_records.end())
        return;
    if (m_menuItemId == key)
        closeMenu(key);
    if (m_pendingMenuKey == key)
        failMenuRequest(key);
    entry->refreshTimer->stop();
    for (const char *signal : kItemSignals)
        m_bus.disconnect(entry->service, entry->path, QString::fromLatin1(kItemIface),
                         QString::fromLatin1(signal), entry->relay, SLOT(trigger()));
    entry->relay->deleteLater();
    m_records.erase(entry);
    m_order.removeAll(key);
    m_items.remove(key);
    m_allItems.remove(key);
}

void SystemTrayHostControl::scheduleItemRefresh(TrayRecord &record)
{
    record.dirty = true;
    if (!record.fetching && !record.refreshTimer->isActive())
        record.refreshTimer->start();
}

void SystemTrayHostControl::fetchItem(const QString &key)
{
    auto entry = m_records.find(key);
    if (entry == m_records.end() || entry->fetching)
        return;
    entry->fetching = true;
    entry->dirty = false;
    const quint64 generation = entry->generation;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        entry->service, entry->path, QString::fromLatin1(kPropsIface), QStringLiteral("GetAll"));
    msg << QString::fromLatin1(kItemIface);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), entry->relay);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, key, generation]() {
        watcher->deleteLater();
        auto current = m_records.find(key);
        if (current == m_records.end() || current->generation != generation)
            return;
        current->fetching = false;
        if (current->dirty)
            scheduleItemRefresh(current.value());
        QDBusPendingReply<QVariantMap> reply = *watcher;
        if (!reply.isError())
            updateItem(key, current.value(), reply.value());
    });
}

void SystemTrayHostControl::updateItem(const QString &key, TrayRecord &record, const QVariantMap &props)
{
    record.itemId = props.value(QStringLiteral("Id")).toString().left(256);
    const QString title = TrayParser::cleanDisplayText(props.value(QStringLiteral("Title")).toString().left(512));
    const auto [tooltipTitle, tooltipBody] = extractTooltip(props.value(QStringLiteral("ToolTip")));
    record.title = !title.isEmpty() ? title : (!tooltipTitle.isEmpty() ? tooltipTitle : record.itemId);
    record.tooltipTitle = tooltipTitle;
    record.tooltipText = tooltipTitle;
    if (!tooltipBody.isEmpty()) {
        if (!record.tooltipText.isEmpty())
            record.tooltipText.append(QLatin1Char('\n'));
        record.tooltipText.append(tooltipBody);
    }
    record.status = props.value(QStringLiteral("Status"), QStringLiteral("Active")).toString().left(32);

    const auto icon = [&props](QLatin1StringView nameKey, QLatin1StringView pixmapKey,
                               QString &name, TrayParser::PixmapCache &cache, int size) {
        name = TrayParser::sanitizeIconSource(props.value(nameKey).toString());
        if (!name.isEmpty()) {
            cache = {};
            return name;
        }
        bool hasEntries = false;
        const auto pixmaps = extractPixmaps(props.value(pixmapKey), hasEntries);
        if (hasEntries && pixmaps.isEmpty())
            return cache.source;
        return TrayParser::encodePixmapsToDataUri(pixmaps, size, &cache);
    };
    record.iconDataUri = icon(QLatin1String("IconName"), QLatin1String("IconPixmap"),
                              record.iconName, record.iconCache, 64);
    record.attentionIconDataUri = icon(QLatin1String("AttentionIconName"), QLatin1String("AttentionIconPixmap"),
                                       record.attentionIconName, record.attentionIconCache, 64);
    record.overlayIconDataUri = icon(QLatin1String("OverlayIconName"), QLatin1String("OverlayIconPixmap"),
                                     record.overlayIconName, record.overlayIconCache, 32);

    const auto rawMenu = props.value(QStringLiteral("Menu"));
    QString menuPath = rawMenu.value<QDBusObjectPath>().path();
    if (menuPath.isEmpty())
        menuPath = rawMenu.toString();
    const bool menuChanged = record.menuPath != menuPath;
    const bool admitted = !TrayParser::isBuiltinPlasmaItem(record.itemId, record.title, record.service);
    const bool visible = admitted && TrayParser::shouldDisplayStatus(record.status);
    const bool wasVisible = record.visible;
    if (menuChanged || !admitted || (wasVisible && !visible)) {
        if (m_menuItemId == key)
            closeMenu(key);
        if (m_pendingMenuKey == key)
            failMenuRequest(key);
    }
    record.menuPath = std::move(menuPath);
    record.itemIsMenu = props.value(QStringLiteral("ItemIsMenu"), false).toBool();
    record.admitted = admitted;
    record.visible = visible;
    publishItem(key, record);
}

void SystemTrayHostControl::publishItem(const QString &key, const TrayRecord &record)
{
    if (!record.admitted) {
        m_items.remove(key);
        m_allItems.remove(key);
        return;
    }
    const bool attention = record.status.compare(QLatin1String("NeedsAttention"), Qt::CaseInsensitive) == 0;
    const bool passive = !TrayParser::shouldDisplayStatus(record.status);
    const QString title = record.title.isEmpty() ? record.service : record.title;
    const QVariantMap row{
        {QStringLiteral("itemKey"), key},
        {QStringLiteral("itemId"), record.itemId},
        {QStringLiteral("title"), title},
        {QStringLiteral("toolTipTitle"), record.tooltipTitle},
        {QStringLiteral("toolTipText"), record.tooltipText.isEmpty() ? title : record.tooltipText},
        {QStringLiteral("status"), record.status},
        {QStringLiteral("passive"), passive},
        {QStringLiteral("needsAttention"), attention},
        {QStringLiteral("iconName"), record.iconName},
        {QStringLiteral("iconSource"), attention && !record.attentionIconDataUri.isEmpty()
             ? record.attentionIconDataUri : record.iconDataUri},
        {QStringLiteral("overlayIconSource"), record.overlayIconDataUri},
        {QStringLiteral("hasMenu"), !record.menuPath.isEmpty() && record.menuPath != QLatin1String("/")},
        {QStringLiteral("itemIsMenu"), record.itemIsMenu},
    };
    m_allItems.upsert(key, row, m_order);
    if (record.visible)
        m_items.upsert(key, row, m_order);
    else
        m_items.remove(key);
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

#include "systemtrayhostcontrol.moc"
