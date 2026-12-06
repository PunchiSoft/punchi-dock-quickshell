// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
#include "adapters/kde/native/tray/systemtrayhostcontrol.h"
#include "adapters/kde/native/tray/trayparser.h"

struct MockSniPixmap {
    int width = 0;
    int height = 0;
    QByteArray bytes;
};
Q_DECLARE_METATYPE(MockSniPixmap)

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
    QString iconName;
    QList<MockSniPixmap> pixmaps;
    int activateCount = 0;
    int secondaryCount = 0;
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
        map.insert(QStringLiteral("Status"), QStringLiteral("Active"));
        map.insert(QStringLiteral("IconName"), m_app->iconName);
        map.insert(QStringLiteral("IconPixmap"), QVariant::fromValue(m_app->pixmaps));
        map.insert(QStringLiteral("Menu"), QVariant::fromValue(QDBusObjectPath(QStringLiteral("/"))));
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

private:
    MockTrayApp *m_app;
};

class SystemTrayHostTest : public QObject
{
    Q_OBJECT
private slots:
    void filtersBuiltinPlasmaAndEncodesArgbPixmap()
    {
        QVERIFY(TrayParser::isBuiltinPlasmaItem(
            QStringLiteral("Notificador de Discover_org.kde.DiscoverNotifier"), QString(), QString()));
        QVERIFY(TrayParser::isBuiltinPlasmaItem(QStringLiteral("org.kde.klipper"), QString(), QString()));
        QVERIFY(!TrayParser::isBuiltinPlasmaItem(QStringLiteral("steam"), QStringLiteral("Steam"), QString()));
        QVERIFY(!TrayParser::shouldDisplayStatus(QStringLiteral("Passive")));
        QVERIFY(TrayParser::shouldDisplayStatus(QStringLiteral("Active")));

        QByteArray px(16 * 16 * 4, '\0');
        px[0] = static_cast<char>(0xff);
        px[1] = static_cast<char>(0x22);
        px[2] = static_cast<char>(0x88);
        px[3] = static_cast<char>(0xcc);
        const QString uri = TrayParser::encodePixmapsToDataUri({{16, 16, px}}, 24);
        QVERIFY(uri.startsWith(QStringLiteral("data:image/png;base64,")));
    }

    void connectsAsPassiveHostWithoutClaimingWatcher()
    {
        qDBusRegisterMetaType<MockSniPixmap>();
        qDBusRegisterMetaType<QList<MockSniPixmap>>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        MockWatcher watcher;
        new MockWatcherIfaceAdaptor(&watcher);
        new MockWatcherPropsAdaptor(&watcher);
        QVERIFY(bus.registerService(QStringLiteral("org.kde.StatusNotifierWatcher")));
        QVERIFY(bus.registerObject(QStringLiteral("/StatusNotifierWatcher"), &watcher));

        MockTrayApp steamApp;
        steamApp.itemId = QStringLiteral("steam");
        steamApp.title = QStringLiteral("Steam");
        steamApp.iconName = QStringLiteral("steam");
        new MockTrayAppProps(&steamApp);
        new MockTrayAppIface(&steamApp);
        QVERIFY(bus.registerObject(QStringLiteral("/SteamItem"), &steamApp));

        MockTrayApp discoverApp;
        discoverApp.itemId = QStringLiteral("org.kde.DiscoverNotifier");
        discoverApp.title = QStringLiteral("Updates");
        discoverApp.iconName = QStringLiteral("system-reboot-update");
        new MockTrayAppProps(&discoverApp);
        new MockTrayAppIface(&discoverApp);
        QVERIFY(bus.registerObject(QStringLiteral("/DiscoverItem"), &discoverApp));

        watcher.registeredItems = {
            bus.baseService() + QStringLiteral("/SteamItem"),
            bus.baseService() + QStringLiteral("/DiscoverItem"),
        };

        SystemTrayHostControl host(nullptr, bus);
        host.setActive(true);

        QTRY_VERIFY(host.available());
        QTRY_COMPARE(host.items().size(), 1);
        QVERIFY(!watcher.registeredHosts.isEmpty());
        QCOMPARE(host.items().at(0).toMap().value(QStringLiteral("itemId")).toString(),
                 QStringLiteral("steam"));

        const QString key = host.items().at(0).toMap().value(QStringLiteral("id")).toString();
        QVERIFY(host.activate(key, 10, 20));
        QTRY_COMPARE(steamApp.activateCount, 1);
        QVERIFY(host.secondaryActivate(key, 10, 20));
        QTRY_COMPARE(steamApp.secondaryCount, 1);

        host.setActive(false);
        QCOMPARE(host.items().size(), 0);
    }
};

QTEST_MAIN(SystemTrayHostTest)
#include "system_tray_host_test.moc"
