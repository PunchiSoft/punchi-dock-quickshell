// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QScopeGuard>
#include <QtEndian>
#include <cstring>
#include <ctime>
#include <QImage>
#include <QBuffer>
#include "adapters/kde/native/tray/systemtrayhostcontrol.h"
#include "adapters/kde/native/tray/trayparser.h"

struct MockSniPixmap {
    int width = 0;
    int height = 0;
    QByteArray bytes;
};
Q_DECLARE_METATYPE(MockSniPixmap)

struct MockMenuNode {
    int id = 0;
    QVariantMap properties;
    QList<QDBusVariant> children;
};
Q_DECLARE_METATYPE(MockMenuNode)

QDBusArgument &operator<<(QDBusArgument &arg, const MockSniPixmap &p)
{
    arg.beginStructure();
    arg << p.width << p.height << p.bytes;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, MockSniPixmap &p)
{
    arg.beginStructure();
    arg >> p.width >> p.height >> p.bytes;
    arg.endStructure();
    return arg;
}

QDBusArgument &operator<<(QDBusArgument &arg, const MockMenuNode &node)
{
    arg.beginStructure();
    arg << node.id << node.properties;
    arg.beginArray(qMetaTypeId<QDBusVariant>());
    for (const QDBusVariant &child : node.children)
        arg << child;
    arg.endArray();
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, MockMenuNode &node)
{
    arg.beginStructure();
    arg >> node.id >> node.properties;
    arg.beginArray();
    while (!arg.atEnd()) {
        QDBusVariant child;
        arg >> child;
        node.children.append(child);
    }
    arg.endArray();
    arg.endStructure();
    return arg;
}

struct MockTooltip {
    QString title;
    QString body;
};
Q_DECLARE_METATYPE(MockTooltip)

QDBusArgument &operator<<(QDBusArgument &arg, const MockTooltip &tooltip)
{
    arg.beginStructure();
    arg << QString() << QList<MockSniPixmap>{} << tooltip.title << tooltip.body;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, MockTooltip &tooltip)
{
    QString icon;
    QList<MockSniPixmap> pixmaps;
    arg.beginStructure();
    arg >> icon >> pixmaps >> tooltip.title >> tooltip.body;
    arg.endStructure();
    return arg;
}

class RecordingItem : public QDBusVirtualObject
{
public:
    explicit RecordingItem(const QDBusConnection &connection) : bus(connection) {}

    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &) override
    {
        if (message.interface() == QLatin1String("org.freedesktop.DBus.Properties")
            && message.member() == QLatin1String("GetAll")) {
            ++requests;
            message.setDelayedReply(true);
            pending.append(message.createReply(QVariantMap{
                {QStringLiteral("Id"), QStringLiteral("spectacle")},
                {QStringLiteral("Title"), title},
                {QStringLiteral("IconPixmap"), QVariant::fromValue(QList<MockSniPixmap>{pixmap})},
                {QStringLiteral("ToolTip"), QVariant::fromValue(tooltip)},
            }));
            maxInFlight = std::max(maxInFlight, static_cast<int>(pending.size()));
            if (!holdReplies)
                sendReply();
            return true;
        }
        if (message.interface() == QLatin1String("org.kde.StatusNotifierItem")
            && message.member() == QLatin1String("Activate")) {
            ++activations;
            bus.send(message.createReply());
            return true;
        }
        return false;
    }

    bool sendReply() { return bus.send(pending.takeFirst()); }

    bool invalidate(const QString &member)
    {
        return bus.send(QDBusMessage::createSignal(QStringLiteral("/RecordingItem"),
            QStringLiteral("org.kde.StatusNotifierItem"), member));
    }

    void setFrame(int number)
    {
        const auto pixel = qToBigEndian<quint32>(0x80550000 | (number & 0xffff));
        for (qsizetype offset = 0; offset < pixmap.bytes.size(); offset += 4)
            memcpy(pixmap.bytes.data() + offset, &pixel, sizeof(pixel));
    }

    QDBusConnection bus;
    MockSniPixmap pixmap{256, 256, QByteArray(256 * 256 * 4, 0)};
    MockTooltip tooltip{QStringLiteral("Spectacle is Recording"),
                        QStringLiteral("Time recorded: 00:01\nClick to finish recording")};
    QString title = QStringLiteral("Spectacle");
    bool holdReplies = false;
    int activations = 0;
    int requests = 0;
    int maxInFlight = 0;
    QList<QDBusMessage> pending;
};

class MockWatcher : public QObject
{
    Q_OBJECT
public:
    QStringList registeredHosts;
    QStringList registeredItems;
};

class MockWatcherIfaceAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierWatcher")
public:
    explicit MockWatcherIfaceAdaptor(MockWatcher *parent)
        : QDBusAbstractAdaptor(parent), m_watcher(parent) {}

public slots:
    void RegisterStatusNotifierHost(const QString &service)
    {
        m_watcher->registeredHosts.append(service);
    }

private:
    MockWatcher *m_watcher;
};

class MockWatcherPropsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockWatcherPropsAdaptor(MockWatcher *parent)
        : QDBusAbstractAdaptor(parent), m_watcher(parent) {}

public slots:
    QDBusVariant Get(const QString &iface, const QString &prop)
    {
        if (iface == QLatin1String("org.kde.StatusNotifierWatcher")
            && prop == QLatin1String("RegisteredStatusNotifierItems")) {
            return QDBusVariant(m_watcher->registeredItems);
        }
        return QDBusVariant();
    }

private:
    MockWatcher *m_watcher;
};

class MockTrayApp : public QObject
{
    Q_OBJECT
public:
    QString itemId;
    QString title;
    QString status = QStringLiteral("Active");
    QString iconName;
    QString attentionIconName;
    QString menuPath = QStringLiteral("/");
    MockTooltip tooltip;
    QList<MockSniPixmap> pixmaps;
    int activateCount = 0;
    int secondaryCount = 0;
    int contextMenuCount = 0;
    int lastScrollDelta = 0;
    QString lastScrollOrientation;
};

class MockTrayAppProps : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockTrayAppProps(MockTrayApp *parent) : QDBusAbstractAdaptor(parent), m_app(parent) {}

