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

#include "desktop/networkradiocontrol.h"
#include <QDBusAbstractAdaptor>
#include <QDBusVariant>

class MockRadioState : public QObject
{
    Q_OBJECT
public:
    bool wwanHardwareEnabled = true;
    bool wwanEnabled = false;
    quint32 wirelessCapabilities = 0x40u;
    QString devicePath = QStringLiteral("/org/freedesktop/NetworkManager/Devices/0");
    QString savedPath = QStringLiteral("/org/freedesktop/NetworkManager/Settings/1");
    QString activePath = QStringLiteral("/org/freedesktop/NetworkManager/ActiveConnection/1");
    bool hasSaved = false;
    bool activeHotspot = false;
    NMConnectionSettingsMap savedSettings;
    int addAndActivateCalls = 0;
    int activateCalls = 0;
    int deactivateCalls = 0;
    QString lastSsid;
    QString lastMode;
    QString lastPsk;
    QString lastIpv4Method;
};

class MockRadioNmPropsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockRadioNmPropsAdaptor(MockRadioState *state, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_state(state) {}

public slots:
    Q_SCRIPTABLE QVariantMap GetAll(const QString &interfaceName)
    {
        QVariantMap map;
        if (interfaceName == QLatin1String("org.freedesktop.NetworkManager")) {
            map.insert(QStringLiteral("WwanHardwareEnabled"), m_state->wwanHardwareEnabled);
            map.insert(QStringLiteral("WwanEnabled"), m_state->wwanEnabled);
            QList<QDBusObjectPath> active;
            if (m_state->activeHotspot)
                active.append(QDBusObjectPath(m_state->activePath));
            map.insert(QStringLiteral("ActiveConnections"), QVariant::fromValue(active));
        } else if (interfaceName == QLatin1String("org.freedesktop.NetworkManager.Connection.Active")) {
            map.insert(QStringLiteral("Type"), QStringLiteral("802-11-wireless"));
            map.insert(QStringLiteral("Connection"),
                QVariant::fromValue(QDBusObjectPath(m_state->savedPath)));
        } else if (interfaceName == QLatin1String("org.freedesktop.NetworkManager.Device.Wireless")) {
            map.insert(QStringLiteral("WirelessCapabilities"), m_state->wirelessCapabilities);
        }
        return map;
    }

    Q_SCRIPTABLE QDBusVariant Get(const QString &interfaceName, const QString &propName)
    {
        if (interfaceName == QLatin1String("org.freedesktop.NetworkManager.Device.Wireless")
                && propName == QLatin1String("WirelessCapabilities")) {
            return QDBusVariant(m_state->wirelessCapabilities);
        }
        return QDBusVariant(QVariant());
    }

    Q_SCRIPTABLE void Set(const QString &interfaceName, const QString &propName, const QDBusVariant &value)
    {
        if (interfaceName == QLatin1String("org.freedesktop.NetworkManager")
                && propName == QLatin1String("WwanEnabled")) {
            m_state->wwanEnabled = value.variant().toBool();
        }
    }

private:
    MockRadioState *m_state;
};

class MockRadioNmAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.NetworkManager")
public:
    explicit MockRadioNmAdaptor(MockRadioState *state, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_state(state) {}

public slots:
    Q_SCRIPTABLE QDBusObjectPath GetDeviceByIpIface(const QString &)
    {
        return QDBusObjectPath(m_state->devicePath);
    }

    Q_SCRIPTABLE QDBusObjectPath AddAndActivateConnection(const NMConnectionSettingsMap &settings,
        const QDBusObjectPath &, const QDBusObjectPath &, QDBusObjectPath &activeOut)
    {
        ++m_state->addAndActivateCalls;
        m_state->savedSettings = settings;
        m_state->hasSaved = true;
        m_state->activeHotspot = true;
        const QVariantMap wireless = settings.value(QStringLiteral("802-11-wireless"));
        m_state->lastSsid = QString::fromUtf8(wireless.value(QStringLiteral("ssid")).toByteArray());
        m_state->lastMode = wireless.value(QStringLiteral("mode")).toString();
        m_state->lastPsk = settings.value(QStringLiteral("802-11-wireless-security"))
            .value(QStringLiteral("psk")).toString();
        m_state->lastIpv4Method = settings.value(QStringLiteral("ipv4"))
            .value(QStringLiteral("method")).toString();
        activeOut = QDBusObjectPath(m_state->activePath);
        return QDBusObjectPath(m_state->savedPath);
    }

    Q_SCRIPTABLE QDBusObjectPath ActivateConnection(const QDBusObjectPath &,
        const QDBusObjectPath &, const QDBusObjectPath &)
    {
        ++m_state->activateCalls;
        m_state->activeHotspot = true;
        return QDBusObjectPath(m_state->activePath);
    }

    Q_SCRIPTABLE void DeactivateConnection(const QDBusObjectPath &)
    {
        ++m_state->deactivateCalls;
        m_state->activeHotspot = false;
    }

private:
    MockRadioState *m_state;
};

class MockRadioSettingsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.NetworkManager.Settings")
public:
    explicit MockRadioSettingsAdaptor(MockRadioState *state, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_state(state) {}

public slots:
    Q_SCRIPTABLE QList<QDBusObjectPath> ListConnections()
    {
        QList<QDBusObjectPath> list;
        if (m_state->hasSaved)
            list.append(QDBusObjectPath(m_state->savedPath));
        return list;
    }

private:
    MockRadioState *m_state;
};

class MockRadioConnectionAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.NetworkManager.Settings.Connection")
public:
    explicit MockRadioConnectionAdaptor(MockRadioState *state, QObject *parent)
        : QDBusAbstractAdaptor(parent), m_state(state) {}

