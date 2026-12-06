// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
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
        QVERIFY(TrayParser::isBuiltinPlasmaItem(
            QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier"), QString(), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.klipper"), QString(), QString()));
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

        MockTrayApp discoverApp;
        discoverApp.itemId = QStringLiteral("org.kde.DiscoverNotifier");
        discoverApp.title = QStringLiteral("Updates");
        discoverApp.iconName = QStringLiteral("system-reboot-update");
        new MockTrayAppProps(&discoverApp);
        new MockTrayAppIface(&discoverApp);
        QVERIFY(bus.registerObject(QStringLiteral("/DiscoverItem"), &discoverApp));

        watcher.registeredItems = {
            bus.baseService() + QStringLiteral("/ChatItem"),
            bus.baseService() + QStringLiteral("/DiscoverItem"),
        };

        SystemTrayHostControl host(nullptr, bus);
        host.setActive(true);

        QTRY_VERIFY(host.available());
        QTRY_COMPARE(host.items().size(), 1);
        QVERIFY(!watcher.registeredHosts.isEmpty());
        const QVariantMap item = host.items().at(0).toMap();
        QCOMPARE(item.value(QStringLiteral("itemId")).toString(), QStringLiteral("chatgpt"));
        QCOMPARE(item.value(QStringLiteral("needsAttention")).toBool(), true);
        QCOMPARE(item.value(QStringLiteral("iconSource")).toString(), QStringLiteral("chatgpt-attention"));
        QCOMPARE(item.value(QStringLiteral("hasMenu")).toBool(), true);

        const QString key = item.value(QStringLiteral("id")).toString();
        QVERIFY(host.activate(key, 10, 20));
        QTRY_COMPARE(chatApp.activateCount, 1);
        QVERIFY(host.secondaryActivate(key, 10, 20));
        QTRY_COMPARE(chatApp.secondaryCount, 1);
        QVERIFY(host.contextMenu(key, 15, 25));
        QTRY_COMPARE(chatApp.contextMenuCount, 1);
        QVERIFY(host.scroll(key, 120, false));
        QTRY_COMPARE(chatApp.lastScrollDelta, 120);
        QCOMPARE(chatApp.lastScrollOrientation, QStringLiteral("vertical"));

        QVERIFY(host.requestMenu(key));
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
        QCOMPARE(host.items().size(), 0);
    }
};

QTEST_MAIN(SystemTrayHostTest)
#include "system_tray_host_test.moc"