public slots:
    QVariantMap GetAll(const QString &iface)
    {
        if (iface != QLatin1String("org.kde.StatusNotifierItem"))
            return {};
        QVariantMap map;
        map.insert(QStringLiteral("Id"), m_app->itemId);
        map.insert(QStringLiteral("Title"), m_app->title);
        map.insert(QStringLiteral("Status"), m_app->status);
        map.insert(QStringLiteral("IconName"), m_app->iconName);
        map.insert(QStringLiteral("AttentionIconName"), m_app->attentionIconName);
        map.insert(QStringLiteral("IconPixmap"), QVariant::fromValue(m_app->pixmaps));
        if (!m_app->tooltip.title.isEmpty() || !m_app->tooltip.body.isEmpty())
            map.insert(QStringLiteral("ToolTip"), QVariant::fromValue(m_app->tooltip));
        map.insert(QStringLiteral("Menu"), QVariant::fromValue(QDBusObjectPath(m_app->menuPath)));
        map.insert(QStringLiteral("ItemIsMenu"), false);
        return map;
    }

private:
    MockTrayApp *m_app;
};

class MockTrayAppIface : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.StatusNotifierItem")
public:
    explicit MockTrayAppIface(MockTrayApp *parent) : QDBusAbstractAdaptor(parent), m_app(parent) {}

public slots:
    void Activate(int, int) { ++m_app->activateCount; }
    void SecondaryActivate(int, int) { ++m_app->secondaryCount; }
    void ContextMenu(int, int) { ++m_app->contextMenuCount; }
    void Scroll(int delta, const QString &orientation)
    {
        m_app->lastScrollDelta = delta;
        m_app->lastScrollOrientation = orientation;
    }

private:
    MockTrayApp *m_app;
};

class MockDBusMenu : public QObject
{
    Q_OBJECT
public:
    QList<int> aboutToShowIds;
    QList<QPair<int, QString>> events;
    bool dynamicMoreAdded = false;
    bool noActions = false;
    bool empty = false;
};

class MockDBusMenuAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "com.canonical.dbusmenu")
public:
    explicit MockDBusMenuAdaptor(MockDBusMenu *parent)
        : QDBusAbstractAdaptor(parent), m_menu(parent) {}

public slots:
    bool AboutToShow(int id)
    {
        m_menu->aboutToShowIds.append(id);
        if (id == 115)
            m_menu->dynamicMoreAdded = true;
        return true;
    }

    uint GetLayout(int parentId, int, const QStringList &, MockMenuNode &layout)
    {
        auto makeNode = [](int id, const QVariantMap &props, const QList<QDBusVariant> &children = {}) {
            MockMenuNode n;
            n.id = id;
            n.properties = props;
            n.children = children;
            return QDBusVariant(QVariant::fromValue(n));
        };

        QList<QDBusVariant> moreChildren = {
            makeNode(105, {{QStringLiteral("label"), QStringLiteral("Older__Chat_1")}}),
            makeNode(106, {{QStringLiteral("label"), QStringLiteral("Older Chat 2")}}),
        };
        if (m_menu->dynamicMoreAdded) {
            moreChildren.append(makeNode(107, {{QStringLiteral("label"), QStringLiteral("Dynamic Chat")}}));
        }

        if (parentId == 115) {
            layout.id = 115;
            layout.properties = {{QStringLiteral("children-display"), QStringLiteral("submenu")},
                                 {QStringLiteral("label"), QStringLiteral("More")}};
            layout.children = moreChildren;
            return 2;
        }

        layout.id = 0;
        layout.properties = {{QStringLiteral("children-display"), QStringLiteral("submenu")}};
        layout.children = {
            makeNode(101, {{QStringLiteral("label"), QStringLiteral("Recent")},
                           {QStringLiteral("enabled"), false}}),
            makeNode(102, {{QStringLiteral("label"), QStringLiteral("Revisar router")},
                           {QStringLiteral("toggle-type"), QStringLiteral("checkmark")},
                           {QStringLiteral("toggle-state"), 1}}),
            makeNode(115, {{QStringLiteral("label"), QStringLiteral("More")},
                           {QStringLiteral("children-display"), QStringLiteral("submenu")}},
                     moreChildren),
            makeNode(116, {{QStringLiteral("type"), QStringLiteral("separator")}}),
            makeNode(117, {{QStringLiteral("label"), QStringLiteral("_New Chat")},
                           {QStringLiteral("shortcut"), QStringList{QStringLiteral("Control"), QStringLiteral("n")}}}),
            makeNode(118, {{QStringLiteral("type"), QStringLiteral("separator")}}),
            makeNode(119, {{QStringLiteral("label"), QStringLiteral("Open ChatGPT")}}),
            makeNode(120, {{QStringLiteral("type"), QStringLiteral("separator")}}),
            makeNode(121, {{QStringLiteral("label"), QStringLiteral("Quit")}}),
        };
        if (m_menu->empty)
            layout.children.clear();
        else if (m_menu->noActions)
            layout.children = {layout.children.at(0), layout.children.at(3)};
        return 1;
    }

    void Event(int id, const QString &eventId, const QDBusVariant &, uint)
    {
        m_menu->events.append({id, eventId});
    }

private:
    MockDBusMenu *m_menu;
};

class SystemTrayHostTest : public QObject
{
    Q_OBJECT
private slots:
    void filtersBuiltinPlasmaAndParsesHelpers()
    {
        QVERIFY(TrayParser::isDiscoverNotifierItem(QStringLiteral("org.kde.DiscoverNotifier")));
        QVERIFY(TrayParser::isDiscoverNotifierItem(
            QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier")));
        QVERIFY(!TrayParser::isDiscoverNotifierItem(QStringLiteral("org.kde.DiscoverNotifier.spoof")));
        QVERIFY(!TrayParser::isDiscoverNotifierItem(QString()));

        QVERIFY(!TrayParser::isBuiltinPlasmaItem(
            QStringLiteral("org.kde.DiscoverNotifier"), QStringLiteral("Updates"), QStringLiteral("org.kde.DiscoverNotifier")));
        QVERIFY(!TrayParser::isBuiltinPlasmaItem(
            QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier"),
            QStringLiteral("Actualizaciones"), QStringLiteral(":1.293")));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(
            QStringLiteral("unrelated"), QStringLiteral("DiscoverNotifier"), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.klipper"), QString(), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.plasma.networkmanagement"), QString(), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.plasma.volume"), QString(), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.plasma.battery"), QString(), QString()));
        QVERIFY(!TrayParser::isBuiltinPlasmaItem(QStringLiteral("steam"), QStringLiteral("Steam"), QString()));
        QVERIFY(!TrayParser::shouldDisplayStatus(QStringLiteral("Passive")));
        QVERIFY(TrayParser::shouldDisplayStatus(QStringLiteral("Active")));
        QVERIFY(TrayParser::shouldDisplayStatus(QStringLiteral("NeedsAttention")));

