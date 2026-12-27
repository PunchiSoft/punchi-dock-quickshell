// SPDX-License-Identifier: GPL-3.0-or-later
#include <KConfigGroup>
#include <KSharedConfig>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QTemporaryDir>
#include <QtTest>
#include "adapters/kde/native/brightness/nightlightcontrol.h"

class MockNightLightObject : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin.NightLight")
public:
    bool available = true;
    bool enabled = false;
    bool running = false;
    bool inhibited = false;
    int mode = 0;
    int currentTemperature = 6500;
    int targetTemperature = 6500;
    QList<quint32> previews;
    int stopPreviewCalls = 0;
    quint32 nextCookie = 41;
    QList<quint32> uninhibitCookies;

public slots:
    Q_SCRIPTABLE void preview(quint32 temperature)
    {
        previews.append(temperature);
    }
    Q_SCRIPTABLE void stopPreview()
    {
        ++stopPreviewCalls;
    }
    Q_SCRIPTABLE quint32 inhibit()
    {
        inhibited = true;
        return nextCookie++;
    }
    Q_SCRIPTABLE void uninhibit(quint32 cookie)
    {
        uninhibitCookies.append(cookie);
        inhibited = false;
    }
};

class MockNightLightPropertiesAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockNightLightPropertiesAdaptor(MockNightLightObject *parent)
        : QDBusAbstractAdaptor(parent), m_target(parent) {}

public slots:
    QVariantMap GetAll(const QString &interfaceName)
    {
        if (interfaceName != QLatin1String("org.kde.KWin.NightLight"))
            return {};
        return {
            {QStringLiteral("available"), m_target->available},
            {QStringLiteral("enabled"), m_target->enabled},
            {QStringLiteral("running"), m_target->running},
            {QStringLiteral("inhibited"), m_target->inhibited},
            {QStringLiteral("mode"), m_target->mode},
            {QStringLiteral("currentTemperature"), m_target->currentTemperature},
            {QStringLiteral("targetTemperature"), m_target->targetTemperature},
        };
    }

private:
    MockNightLightObject *m_target;
};

class MockKWinObject : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin")
public:
    explicit MockKWinObject(MockNightLightObject *nl, QObject *parent = nullptr)
        : QObject(parent), m_nl(nl) {}
    int reconfigureCalls = 0;

public slots:
    Q_SCRIPTABLE void reconfigure()
    {
        ++reconfigureCalls;
        auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
        config->reparseConfiguration();
        const KConfigGroup group(config, QStringLiteral("NightColor"));
        m_nl->enabled = group.readEntry("Active", false);
        m_nl->mode = group.readEntry("Mode", 0);
        const int temp = group.readEntry("NightTemperature", 4500);
        m_nl->running = m_nl->enabled && !m_nl->inhibited;
        m_nl->currentTemperature = m_nl->running ? temp : 6500;
        m_nl->targetTemperature = m_nl->running ? temp : 6500;
    }

private:
    MockNightLightObject *m_nl;
};

class NightLightControlTest : public QObject
{
    Q_OBJECT
private slots:
    void strengthAndTemperatureMapping()
    {
        QCOMPARE(NightLightControl::strengthForTemperature(6500), 0);
        QCOMPARE(NightLightControl::strengthForTemperature(1000), 100);
        QCOMPARE(NightLightControl::strengthForTemperature(4500), 36);
        QCOMPARE(NightLightControl::strengthForTemperature(9000), 0);
        QCOMPARE(NightLightControl::strengthForTemperature(500), 100);

        QCOMPARE(NightLightControl::temperatureForStrength(0), 6500);
        QCOMPARE(NightLightControl::temperatureForStrength(100), 1000);
        QCOMPARE(NightLightControl::temperatureForStrength(50), 3800);
        QCOMPARE(NightLightControl::temperatureForStrength(60), 3200);
        QCOMPARE(NightLightControl::temperatureForStrength(-10), 6500);
        QCOMPARE(NightLightControl::temperatureForStrength(150), 1000);
    }

    void enableToggleStrengthPreviewAndTeardown()
    {
        QTemporaryDir configDir;
        QVERIFY(configDir.isValid());
        qputenv("XDG_CONFIG_HOME", configDir.path().toUtf8());

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());
        QVERIFY(bus.registerService(QStringLiteral("org.kde.KWin")));

        MockNightLightObject mockNl;
        new MockNightLightPropertiesAdaptor(&mockNl);
        QVERIFY(bus.registerObject(QStringLiteral("/org/kde/KWin/NightLight"), &mockNl,
            QDBusConnection::ExportScriptableSlots | QDBusConnection::ExportAdaptors));

