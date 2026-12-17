// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QScopeGuard>
#include <QTest>
#include <QVariantList>
#include <QVariantMap>

#include "adapters/kde/native/desktop/kdeconnectcontrol.h"

class MockKdeConnectDaemon : public QObject
{
    Q_OBJECT
public:
    QStringList deviceIds;
};

class MockKdeConnectDaemonAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.daemon")
public:
    explicit MockKdeConnectDaemonAdaptor(MockKdeConnectDaemon *owner)
        : QDBusAbstractAdaptor(owner)
        , m_owner(owner)
    {
    }
public slots:
    QStringList devices(bool onlyReachable, bool onlyPaired) const
    {
        Q_UNUSED(onlyReachable);
        Q_UNUSED(onlyPaired);
        return m_owner->deviceIds;
    }
signals:
    void deviceAdded(const QString &id);
    void deviceRemoved(const QString &id);
    void deviceVisibilityChanged(const QString &id, bool isVisible);
    void deviceListChanged();
private:
    MockKdeConnectDaemon *m_owner;
};

class MockKdeConnectDevice : public QObject
{
    Q_OBJECT
public:
    QString name;
    QString type;
    QString statusIconName;
    bool paired = true;
    bool reachable = true;
    QStringList plugins;
    int charge = 82;
    bool charging = false;
    int pingCount = 0;
    int ringCount = 0;
    int browseCount = 0;
};

class MockDevicePropsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockDevicePropsAdaptor(MockKdeConnectDevice *owner)
        : QDBusAbstractAdaptor(owner)
        , m_owner(owner)
    {
    }
public slots:
    QVariantMap GetAll(const QString &iface) const
    {
        QVariantMap out;
        if (iface == QLatin1String("org.kde.kdeconnect.device")) {
            out.insert(QStringLiteral("name"), m_owner->name);
            out.insert(QStringLiteral("type"), m_owner->type);
            out.insert(QStringLiteral("statusIconName"), m_owner->statusIconName);
            out.insert(QStringLiteral("isPaired"), m_owner->paired);
            out.insert(QStringLiteral("isReachable"), m_owner->reachable);
        }
        return out;
    }
private:
    MockKdeConnectDevice *m_owner;
};

class MockDeviceIfaceAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.device")
public:
    explicit MockDeviceIfaceAdaptor(MockKdeConnectDevice *owner)
        : QDBusAbstractAdaptor(owner)
        , m_owner(owner)
    {
    }
public slots:
    QStringList loadedPlugins() const { return m_owner->plugins; }
private:
    MockKdeConnectDevice *m_owner;
};

class MockBatteryPropsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockBatteryPropsAdaptor(MockKdeConnectDevice *owner)
        : QDBusAbstractAdaptor(owner)
        , m_owner(owner)
    {
    }
public slots:
    QVariantMap GetAll(const QString &iface) const
    {
        QVariantMap out;
        if (iface == QLatin1String("org.kde.kdeconnect.device.battery")) {
            out.insert(QStringLiteral("charge"), m_owner->charge);
            out.insert(QStringLiteral("isCharging"), m_owner->charging);
        }
        return out;
    }
private:
    MockKdeConnectDevice *m_owner;
};

class MockBatteryIfaceAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.device.battery")
public:
    explicit MockBatteryIfaceAdaptor(QObject *parent) : QDBusAbstractAdaptor(parent) {}
signals:
    void refreshed(bool isCharging, int charge);
};

class MockPingAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.device.ping")
public:
    explicit MockPingAdaptor(MockKdeConnectDevice *owner, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_owner(owner) {}
public slots:
    void sendPing() { ++m_owner->pingCount; }
private:
    MockKdeConnectDevice *m_owner;
};

class MockRingAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.device.findmyphone")
public:
    explicit MockRingAdaptor(MockKdeConnectDevice *owner, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_owner(owner) {}
public slots:
    void ring() { ++m_owner->ringCount; }
private:
    MockKdeConnectDevice *m_owner;
};

class MockSftpAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kdeconnect.device.sftp")
public:
    explicit MockSftpAdaptor(MockKdeConnectDevice *owner, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_owner(owner) {}
public slots:
    void startBrowsing() { ++m_owner->browseCount; }
private:
    MockKdeConnectDevice *m_owner;
};

class KdeConnectControlTest : public QObject
{
    Q_OBJECT

private slots:
    void discoversDevicesTracksBatteryAndDispatchesActions()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        const QString service = QStringLiteral("org.kde.kdeconnect");
        const QString daemonPath = QStringLiteral("/modules/kdeconnect");
        const QString phoneId = QStringLiteral("pixel_8_id");
        const QString tabletId = QStringLiteral("tab_s9_id");
        const QString badId = QStringLiteral("../escape");

        MockKdeConnectDaemon daemon;
        daemon.deviceIds = {tabletId, badId, phoneId};
        auto *daemonAdaptor = new MockKdeConnectDaemonAdaptor(&daemon);

        MockKdeConnectDevice phone;
        phone.name = QStringLiteral("Pixel 8");
        phone.type = QStringLiteral("smartphone");
        phone.reachable = true;
        phone.plugins = {
            QStringLiteral("kdeconnect_battery"),
            QStringLiteral("kdeconnect_ping"),
            QStringLiteral("kdeconnect_findmyphone"),
            QStringLiteral("kdeconnect_sftp"),
        };
        phone.charge = 84;
        phone.charging = false;
        new MockDevicePropsAdaptor(&phone);
        new MockDeviceIfaceAdaptor(&phone);