        QCOMPARE(TrayParser::unescapeMenuMnemonic(QStringLiteral("_New Chat")), QStringLiteral("New Chat"));
        QCOMPARE(TrayParser::unescapeMenuMnemonic(QStringLiteral("Older__Chat_1")), QStringLiteral("Older_Chat1"));

        QByteArray px16(16 * 16 * 4, '\x11');
        QByteArray px32(32 * 32 * 4, '\x22');
        const QString uri = TrayParser::encodePixmapsToDataUri({{16, 16, px16}, {32, 32, px32}}, 24);
        QVERIFY(uri.startsWith(QStringLiteral("data:image/png;base64,")));
        const QByteArray decoded = QByteArray::fromBase64(uri.mid(QStringLiteral("data:image/png;base64,").size()).toLatin1());
        const QImage img = QImage::fromData(decoded, "PNG");
        QCOMPARE(img.width(), 32);

        QBuffer buf;
        QVERIFY(buf.open(QIODevice::WriteOnly));
        QImage small(8, 8, QImage::Format_ARGB32);
        small.fill(Qt::red);
        QVERIFY(small.save(&buf, "PNG"));
        QVERIFY(TrayParser::encodePngBytesToDataUri(buf.data()).startsWith(QStringLiteral("data:image/png;base64,")));
    }

    void coalescesRecordingFramesAndRejectsRetiredReplies()
    {
        qDBusRegisterMetaType<MockSniPixmap>();
        qDBusRegisterMetaType<QList<MockSniPixmap>>();
        qDBusRegisterMetaType<MockTooltip>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        const QString watcherService = QStringLiteral("org.kde.StatusNotifierWatcher");
        const QString watcherPath = QStringLiteral("/StatusNotifierWatcher");
        const QString recordingPath = QStringLiteral("/RecordingItem");
        const QString recordingKey = bus.baseService() + recordingPath;
        MockWatcher watcher;
        new MockWatcherIfaceAdaptor(&watcher);
        new MockWatcherPropsAdaptor(&watcher);
        QVERIFY(bus.registerService(watcherService));
        auto unregister = qScopeGuard([&] {
            bus.unregisterService(watcherService);
            bus.unregisterObject(watcherPath);
            bus.unregisterObject(recordingPath);
            bus.unregisterObject(QStringLiteral("/Neighbor"));
        });
        QVERIFY(bus.registerObject(watcherPath, &watcher));

        RecordingItem recording(bus);
        recording.setFrame(6);
        QVERIFY(bus.registerVirtualObject(recordingPath, &recording));
        MockTrayApp neighbor;
        neighbor.itemId = QStringLiteral("spectacle");
        neighbor.title = QStringLiteral("Other app with the same ID");
        neighbor.iconName = QStringLiteral("applications-other");
        new MockTrayAppProps(&neighbor);
        new MockTrayAppIface(&neighbor);
        QVERIFY(bus.registerObject(QStringLiteral("/Neighbor"), &neighbor));
        const auto membershipSignal = [&](const QString &member) {
            auto signal = QDBusMessage::createSignal(watcherPath, watcherService, member);
            signal << recordingKey;
            return bus.send(signal);
        };
        watcher.registeredItems = {recordingKey, bus.baseService() + QStringLiteral("/Neighbor")};

        const QString connectionName = QStringLiteral("punchi-tray-test-client");
        const auto client = QDBusConnection::connectToBus(QDBusConnection::SessionBus, connectionName);
        auto disconnect = qScopeGuard([&] { QDBusConnection::disconnectFromBus(connectionName); });
        QVERIFY(client.isConnected());
        SystemTrayHostControl host(nullptr, client);
        recording.holdReplies = true;
        host.setActive(true);
        auto *model = host.items();
        QAbstractItemModelTester contract(model, QAbstractItemModelTester::FailureReportingMode::QtTest);
        QTRY_COMPARE(recording.pending.size(), 1);
        QTRY_COMPARE(model->rowCount(), 1);
        QSignalSpy initialInsertions(model, &QAbstractItemModel::rowsInserted);
        watcher.registeredItems.removeAll(recordingKey);
        QVERIFY(membershipSignal(QStringLiteral("StatusNotifierItemUnregistered")));
        QVERIFY(recording.sendReply());
        watcher.registeredItems.prepend(recordingKey);
        QVERIFY(membershipSignal(QStringLiteral("StatusNotifierItemRegistered")));
        QTRY_COMPARE(recording.pending.size(), 1);
        QCOMPARE(initialInsertions.size(), 0);
        QCOMPARE(model->rowCount(), 1);
        QVERIFY(recording.sendReply());
        recording.holdReplies = false;
        QTRY_COMPARE(model->rowCount(), 2);
        const auto roles = model->roleNames();
        const int iconRole = roles.key("iconSource", -1);
        const int tooltipRole = roles.key("toolTipText", -1);
        const int titleRole = roles.key("title", -1);
        const QPersistentModelIndex neighborRow(model->index(0, 0));
        const QPersistentModelIndex row(model->index(1, 0));
        QCOMPARE(row.data(tooltipRole).toString(),
                 QStringLiteral("Spectacle is Recording\nTime recorded: 00:01\nClick to finish recording"));
        const auto decodeIcon = [&] {
            const QByteArray png = QByteArray::fromBase64(row.data(iconRole).toString().section(',', 1).toLatin1());
            return QImage::fromData(png, "PNG");
        };
        QCOMPARE(decodeIcon().size(), QSize(64, 64));
        QCOMPARE(decodeIcon().pixelColor(0, 0).alpha(), 128);
        QVERIFY(host.activate(recordingKey));
        QTRY_COMPARE(recording.activations, 1);
        QCOMPARE(neighbor.activateCount, 0);

        QSignalSpy changes(model, &QAbstractItemModel::dataChanged);
        QSignalSpy resets(model, &QAbstractItemModel::modelReset);
        QSignalSpy inserted(model, &QAbstractItemModel::rowsInserted);
        QSignalSpy removed(model, &QAbstractItemModel::rowsRemoved);
        recording.holdReplies = true;
        recording.setFrame(40);
        QVERIFY(recording.invalidate(QStringLiteral("NewIcon")));
        QTRY_COMPARE(recording.pending.size(), 1);
        const int initialRequests = recording.requests;
        recording.setFrame(140);
        for (int i = 0; i < 30; ++i)
            QVERIFY(recording.invalidate(QStringLiteral("NewIcon")));
        QVERIFY(recording.sendReply());
        QTRY_COMPARE(changes.size(), 1);
        QTRY_COMPARE(recording.requests, initialRequests + 1);
        QVERIFY(recording.sendReply());
        QTRY_COMPARE(changes.size(), 2);
        for (const auto &change : changes) {
            QCOMPARE(qvariant_cast<QModelIndex>(change.at(0)), QModelIndex(row));
            QCOMPARE(qvariant_cast<QModelIndex>(change.at(1)), QModelIndex(row));
            QCOMPARE(qvariant_cast<QList<int>>(change.at(2)), QList<int>{iconRole});
        }
        QCOMPARE(recording.maxInFlight, 1);
        QVERIFY(neighborRow.isValid());
        QCOMPARE(resets.size(), 0);
        QCOMPARE(inserted.size(), 0);
        QCOMPARE(removed.size(), 0);

        recording.tooltip.body.replace(QStringLiteral("00:01"), QStringLiteral("00:02"));
        QVERIFY(recording.invalidate(QStringLiteral("NewToolTip")));
        QTRY_COMPARE(recording.pending.size(), 1);
        QVERIFY(recording.sendReply());
        QTRY_COMPARE(changes.size(), 3);
        QCOMPARE(qvariant_cast<QList<int>>(changes.last().at(2)), QList<int>{tooltipRole});
        QVERIFY(row.data(tooltipRole).toString().contains(QStringLiteral("00:02")));

        // Identical pixmaps cannot notify the view, even through an explicit invalidation.
        recording.holdReplies = false;
        QVERIFY(recording.invalidate(QStringLiteral("NewIcon")));
        QTRY_COMPARE(recording.requests, initialRequests + 3);
        QCOMPARE(changes.size(), 3);

        if (qEnvironmentVariableIsSet("PUNCHI_TRAY_MEASURE")) {
            int emittedFrames = 0;
            int appliedFrames = 0;
            const auto connection = connect(model, &QAbstractItemModel::dataChanged, this,
                [&](const QModelIndex &, const QModelIndex &, const QList<int> &changedRoles) {
                    if (changedRoles.contains(iconRole))
                        ++appliedFrames;
                });
            auto stopMeasurement = qScopeGuard([&] { QObject::disconnect(connection); });
            const int requestBaseline = recording.requests;
            const std::clock_t cpuStart = std::clock();
            QElapsedTimer elapsed;
            elapsed.start();
            QTimer pulse;
            pulse.setSingleShot(true);
            pulse.setTimerType(Qt::PreciseTimer);
            connect(&pulse, &QTimer::timeout, this, [&] {
                ++emittedFrames;
                recording.setFrame(emittedFrames * 2);
                QVERIFY(recording.invalidate(QStringLiteral("NewIcon")));
                if (emittedFrames % 60 == 0) {
                    recording.tooltip.body = QStringLiteral("Time recorded: %1 s").arg(emittedFrames / 60);
                    QVERIFY(recording.invalidate(QStringLiteral("NewToolTip")));
                }
                if (emittedFrames < 600)
                    pulse.start(emittedFrames % 3 == 0 ? 16 : 17);
            });
            pulse.start(17);
            QTRY_COMPARE_WITH_TIMEOUT(emittedFrames, 600, 16000);
            const QString finalSource = TrayParser::encodePixmapsToDataUri(
                {{recording.pixmap.width, recording.pixmap.height, recording.pixmap.bytes}});
            QTRY_COMPARE(row.data(iconRole).toString(), finalSource);
            QCOMPARE(recording.maxInFlight, 1);
            qInfo() << "Tray fixture:" << elapsed.elapsed() << "ms,"
                    << (1000.0 * (std::clock() - cpuStart) / CLOCKS_PER_SEC) << "CPU ms,"
                    << emittedFrames << "frames emitted," << appliedFrames << "icon roles updated,"
                    << recording.requests - requestBaseline << "GetAll calls.";
            changes.clear();
        }

        recording.title = QStringLiteral("Retired");
        recording.holdReplies = true;
        QVERIFY(recording.invalidate(QStringLiteral("NewTitle")));
        QTRY_COMPARE(recording.pending.size(), 1);
        watcher.registeredItems.removeAll(recordingKey);
        QVERIFY(membershipSignal(QStringLiteral("StatusNotifierItemUnregistered")));
        QTRY_VERIFY(!row.isValid());
        QVERIFY(neighborRow.isValid());
        recording.title = QStringLiteral("Current");
        watcher.registeredItems.prepend(recordingKey);
        QVERIFY(membershipSignal(QStringLiteral("StatusNotifierItemRegistered")));
        QTRY_COMPARE(recording.pending.size(), 2);
        QVERIFY(recording.sendReply());
        QVERIFY(recording.sendReply());
        QTRY_COMPARE(model->rowCount(), 2);
        QCOMPARE(inserted.size(), 1);
        QCOMPARE(model->index(1, 0).data(titleRole).toString(), QStringLiteral("Current"));

        QVERIFY(recording.invalidate(QStringLiteral("NewTitle")));
        QTRY_COMPARE(recording.pending.size(), 1);
        host.setActive(false);
        QVERIFY(recording.sendReply());
        QCOMPARE(model->rowCount(), 0);
        recording.holdReplies = false;
        host.setActive(true);
        QTRY_COMPARE(model->rowCount(), 2);
        QVERIFY(bus.unregisterService(watcherService));
        QTRY_VERIFY(!host.available());
        QCOMPARE(model->rowCount(), 0);
        QVERIFY(bus.registerService(watcherService));
        QTRY_VERIFY(host.available());
        QTRY_COMPARE(model->rowCount(), 2);
    }

    void connectsPassiveHostParsesSubmenusAndDispatchesMouseInteractions()
    {
        qDBusRegisterMetaType<MockSniPixmap>();
        qDBusRegisterMetaType<QList<MockSniPixmap>>();
        qDBusRegisterMetaType<MockMenuNode>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        MockWatcher watcher;
        new MockWatcherIfaceAdaptor(&watcher);
        new MockWatcherPropsAdaptor(&watcher);
        QVERIFY(bus.registerService(QStringLiteral("org.kde.StatusNotifierWatcher")));
        QVERIFY(bus.registerObject(QStringLiteral("/StatusNotifierWatcher"), &watcher));

        MockTrayApp chatApp;
        chatApp.itemId = QStringLiteral("chatgpt");
        chatApp.title = QStringLiteral("ChatGPT");
        chatApp.iconName = QStringLiteral("chatgpt");
        chatApp.attentionIconName = QStringLiteral("chatgpt-attention");
        chatApp.status = QStringLiteral("NeedsAttention");
        chatApp.menuPath = QStringLiteral("/ChatMenu");
        new MockTrayAppProps(&chatApp);
        new MockTrayAppIface(&chatApp);
        QVERIFY(bus.registerObject(QStringLiteral("/ChatItem"), &chatApp));

        MockDBusMenu chatMenu;
        new MockDBusMenuAdaptor(&chatMenu);
        QVERIFY(bus.registerObject(QStringLiteral("/ChatMenu"), &chatMenu));

        MockTrayApp klipperApp;
        klipperApp.itemId = QStringLiteral("org.kde.klipper");
        klipperApp.title = QStringLiteral("Clipboard");
        klipperApp.iconName = QStringLiteral("klipper");
        new MockTrayAppProps(&klipperApp);
        new MockTrayAppIface(&klipperApp);
        QVERIFY(bus.registerObject(QStringLiteral("/KlipperItem"), &klipperApp));

        watcher.registeredItems = {
            bus.baseService() + QStringLiteral("/ChatItem"),
            bus.baseService() + QStringLiteral("/KlipperItem"),
        };

        SystemTrayHostControl host(nullptr, bus);
        host.setActive(true);

        QTRY_VERIFY(host.available());
        QTRY_COMPARE(host.items()->rowCount(), 1);
        QVERIFY(!watcher.registeredHosts.isEmpty());
        QVariantMap item;
        const auto roles = host.items()->roleNames();
        for (auto role = roles.cbegin(); role != roles.cend(); ++role)
            item.insert(QString::fromLatin1(role.value()), host.items()->index(0, 0).data(role.key()));
        QCOMPARE(item.value(QStringLiteral("itemId")).toString(), QStringLiteral("chatgpt"));
        QCOMPARE(item.value(QStringLiteral("needsAttention")).toBool(), true);
        QCOMPARE(item.value(QStringLiteral("iconSource")).toString(), QStringLiteral("chatgpt-attention"));
        QCOMPARE(item.value(QStringLiteral("hasMenu")).toBool(), true);

        const QString key = item.value(QStringLiteral("itemKey")).toString();
        QVERIFY(host.activate(key, 10, 20));
        QTRY_COMPARE(chatApp.activateCount, 1);
        QVERIFY(host.secondaryActivate(key, 10, 20));
        QTRY_COMPARE(chatApp.secondaryCount, 1);
        QVERIFY(host.contextMenu(key, 15, 25));
        QTRY_COMPARE(chatApp.contextMenuCount, 1);
        QVERIFY(host.scroll(key, 120, false));
        QTRY_COMPARE(chatApp.lastScrollDelta, 120);
        QCOMPARE(chatApp.lastScrollOrientation, QStringLiteral("vertical"));

        QSignalSpy menuResult(&host, &SystemTrayHostControl::menuRequestFinished);
        chatMenu.noActions = true;
        QVERIFY(host.requestMenu(key));
        QTRY_COMPARE(menuResult.size(), 1);
        QCOMPARE(menuResult.takeFirst(), QVariantList({key, 0, false}));
        QVERIFY(host.menuItems().isEmpty());
        QVERIFY(chatMenu.events.isEmpty());
        chatMenu.empty = true;
        QVERIFY(host.requestMenu(key));
        QTRY_COMPARE(menuResult.size(), 1);
        QCOMPARE(menuResult.takeFirst(), QVariantList({key, 0, false}));
        QVERIFY(host.menuItems().isEmpty());
        QVERIFY(chatMenu.events.isEmpty());
        chatMenu.empty = false;
        chatMenu.noActions = false;

        bus.unregisterObject(QStringLiteral("/ChatMenu"));
        QVERIFY(host.requestMenu(key, 1));
        QTRY_COMPARE(menuResult.size(), 1);
        QCOMPARE(menuResult.takeFirst(), QVariantList({key, 1, false}));
        QVERIFY(bus.registerObject(QStringLiteral("/ChatMenu"), &chatMenu));

        QVERIFY(host.requestMenu(key, 2));
        QVERIFY(host.requestMenu(key, 3));
        QTRY_COMPARE(menuResult.size(), 2);
        QCOMPARE(menuResult.at(0), QVariantList({key, 2, false}));
        QCOMPARE(menuResult.at(1), QVariantList({key, 3, true}));
        host.closeMenu(key, 2);
        QTRY_COMPARE(host.menuItems().size(), 9);
        QVERIFY(chatMenu.aboutToShowIds.contains(0));
        QVERIFY(chatMenu.events.contains(qMakePair(0, QStringLiteral("opened"))));

        const QVariantMap recent = host.menuItems().at(0).toMap();
        QCOMPARE(recent.value(QStringLiteral("label")).toString(), QStringLiteral("Recent"));
        QCOMPARE(recent.value(QStringLiteral("enabled")).toBool(), false);

        const QVariantMap checkedRow = host.menuItems().at(1).toMap();
        QCOMPARE(checkedRow.value(QStringLiteral("toggleType")).toString(), QStringLiteral("checkmark"));
        QCOMPARE(checkedRow.value(QStringLiteral("toggleState")).toInt(), 1);

        const QVariantMap more = host.menuItems().at(2).toMap();
        QCOMPARE(more.value(QStringLiteral("label")).toString(), QStringLiteral("More"));
        QCOMPARE(more.value(QStringLiteral("hasSubmenu")).toBool(), true);
        QCOMPARE(more.value(QStringLiteral("children")).toList().size(), 2);

        const QVariantMap sep = host.menuItems().at(3).toMap();
        QCOMPARE(sep.value(QStringLiteral("separator")).toBool(), true);

        const QVariantMap newChat = host.menuItems().at(4).toMap();
        QCOMPARE(newChat.value(QStringLiteral("label")).toString(), QStringLiteral("New Chat"));
        QCOMPARE(newChat.value(QStringLiteral("shortcut")).toString(), QStringLiteral("Ctrl+N"));

        QSignalSpy submenuSpy(&host, &SystemTrayHostControl::submenuLoaded);
        QVERIFY(host.requestSubmenu(key, 115));
        QTRY_COMPARE(submenuSpy.count(), 1);
        QVERIFY(chatMenu.aboutToShowIds.contains(115));
        QCOMPARE(host.menuItems().at(2).toMap().value(QStringLiteral("children")).toList().size(), 3);
        QCOMPARE(host.menuItems().at(2).toMap().value(QStringLiteral("children")).toList().at(0).toMap().value(QStringLiteral("label")).toString(),
                 QStringLiteral("Older_Chat1"));

        QVERIFY(host.triggerMenuItem(key, 119));
        QTRY_VERIFY(chatMenu.events.contains(qMakePair(119, QStringLiteral("clicked"))));

        host.closeMenu(key);
        QTRY_VERIFY(chatMenu.events.contains(qMakePair(0, QStringLiteral("closed"))));
        QCOMPARE(host.menuItems().size(), 0);

        host.setActive(false);
        QCOMPARE(host.items()->rowCount(), 0);
        bus.unregisterObject(QStringLiteral("/KlipperItem"));
        bus.unregisterObject(QStringLiteral("/ChatMenu"));
        bus.unregisterObject(QStringLiteral("/ChatItem"));
        bus.unregisterObject(QStringLiteral("/StatusNotifierWatcher"));
        bus.unregisterService(QStringLiteral("org.kde.StatusNotifierWatcher"));
    }

    void admitsDiscoverNotifierLifecycleAcrossBothIdForms()
    {
        qDBusRegisterMetaType<MockSniPixmap>();
        qDBusRegisterMetaType<QList<MockSniPixmap>>();
        qDBusRegisterMetaType<MockMenuNode>();
        qDBusRegisterMetaType<MockTooltip>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        const QString watcherService = QStringLiteral("org.kde.StatusNotifierWatcher");
        const QString watcherPath = QStringLiteral("/StatusNotifierWatcher");
        const QString discoverPath = QStringLiteral("/DiscoverItem");
        const QString discoverMenuPath = QStringLiteral("/DiscoverMenu");
        const QString klipperPath = QStringLiteral("/KlipperFiltered");
        const QString discoverKey = bus.baseService() + discoverPath;

        MockWatcher watcher;
        new MockWatcherIfaceAdaptor(&watcher);
        new MockWatcherPropsAdaptor(&watcher);
        QVERIFY(bus.registerService(watcherService));
        auto cleanup = qScopeGuard([&] {
            bus.unregisterObject(klipperPath);
            bus.unregisterObject(discoverMenuPath);
            bus.unregisterObject(discoverPath);
            bus.unregisterObject(watcherPath);
            bus.unregisterService(watcherService);
        });
        QVERIFY(bus.registerObject(watcherPath, &watcher));

        MockTrayApp discoverApp;
        discoverApp.itemId = QStringLiteral("org.kde.DiscoverNotifier");
        discoverApp.title = QStringLiteral("Updates");
        discoverApp.status = QStringLiteral("Active");
        discoverApp.iconName = QStringLiteral("update-low");
        discoverApp.tooltip = {QStringLiteral("Updates"), QStringLiteral("2 updates available")};
        discoverApp.menuPath = discoverMenuPath;
        new MockTrayAppProps(&discoverApp);
        new MockTrayAppIface(&discoverApp);
        QVERIFY(bus.registerObject(discoverPath, &discoverApp));

        MockDBusMenu discoverMenu;
        new MockDBusMenuAdaptor(&discoverMenu);
        QVERIFY(bus.registerObject(discoverMenuPath, &discoverMenu));

        MockTrayApp klipperApp;
        klipperApp.itemId = QStringLiteral("org.kde.klipper");
        klipperApp.title = QStringLiteral("Clipboard");
        klipperApp.iconName = QStringLiteral("klipper");
        new MockTrayAppProps(&klipperApp);
        new MockTrayAppIface(&klipperApp);
        QVERIFY(bus.registerObject(klipperPath, &klipperApp));

        watcher.registeredItems = {discoverKey, bus.baseService() + klipperPath};

        const auto sendItemSignal = [&](const QString &member) {
            return bus.send(QDBusMessage::createSignal(
                discoverPath, QStringLiteral("org.kde.StatusNotifierItem"), member));
        };
        const auto sendWatcherSignal = [&](const QString &member, const QString &key) {
            auto sig = QDBusMessage::createSignal(watcherPath, watcherService, member);
            sig << key;
            return bus.send(sig);
        };

        SystemTrayHostControl host(nullptr, bus);
        host.setActive(true);
        auto *model = host.items();
        const auto roles = model->roleNames();
        const int itemIdRole = roles.key("itemId", -1);
        const int iconRole = roles.key("iconSource", -1);
        const int tooltipRole = roles.key("toolTipText", -1);
        const int statusRole = roles.key("status", -1);
        const int attentionRole = roles.key("needsAttention", -1);

        // Canonical ID admitted while Active; Klipper stays filtered.
        QTRY_COMPARE(model->rowCount(), 1);
        QCOMPARE(model->index(0, 0).data(itemIdRole).toString(), QStringLiteral("org.kde.DiscoverNotifier"));
        QCOMPARE(model->index(0, 0).data(iconRole).toString(), QStringLiteral("update-low"));
        QCOMPARE(model->index(0, 0).data(tooltipRole).toString(), QStringLiteral("Updates\n2 updates available"));
        QCOMPARE(model->index(0, 0).data(attentionRole).toBool(), false);

        // Activation and DBusMenu requests route through the existing host.
        QVERIFY(host.activate(discoverKey, 12, 24));
        QTRY_COMPARE(discoverApp.activateCount, 1);
        QSignalSpy menuSpy(&host, &SystemTrayHostControl::menuRequestFinished);
        QVERIFY(host.requestMenu(discoverKey, 7));
        QTRY_COMPARE(menuSpy.size(), 1);
        QCOMPARE(menuSpy.takeFirst(), QVariantList({discoverKey, 7, true}));

        // Active -> NeedsAttention updates in place without resetting the model.
        QSignalSpy changes(model, &QAbstractItemModel::dataChanged);
        QSignalSpy resets(model, &QAbstractItemModel::modelReset);
        QSignalSpy inserted(model, &QAbstractItemModel::rowsInserted);
        QSignalSpy removed(model, &QAbstractItemModel::rowsRemoved);
        discoverApp.status = QStringLiteral("NeedsAttention");
        discoverApp.iconName = QStringLiteral("update-high");
        discoverApp.tooltip = {QStringLiteral("Updates"), QStringLiteral("Security updates available")};
        QVERIFY(sendItemSignal(QStringLiteral("NewStatus")));
        QTRY_COMPARE(model->index(0, 0).data(attentionRole).toBool(), true);
        QCOMPARE(model->index(0, 0).data(iconRole).toString(), QStringLiteral("update-high"));
        QCOMPARE(model->index(0, 0).data(tooltipRole).toString(), QStringLiteral("Updates\nSecurity updates available"));
        QVERIFY(!changes.isEmpty());
        QCOMPARE(resets.size(), 0);
        QCOMPARE(inserted.size(), 0);
        QCOMPARE(removed.size(), 0);

        // Transition to Passive removes the button and closes any open menu.
        discoverApp.status = QStringLiteral("Passive");
        QVERIFY(sendItemSignal(QStringLiteral("NewStatus")));
        QTRY_COMPARE(model->rowCount(), 0);
        QCOMPARE(host.menuItems().size(), 0);

        // Transition back to Active restores the button.
        discoverApp.status = QStringLiteral("Active");
        QVERIFY(sendItemSignal(QStringLiteral("NewStatus")));
        QTRY_COMPARE(model->rowCount(), 1);
        QCOMPARE(model->index(0, 0).data(statusRole).toString(), QStringLiteral("Active"));

        // Unregister removes the button; re-register with localized-prefix ID re-admits it.
        watcher.registeredItems.removeAll(discoverKey);
        QVERIFY(sendWatcherSignal(QStringLiteral("StatusNotifierItemUnregistered"), discoverKey));
        QTRY_COMPARE(model->rowCount(), 0);

        discoverApp.itemId = QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier");
        discoverApp.title = QStringLiteral("Actualizaciones");
        discoverApp.status = QStringLiteral("Active");
        discoverApp.iconName = QStringLiteral("update-high");
        discoverApp.tooltip = {QStringLiteral("Actualizaciones"), QStringLiteral("Hay actualizaciones de seguridad disponibles")};
        watcher.registeredItems.prepend(discoverKey);
        QVERIFY(sendWatcherSignal(QStringLiteral("StatusNotifierItemRegistered"), discoverKey));
        QTRY_COMPARE(model->rowCount(), 1);
        QCOMPARE(model->index(0, 0).data(itemIdRole).toString(),
                 QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier"));
        QCOMPARE(model->index(0, 0).data(tooltipRole).toString(),
                 QStringLiteral("Actualizaciones\nHay actualizaciones de seguridad disponibles"));

        host.setActive(false);
        QCOMPARE(model->rowCount(), 0);
    }

    void exposesPassiveItemsInAllItemsAndSupportsPassiveMenus()
    {
        qDBusRegisterMetaType<MockSniPixmap>();
        qDBusRegisterMetaType<QList<MockSniPixmap>>();
        qDBusRegisterMetaType<MockMenuNode>();
        qDBusRegisterMetaType<MockTooltip>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        const QString watcherService = QStringLiteral("org.kde.StatusNotifierWatcher");
        const QString watcherPath = QStringLiteral("/StatusNotifierWatcher");
        const QString activePath = QStringLiteral("/ActiveAppItem");
        const QString passivePath = QStringLiteral("/PassiveAppItem");
        const QString passiveMenuPath = QStringLiteral("/PassiveAppMenu");
        const QString klipperPath = QStringLiteral("/BuiltinKlipperItem");
        const QString activeKey = bus.baseService() + activePath;
        const QString passiveKey = bus.baseService() + passivePath;

        MockWatcher watcher;
        new MockWatcherIfaceAdaptor(&watcher);
        new MockWatcherPropsAdaptor(&watcher);
        QVERIFY(bus.registerService(watcherService));
        auto cleanup = qScopeGuard([&] {
            bus.unregisterObject(klipperPath);
            bus.unregisterObject(passiveMenuPath);
            bus.unregisterObject(passivePath);
            bus.unregisterObject(activePath);
            bus.unregisterObject(watcherPath);
            bus.unregisterService(watcherService);
        });
        QVERIFY(bus.registerObject(watcherPath, &watcher));

        MockTrayApp activeApp;
        activeApp.itemId = QStringLiteral("steam");
        activeApp.title = QStringLiteral("Steam");
        activeApp.status = QStringLiteral("Active");
        activeApp.iconName = QStringLiteral("steam");
        new MockTrayAppProps(&activeApp);
        new MockTrayAppIface(&activeApp);
        QVERIFY(bus.registerObject(activePath, &activeApp));

        MockTrayApp passiveApp;
        passiveApp.itemId = QStringLiteral("telegram");
        passiveApp.title = QStringLiteral("Telegram");
        passiveApp.status = QStringLiteral("Passive");
        passiveApp.iconName = QStringLiteral("telegram");
        passiveApp.tooltip = {QStringLiteral("Telegram"), QStringLiteral("Running in background")};
        passiveApp.menuPath = passiveMenuPath;
        new MockTrayAppProps(&passiveApp);
        new MockTrayAppIface(&passiveApp);
        QVERIFY(bus.registerObject(passivePath, &passiveApp));

        MockDBusMenu passiveMenu;
        new MockDBusMenuAdaptor(&passiveMenu);
        QVERIFY(bus.registerObject(passiveMenuPath, &passiveMenu));

        MockTrayApp klipperApp;
        klipperApp.itemId = QStringLiteral("org.kde.klipper");
        klipperApp.title = QStringLiteral("Clipboard");
        klipperApp.status = QStringLiteral("Passive");
        klipperApp.iconName = QStringLiteral("klipper");
        new MockTrayAppProps(&klipperApp);
        new MockTrayAppIface(&klipperApp);
        QVERIFY(bus.registerObject(klipperPath, &klipperApp));

        watcher.registeredItems = {activeKey, passiveKey, bus.baseService() + klipperPath};

        const auto sendPassiveSignal = [&](const QString &member) {
            return bus.send(QDBusMessage::createSignal(
                passivePath, QStringLiteral("org.kde.StatusNotifierItem"), member));
        };

        SystemTrayHostControl host(nullptr, bus);
        host.setActive(true);
        auto *activeModel = host.items();
        auto *allModel = host.allItems();
        const auto roles = allModel->roleNames();
        const int itemIdRole = roles.key("itemId", -1);
        const int statusRole = roles.key("status", -1);
        const int passiveRole = roles.key("passive", -1);

        // Built-in Plasma items stay filtered out of both models; Passive third-party apps stay in allItems.
        QTRY_COMPARE(allModel->rowCount(), 2);
        QTRY_COMPARE(activeModel->rowCount(), 1);
        QCOMPARE(activeModel->index(0, 0).data(itemIdRole).toString(), QStringLiteral("steam"));
        QCOMPARE(allModel->index(0, 0).data(itemIdRole).toString(), QStringLiteral("steam"));
        QCOMPARE(allModel->index(0, 0).data(passiveRole).toBool(), false);
        QCOMPARE(allModel->index(1, 0).data(itemIdRole).toString(), QStringLiteral("telegram"));
        QCOMPARE(allModel->index(1, 0).data(statusRole).toString(), QStringLiteral("Passive"));
        QCOMPARE(allModel->index(1, 0).data(passiveRole).toBool(), true);

        // Passive items still support activation and DBusMenu requests.
        QVERIFY(host.activate(passiveKey, 10, 20));
        QTRY_COMPARE(passiveApp.activateCount, 1);

        QSignalSpy menuSpy(&host, &SystemTrayHostControl::menuRequestFinished);
        QVERIFY(host.requestMenu(passiveKey, 11));
        QTRY_COMPARE(menuSpy.size(), 1);
        QCOMPARE(menuSpy.takeFirst(), QVariantList({passiveKey, 11, true}));
        QCOMPARE(host.menuItemId(), passiveKey);
        QVERIFY(!host.menuItems().isEmpty());

        // Tooltip refresh while Passive does not dismiss its open menu.
        passiveApp.tooltip = {QStringLiteral("Telegram"), QStringLiteral("Connected")};
        QVERIFY(sendPassiveSignal(QStringLiteral("NewToolTip")));
        QTRY_COMPARE(allModel->index(1, 0).data(roles.key("toolTipText", -1)).toString(),
                     QStringLiteral("Telegram\nConnected"));
        QCOMPARE(host.menuItemId(), passiveKey);

        // Promoting Passive -> Active updates allItems in place and adds to activeModel.
        QSignalSpy allResets(allModel, &QAbstractItemModel::modelReset);
        passiveApp.status = QStringLiteral("Active");
        QVERIFY(sendPassiveSignal(QStringLiteral("NewStatus")));
        QTRY_COMPARE(activeModel->rowCount(), 2);
        QCOMPARE(allModel->rowCount(), 2);
        QCOMPARE(allModel->index(1, 0).data(passiveRole).toBool(), false);
        QCOMPARE(allResets.size(), 0);

        host.setActive(false);
        QCOMPARE(activeModel->rowCount(), 0);
        QCOMPARE(allModel->rowCount(), 0);
    }

    void sanitizesIconSourcesAndRejectsOversizedPngHeaders()
    {
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("telegram-desktop")),
                 QStringLiteral("telegram-desktop"));
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("network-wireless-signal-good")),
                 QStringLiteral("network-wireless-signal-good"));
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("https://example.invalid/icon.png")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("http://example.invalid/icon.png")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("qrc:/icon.png")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("data:image/png;base64,AAAA")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("../escape")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("bad\nicon")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("/etc/passwd")), QString());
        QCOMPARE(TrayParser::sanitizeIconSource(QStringLiteral("file://evil.invalid/tmp/icon.png")), QString());

        // Minimal PNG header declaring 10000x10000 must be rejected from IHDR before pixel allocation.
        QByteArray oversizedPng;
        oversizedPng.append("\x89PNG\r\n\x1a\n", 8);
        oversizedPng.append("\x00\x00\x00\x0dIHDR", 8);
        oversizedPng.append("\x00\x00\x27\x10", 4); // width = 10000
        oversizedPng.append("\x00\x00\x27\x10", 4); // height = 10000
        oversizedPng.append("\x08\x06\x00\x00\x00", 5);
        oversizedPng.append("\x00\x00\x00\x00", 4);
        QCOMPARE(TrayParser::encodePngBytesToDataUri(oversizedPng), QString());
    }
};

QTEST_MAIN(SystemTrayHostTest)
#include "system_tray_host_test.moc"