public slots:
    Q_SCRIPTABLE NMConnectionSettingsMap GetSettings()
    {
        return m_state->savedSettings;
    }

private:
    MockRadioState *m_state;
};

class WifiConnectorTest : public QObject
{
    Q_OBJECT

private slots:
    void rejectsInvalidInputsBeforeDBus();
    void activatesWpaPskAndSaeOverDBus();
    void classifiesDBusErrorsAndMissingDevice();
    void radioControlDetectsAndManagesHotspotAndWwan();
    void radioControlRejectsInvalidInputs();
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

void WifiConnectorTest::radioControlDetectsAndManagesHotspotAndWwan()
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
    auto bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    const QString service = QStringLiteral("org.punchi.TestNetworkRadio");
    QVERIFY(bus.registerService(service));

    MockRadioState state;
    QObject nmObj;
    new MockRadioNmAdaptor(&state, &nmObj);
    new MockRadioNmPropsAdaptor(&state, &nmObj);
    QObject devObj;
    new MockRadioNmPropsAdaptor(&state, &devObj);
    QObject settingsObj;
    new MockRadioSettingsAdaptor(&state, &settingsObj);
    QObject connObj;
    new MockRadioConnectionAdaptor(&state, &connObj);
    QObject activeObj;
    new MockRadioNmPropsAdaptor(&state, &activeObj);

    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager"),
        &nmObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(state.devicePath, &devObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
        &settingsObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(state.savedPath, &connObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(state.activePath, &activeObj, QDBusConnection::ExportAdaptors));

    NetworkRadioControl radio(bus, service);
    radio.setDeviceName(QStringLiteral("wlan0"));
    radio.setActive(true);

    QTRY_VERIFY(radio.wwanHardwareEnabled());
    QVERIFY(!radio.wwanEnabled());
    QTRY_VERIFY(radio.hotspotSupported());
    QVERIFY(!radio.hotspotHasSavedConnection());
    QVERIFY(!radio.hotspotActive());

    QSignalSpy finished(&radio, &NetworkRadioControl::requestFinished);
    QVERIFY(radio.startHotspot(QStringLiteral("PunchiNet"), QStringLiteral("hotspot-pass-1")));
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({true, QString()}));
    QCOMPARE(state.addAndActivateCalls, 1);
    QCOMPARE(state.lastSsid, QStringLiteral("PunchiNet"));
    QCOMPARE(state.lastMode, QStringLiteral("ap"));
    QCOMPARE(state.lastPsk, QStringLiteral("hotspot-pass-1"));
    QCOMPARE(state.lastIpv4Method, QStringLiteral("shared"));
    QTRY_VERIFY(radio.hotspotActive());
    QVERIFY(radio.hotspotHasSavedConnection());
    QCOMPARE(radio.hotspotSsid(), QStringLiteral("PunchiNet"));

    QVERIFY(radio.stopHotspot());
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({true, QString()}));
    QCOMPARE(state.deactivateCalls, 1);
    QTRY_VERIFY(!radio.hotspotActive());
    QVERIFY(radio.hotspotHasSavedConnection());

    QVERIFY(radio.startSavedHotspot());
    QTRY_COMPARE(finished.count(), 1);
    QCOMPARE(finished.takeFirst(), QVariantList({true, QString()}));
    QCOMPARE(state.activateCalls, 1);
    QTRY_VERIFY(radio.hotspotActive());

    QVERIFY(radio.setWwanEnabled(true));
    QTRY_VERIFY(radio.wwanEnabled());

    bus.unregisterObject(state.activePath);
    bus.unregisterObject(state.savedPath);
    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager/Settings"));
    bus.unregisterObject(state.devicePath);
    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager"));
    bus.unregisterService(service);
}

void WifiConnectorTest::radioControlRejectsInvalidInputs()
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
    auto bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    const QString service = QStringLiteral("org.punchi.TestNetworkRadioInvalid");
    QVERIFY(bus.registerService(service));

    MockRadioState state;
    state.wwanHardwareEnabled = false;
    QObject nmObj;
    new MockRadioNmAdaptor(&state, &nmObj);
    new MockRadioNmPropsAdaptor(&state, &nmObj);
    QObject devObj;
    new MockRadioNmPropsAdaptor(&state, &devObj);
    QObject settingsObj;
    new MockRadioSettingsAdaptor(&state, &settingsObj);
    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager"),
        &nmObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(state.devicePath, &devObj, QDBusConnection::ExportAdaptors));
    QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
        &settingsObj, QDBusConnection::ExportAdaptors));

    NetworkRadioControl radio(bus, service);
    radio.setDeviceName(QStringLiteral("wlan0"));
    radio.setActive(true);
    QTRY_VERIFY(radio.hotspotSupported());
    QVERIFY(!radio.setWwanEnabled(true));

    QSignalSpy finished(&radio, &NetworkRadioControl::requestFinished);
    QVERIFY(!radio.startHotspot(QString(), QStringLiteral("hotspot-pass-1")));
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("rejected")}));
    QCOMPARE(radio.hotspotError(), QStringLiteral("rejected"));

    QVERIFY(!radio.startHotspot(QStringLiteral("PunchiNet"), QStringLiteral("short")));
    QCOMPARE(finished.takeFirst(), QVariantList({false, QStringLiteral("auth")}));
    QCOMPARE(radio.hotspotError(), QStringLiteral("auth"));

    radio.clearHotspotError();
    QCOMPARE(radio.hotspotError(), QString());

    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager/Settings"));
    bus.unregisterObject(state.devicePath);
    bus.unregisterObject(QStringLiteral("/org/freedesktop/NetworkManager"));
    bus.unregisterService(service);
}

QTEST_MAIN(WifiConnectorTest)
#include "wifi_connector_test.moc"
