// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusError>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QSignalSpy>
#include <QtTest>
#include "adapters/kde/native/desktop/wificonnector.h"

class MockNetworkManager : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.NetworkManager")
public:
    QString expectedIface = QStringLiteral("wlan0");
    QString devicePath = QStringLiteral("/org/freedesktop/NetworkManager/Devices/1");
    QString activateErrorName;
    QString lastSsid;
    QString lastKeyMgmt;
    QString lastPsk;
    bool lastAutoConnect = false;
    QDBusObjectPath lastDevice;
    QDBusObjectPath lastSpecificObject;
    int addCalls = 0;

public slots:
    Q_SCRIPTABLE QDBusObjectPath GetDeviceByIpIface(const QString &iface)
    {
        if (iface != expectedIface) {
            sendErrorReply(QStringLiteral("org.freedesktop.NetworkManager.UnknownDevice"),
                QStringLiteral("Device not found"));
            return {};
        }
        return QDBusObjectPath(devicePath);
    }

    Q_SCRIPTABLE QDBusObjectPath AddAndActivateConnection(const NMConnectionSettingsMap &connection,
        const QDBusObjectPath &device, const QDBusObjectPath &specificObject,
        QDBusObjectPath &activeConnection)
    {
        ++addCalls;
        if (!activateErrorName.isEmpty()) {
            sendErrorReply(activateErrorName, QStringLiteral("Activation rejected"));
            return {};
        }
        const QVariantMap conn = connection.value(QStringLiteral("connection"));
        const QVariantMap wireless = connection.value(QStringLiteral("802-11-wireless"));
        const QVariantMap security = connection.value(QStringLiteral("802-11-wireless-security"));
        lastAutoConnect = conn.value(QStringLiteral("autoconnect")).toBool();
        lastSsid = QString::fromUtf8(wireless.value(QStringLiteral("ssid")).toByteArray());
        lastKeyMgmt = security.value(QStringLiteral("key-mgmt")).toString();
        lastPsk = security.value(QStringLiteral("psk")).toString();
        lastDevice = device;
        lastSpecificObject = specificObject;
        activeConnection = QDBusObjectPath(QStringLiteral("/org/freedesktop/NetworkManager/ActiveConnection/7"));
        return QDBusObjectPath(QStringLiteral("/org/freedesktop/NetworkManager/Settings/42"));
    }
};

class WifiConnectorTest : public QObject
{
    Q_OBJECT

private slots:
    void rejectsInvalidInputsBeforeDBus();
    void activatesWpaPskAndSaeOverDBus();
    void classifiesDBusErrorsAndMissingDevice();
};

void WifiConnectorTest::rejectsInvalidInputsBeforeDBus()
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
    const auto bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    WifiConnector connector(bus, QStringLiteral("org.punchi.TestNetworkManager"));
    QSignalSpy finished(&connector, &WifiConnector::requestFinished);

    QVERIFY(!connector.connectWithPassphrase(QString(), QStringLiteral("Guest"),
        QStringLiteral("wpa-psk"), QStringLiteral("secretpass")));
    QCOMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("rejected")}));

    QVERIFY(!connector.connectWithPassphrase(QStringLiteral("wlan0"), QString(33, u'a'),
        QStringLiteral("wpa-psk"), QStringLiteral("secretpass")));
    QCOMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("rejected")}));

    QVERIFY(!connector.connectWithPassphrase(QStringLiteral("wlan0"), QStringLiteral("Guest"),
        QStringLiteral("wpa-eap"), QStringLiteral("secretpass")));
    QCOMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("rejected")}));

    // Passphrase under 8 chars fails immediately as auth error.
    QVERIFY(!connector.connectWithPassphrase(QStringLiteral("wlan0"), QStringLiteral("Guest"),
        QStringLiteral("wpa-psk"), QStringLiteral("short")));
    QCOMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("auth")}));
    QCOMPARE(connector.lastError(), QStringLiteral("auth"));
}

void WifiConnectorTest::activatesWpaPskAndSaeOverDBus()
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
    auto bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    const QString service = QStringLiteral("org.punchi.TestNetworkManager");
    QVERIFY(bus.registerService(service));
    MockNetworkManager mock;
    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager"),
        &mock, QDBusConnection::ExportScriptableSlots));

    WifiConnector connector(bus, service);
    QSignalSpy finished(&connector, &WifiConnector::requestFinished);
    QVERIFY(connector.connectWithPassphrase(QStringLiteral("wlan0"), QStringLiteral("Joha Invitados"),
        QStringLiteral("sae"), QStringLiteral("super-secret-123")));
    QVERIFY(connector.busy());
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({true, QString()}));
    QVERIFY(!connector.busy());
    QCOMPARE(mock.addCalls, 1);
    QCOMPARE(mock.lastSsid, QStringLiteral("Joha Invitados"));
    QCOMPARE(mock.lastKeyMgmt, QStringLiteral("sae"));
    QCOMPARE(mock.lastPsk, QStringLiteral("super-secret-123"));
    QCOMPARE(mock.lastAutoConnect, true);
    QCOMPARE(mock.lastDevice.path(), mock.devicePath);
    QCOMPARE(mock.lastSpecificObject.path(), QStringLiteral("/"));

    QVERIFY(connector.connectWithPassphrase(QStringLiteral("wlan0"), QStringLiteral("Guest Net"),
        QStringLiteral("wpa-psk"), QStringLiteral("guest-secret-1"), false));
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({true, QString()}));
    QCOMPARE(mock.addCalls, 2);
    QCOMPARE(mock.lastSsid, QStringLiteral("Guest Net"));
    QCOMPARE(mock.lastKeyMgmt, QStringLiteral("wpa-psk"));
    QCOMPARE(mock.lastPsk, QStringLiteral("guest-secret-1"));
    QCOMPARE(mock.lastAutoConnect, false);

    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager"));
    bus.unregisterService(service);
}

void WifiConnectorTest::classifiesDBusErrorsAndMissingDevice()
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
    auto bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    const QString service = QStringLiteral("org.punchi.TestNetworkManagerErrors");
    QVERIFY(bus.registerService(service));
    MockNetworkManager mock;
    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager"),
        &mock, QDBusConnection::ExportScriptableSlots));

    WifiConnector connector(bus, service);
    QSignalSpy finished(&connector, &WifiConnector::requestFinished);

    mock.activateErrorName = QStringLiteral("org.freedesktop.DBus.Error.AccessDenied");
    QVERIFY(connector.connectWithPassphrase(QStringLiteral("wlan0"), QStringLiteral("Cafe"),
        QStringLiteral("wpa-psk"), QStringLiteral("wrongpass1")));
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("auth")}));
    QCOMPARE(connector.lastError(), QStringLiteral("auth"));

    mock.activateErrorName.clear();
    QVERIFY(connector.connectWithPassphrase(QStringLiteral("wlan99"), QStringLiteral("Cafe"),
        QStringLiteral("wpa-psk"), QStringLiteral("validpass1")));
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("unavailable")}));
    QCOMPARE(connector.lastError(), QStringLiteral("unavailable"));

    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager"));
    bus.unregisterService(service);
}

QTEST_MAIN(WifiConnectorTest)
#include "wifi_connector_test.moc"