        QObject batteryEndpoint;
        auto *battProps = new MockBatteryPropsAdaptor(&phone);
        battProps->setParent(&batteryEndpoint);
        auto *battSignal = new MockBatteryIfaceAdaptor(&batteryEndpoint);
        QObject pingEndpoint;
        new MockPingAdaptor(&phone, &pingEndpoint);
        QObject ringEndpoint;
        new MockRingAdaptor(&phone, &ringEndpoint);
        QObject sftpEndpoint;
        new MockSftpAdaptor(&phone, &sftpEndpoint);

        MockKdeConnectDevice tablet;
        tablet.name = QStringLiteral("Galaxy Tab");
        tablet.type = QStringLiteral("tablet");
        tablet.reachable = false;
        new MockDevicePropsAdaptor(&tablet);
        new MockDeviceIfaceAdaptor(&tablet);

        QVERIFY(bus.registerService(service));
        const QString phonePath = QStringLiteral("/modules/kdeconnect/devices/") + phoneId;
        const QString tabletPath = QStringLiteral("/modules/kdeconnect/devices/") + tabletId;
        auto cleanup = qScopeGuard([&] {
            bus.unregisterObject(phonePath + QStringLiteral("/sftp"));
            bus.unregisterObject(phonePath + QStringLiteral("/findmyphone"));
            bus.unregisterObject(phonePath + QStringLiteral("/ping"));
            bus.unregisterObject(phonePath + QStringLiteral("/battery"));
            bus.unregisterObject(phonePath);
            bus.unregisterObject(tabletPath);
            bus.unregisterObject(daemonPath);
            bus.unregisterService(service);
        });
        QVERIFY(bus.registerObject(daemonPath, &daemon));
        QVERIFY(bus.registerObject(phonePath, &phone));
        QVERIFY(bus.registerObject(phonePath + QStringLiteral("/battery"), &batteryEndpoint));
        QVERIFY(bus.registerObject(phonePath + QStringLiteral("/ping"), &pingEndpoint));
        QVERIFY(bus.registerObject(phonePath + QStringLiteral("/findmyphone"), &ringEndpoint));
        QVERIFY(bus.registerObject(phonePath + QStringLiteral("/sftp"), &sftpEndpoint));
        QVERIFY(bus.registerObject(tabletPath, &tablet));

        KdeConnectControl control(nullptr, bus);
        control.setActive(true);

        // Invalid path-traversal device ID is rejected; reachable phone sorts first with battery.
        QTRY_COMPARE(control.available(), true);
        QTRY_COMPARE(control.deviceCount(), 2);
        QTRY_COMPARE(control.reachableCount(), 1);
        QTRY_COMPARE(control.devices().at(0).toMap().value(QStringLiteral("batteryCharge")).toInt(), 84);
        const QVariantMap first = control.devices().at(0).toMap();
        const QVariantMap second = control.devices().at(1).toMap();
        QCOMPARE(first.value(QStringLiteral("id")).toString(), phoneId);
        QCOMPARE(first.value(QStringLiteral("canPing")).toBool(), true);
        QCOMPARE(first.value(QStringLiteral("canRing")).toBool(), true);
        QCOMPARE(first.value(QStringLiteral("canBrowse")).toBool(), true);
        QCOMPARE(control.statusText(), QStringLiteral("Pixel 8 · 84%"));
        QCOMPARE(second.value(QStringLiteral("id")).toString(), tabletId);
        QCOMPARE(second.value(QStringLiteral("reachable")).toBool(), false);
        QCOMPARE(second.value(QStringLiteral("canPing")).toBool(), false);

        // Live battery signal updates charge & charging state in place.
        emit battSignal->refreshed(true, 91);
        QTRY_COMPARE(control.devices().at(0).toMap().value(QStringLiteral("batteryCharge")).toInt(), 91);
        QCOMPARE(control.devices().at(0).toMap().value(QStringLiteral("batteryCharging")).toBool(), true);
        QCOMPARE(control.statusText(), QStringLiteral("Pixel 8 · 91%"));

        // Actions dispatch cleanly for reachable device and refuse invalid/offline devices.
        QVERIFY(!control.pingDevice(badId));
        QVERIFY(!control.pingDevice(tabletId));
        QVERIFY(control.pingDevice(phoneId));
        QVERIFY(control.ringDevice(phoneId));
        QVERIFY(control.browseDevice(phoneId));
        QTRY_COMPARE(phone.pingCount, 1);
        QTRY_COMPARE(phone.ringCount, 1);
        QTRY_COMPARE(phone.browseCount, 1);

        // Removing a device updates list via daemon signal.
        daemon.deviceIds = {tabletId};
        emit daemonAdaptor->deviceRemoved(phoneId);
        QTRY_COMPARE(control.deviceCount(), 1);
        QCOMPARE(control.reachableCount(), 0);
        QCOMPARE(control.statusText(), QStringLiteral("No connected devices"));

        // Daemon disappearance clears state cleanly without errors.
        QVERIFY(bus.unregisterService(service));
        QTRY_COMPARE(control.available(), false);
        QCOMPARE(control.deviceCount(), 0);

        control.setActive(false);
    }
};

QTEST_MAIN(KdeConnectControlTest)
#include "kde_connect_control_test.moc"