        MockKWinObject mockKWin(&mockNl);
        QVERIFY(bus.registerObject(QStringLiteral("/KWin"), &mockKWin,
            QDBusConnection::ExportScriptableSlots));

        {
            NightLightControl control;
            control.setMonitoring(true);
            QTRY_VERIFY(control.available());
            QVERIFY(!control.enabled());
            QCOMPARE(control.strength(), 36);

            // Preview and setStrength refuse writes while disabled.
            QVERIFY(!control.previewStrength(60));
            QVERIFY(!control.setStrength(50));

            // Enable writes Active=true and Mode=0 (Constant) and triggers KWin reconfigure.
            QVERIFY(control.setEnabled(true));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 1);
            QTRY_VERIFY(!control.busy());
            QVERIFY(control.enabled());
            QVERIFY(control.running());

            {
                auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
                cfg->reparseConfiguration();
                const KConfigGroup group(cfg, QStringLiteral("NightColor"));
                QCOMPARE(group.readEntry("Active", false), true);
                QCOMPARE(group.readEntry("Mode", -1), 0);
            }

            // Live preview and strength commit.
            QVERIFY(control.previewStrength(60));
            QTRY_COMPARE(mockNl.previews.size(), 1);
            QCOMPARE(mockNl.previews.last(), quint32(3200));

            QVERIFY(control.setStrength(50));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 2);
            QTRY_VERIFY(!control.busy());
            QCOMPARE(control.strength(), 49);
            QTRY_COMPARE(control.currentTemperature(), 3800);

            {
                auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
                cfg->reparseConfiguration();
                const KConfigGroup group(cfg, QStringLiteral("NightColor"));
                QCOMPARE(group.readEntry("NightTemperature", 0), 3800);
            }

            control.stopPreview();
            QTRY_COMPARE(mockNl.stopPreviewCalls, 1);

            // Disable writes Active=false and reconfigures KWin.
            QVERIFY(control.setEnabled(false));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 3);
            QTRY_VERIFY(!control.busy());
            QVERIFY(!control.enabled());

            // Re-enable, start a preview, and ensure destructor releases preview cleanly.
            QVERIFY(control.setEnabled(true));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 4);
            QTRY_VERIFY(!control.busy());
            QVERIFY(control.previewStrength(80));
            QTRY_COMPARE(mockNl.previews.size(), 2);

            // External inhibition: unowned resume must return false and stay inhibited.
            mockNl.inhibited = true;
            QVERIFY(control.setEnabled(true));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 5);
            QTRY_VERIFY(!control.busy());
            QTRY_VERIFY(control.inhibited());
            QVERIFY(!control.setInhibited(false));
            QVERIFY(control.inhibited());

            // Pre-existing KDE schedule (Mode=1 / DarkLight) must be preserved when enabling.
            mockNl.inhibited = false;
            QVERIFY(control.setEnabled(false));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 6);
            QTRY_VERIFY(!control.busy());
            {
                auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
                KConfigGroup group(cfg, QStringLiteral("NightColor"));
                group.writeEntry("Mode", 1);
                QVERIFY(group.sync());
            }
            QVERIFY(control.setEnabled(true));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 7);
            QTRY_VERIFY(!control.busy());
            {
                auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
                cfg->reparseConfiguration();
                const KConfigGroup group(cfg, QStringLiteral("NightColor"));
                QCOMPARE(group.readEntry("Active", false), true);
                QCOMPARE(group.readEntry("Mode", -1), 1);
            }
            QCOMPARE(control.mode(), 1);

            // setMode updates Mode between Constant (0) and DarkLight (1) while rejecting invalid values.
            QVERIFY(!control.setMode(99));
            QVERIFY(control.setMode(0));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 8);
            QTRY_VERIFY(!control.busy());
            QCOMPARE(control.mode(), 0);
            QVERIFY(control.setMode(1));
            QTRY_COMPARE(mockKWin.reconfigureCalls, 9);
            QTRY_VERIFY(!control.busy());
            QCOMPARE(control.mode(), 1);
        }

        QTRY_COMPARE(mockNl.stopPreviewCalls, 2);
        bus.unregisterObject(QStringLiteral("/KWin"));
        bus.unregisterObject(QStringLiteral("/org/kde/KWin/NightLight"));
        bus.unregisterService(QStringLiteral("org.kde.KWin"));
    }
};

QTEST_GUILESS_MAIN(NightLightControlTest)
#include "night_light_control_test.moc"
