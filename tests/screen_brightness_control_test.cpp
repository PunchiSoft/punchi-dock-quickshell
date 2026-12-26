// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QElapsedTimer>
#include <QTimer>
#include <QtTest>

#include "adapters/kde/native/brightness/keyboardbrightnesscontrol.h"
#include "adapters/kde/native/brightness/screenbrightnesscontrol.h"

class DelayedBrightnessController : public QDBusVirtualObject
{
public:
    int replyDelayMs = 200;
    QStringList displayNames = {QStringLiteral("display0"), QStringLiteral("display1")};
    bool failRequests = false;
    int getCalls = 0;

    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        if (message.interface() == QLatin1String("org.freedesktop.DBus.Properties")
            && message.member() == QLatin1String("Get")) {
            ++getCalls;
            message.setDelayedReply(true);
            if (failRequests) {
                connection.send(message.createErrorReply(
                    QDBusError::TimedOut, QStringLiteral("simulated timeout")));
                return true;
            }
            const QStringList names = displayNames;
            QTimer::singleShot(replyDelayMs, this, [connection, message, names]() {
                connection.send(message.createReply(QVariant::fromValue(QDBusVariant(names))));
            });
            return true;
        }
        return false;
    }
};

class DelayedDisplayObject : public QDBusVirtualObject
{
public:
    DelayedDisplayObject(QString label, bool internal, int brightness, int maximum)
        : label(std::move(label)), internal(internal),
          brightness(brightness), maximum(maximum) {}

    QString label;
    bool internal = false;
    int brightness = 5000;
    int maximum = 10000;
    int replyDelayMs = 200;
    bool failRequests = false;
    QList<quint32> observedFlags;

    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        if (message.interface() == QLatin1String("org.freedesktop.DBus.Properties")
            && message.member() == QLatin1String("GetAll")) {
            message.setDelayedReply(true);
            if (failRequests) {
                connection.send(message.createErrorReply(
                    QDBusError::TimedOut, QStringLiteral("simulated timeout")));
                return true;
            }
            const QVariantMap props = {
                {QStringLiteral("Label"), label},
                {QStringLiteral("IsInternal"), internal},
                {QStringLiteral("Brightness"), brightness},
                {QStringLiteral("MaxBrightness"), maximum},
            };
            QTimer::singleShot(replyDelayMs, this, [connection, message, props]() {
                connection.send(message.createReply(props));
            });
            return true;
        }
        if (message.interface() == QLatin1String("org.freedesktop.DBus.Properties")
            && message.member() == QLatin1String("Get")) {
            message.setDelayedReply(true);
            if (failRequests) {
                connection.send(message.createErrorReply(
                    QDBusError::TimedOut, QStringLiteral("simulated timeout")));
                return true;
            }
            const int value = brightness;
            QTimer::singleShot(replyDelayMs, this, [connection, message, value]() {
                connection.send(message.createReply(QVariant::fromValue(QDBusVariant(value))));
            });
            return true;
        }
        if (message.interface() == QLatin1String("org.kde.ScreenBrightness.Display")
            && message.member() == QLatin1String("SetBrightness")) {
            const QList<QVariant> args = message.arguments();
            if (args.size() >= 2) {
                brightness = qBound(0, args.at(0).toInt(), maximum);
                observedFlags.append(args.at(1).toUInt());
            }
            message.setDelayedReply(true);
            if (failRequests) {
                connection.send(message.createErrorReply(
                    QDBusError::TimedOut, QStringLiteral("simulated timeout")));
                return true;
            }
            QTimer::singleShot(replyDelayMs, this, [connection, message]() {
                connection.send(message.createReply());
            });
            return true;
        }
        return false;
    }
};

class DelayedKeyboardObject : public QDBusVirtualObject
{
public:
    int maxVal = 4;
    int curVal = 2;
    int replyDelayMs = 200;

    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        if (message.interface()
            != QLatin1String("org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl")) {
            return false;
        }
        if (message.member() == QLatin1String("keyboardBrightnessMax")) {
            message.setDelayedReply(true);
            const int value = maxVal;
            QTimer::singleShot(replyDelayMs, this, [connection, message, value]() {
                connection.send(message.createReply(value));
            });
            return true;
        }
        if (message.member() == QLatin1String("keyboardBrightness")) {
            message.setDelayedReply(true);
            const int value = curVal;
            QTimer::singleShot(replyDelayMs, this, [connection, message, value]() {
                connection.send(message.createReply(value));
            });
            return true;
        }
        if (message.member() == QLatin1String("setKeyboardBrightness")) {
            if (!message.arguments().isEmpty()) {
                curVal = qBound(0, message.arguments().first().toInt(), maxVal);
            }
            connection.send(message.createReply());
            return true;
        }
        return false;
    }
};

class ScreenBrightnessControlTest : public QObject
{
    Q_OBJECT
private slots:
    void asyncRebuildWriteAndFlagsDoNotBlockGui()
    {
        const QString serverName = QStringLiteral("mock-brightness-server");
        QDBusConnection serverBus = QDBusConnection::connectToBus(
            QDBusConnection::SessionBus, serverName);
        QVERIFY(serverBus.isConnected());
        QVERIFY(serverBus.registerService(QStringLiteral("org.kde.ScreenBrightness")));

        DelayedBrightnessController controller;
        QVERIFY(serverBus.registerVirtualObject(
            QStringLiteral("/org/kde/ScreenBrightness"), &controller));

        DelayedDisplayObject display0(QStringLiteral("Built-in"), true, 4000, 10000);
        QVERIFY(serverBus.registerVirtualObject(
            QStringLiteral("/org/kde/ScreenBrightness/display0"), &display0));

        DelayedDisplayObject display1(QStringLiteral("External"), false, 7000, 10000);
        QVERIFY(serverBus.registerVirtualObject(
            QStringLiteral("/org/kde/ScreenBrightness/display1"), &display1));

        {
            ScreenBrightnessControl control;
            QElapsedTimer timer;
            timer.start();
            control.setMonitoring(true);
            const qint64 elapsedMs = timer.elapsed();
            qInfo() << "ScreenBrightnessControl::setMonitoring(true) returned in" << elapsedMs << "ms";
            QVERIFY2(elapsedMs < 80, qPrintable(QStringLiteral("Blocked GUI thread for %1 ms").arg(elapsedMs)));
            QVERIFY(control.available());

            // 1. A 10 ms GUI timer must fire before the 200 ms D-Bus replies complete.
            bool timerFiredBeforeReplies = false;
            QTimer::singleShot(10, this, [&]() {
                timerFiredBeforeReplies = control.displays().isEmpty();
            });
            QTRY_VERIFY(timerFiredBeforeReplies);

            // Both displays arrive once async replies settle.
            QTRY_COMPARE_WITH_TIMEOUT(control.displays().size(), 2, 2000);
            QCOMPARE(control.displays().at(0).toMap().value(QStringLiteral("id")).toString(),
                QStringLiteral("display0"));
            QCOMPARE(control.displays().at(0).toMap().value(QStringLiteral("percent")).toInt(), 40);
            QCOMPARE(control.displays().at(1).toMap().value(QStringLiteral("percent")).toInt(), 70);

            // 2. True out-of-order stale-generation reply is ignored.
            display0.replyDelayMs = 20;
            display1.replyDelayMs = 20;
            controller.displayNames = {QStringLiteral("display0")};
            controller.replyDelayMs = 260;
            control.refresh();
            QTest::qWait(70);
            controller.displayNames = {QStringLiteral("display0"), QStringLiteral("display1")};
            controller.replyDelayMs = 20;
            control.refresh();
            QTRY_COMPARE_WITH_TIMEOUT(control.displays().size(), 2, 2000);
            QTest::qWait(320);
            QCOMPARE(control.displays().size(), 2);

            // 3. Transient D-Bus error (on controller Get or display GetAll) preserves last valid displays.
            controller.failRequests = true;
            control.refresh();
            QTest::qWait(150);
            QCOMPARE(control.displays().size(), 2);
            controller.failRequests = false;

            display0.failRequests = true;
            display1.failRequests = true;
            control.refresh();
            QTest::qWait(150);
            QCOMPARE(control.displays().size(), 2);
            display0.failRequests = false;
            display1.failRequests = false;

            // 4. Disconnecting all displays clears the list; restoring repopulates it.
            controller.displayNames.clear();
            control.refresh();
            QTRY_COMPARE_WITH_TIMEOUT(control.displays().size(), 0, 2000);
            controller.displayNames = {QStringLiteral("display0"), QStringLiteral("display1")};
            control.refresh();
            QTRY_COMPARE_WITH_TIMEOUT(control.displays().size(), 2, 2000);

            // 5. Coalescing + OSD flags: rapid updates coalesce to the last value.
            display0.replyDelayMs = 20;
            QVERIFY(control.setPercent(QStringLiteral("display0"), 30));
            QVERIFY(control.setPercent(QStringLiteral("display0"), 60));
            QTRY_COMPARE_WITH_TIMEOUT(display0.observedFlags.size(), 1, 2000);
            QCOMPARE(display0.observedFlags.last(), quint32(0));
            QCOMPARE(display0.brightness, 6000);
            QTRY_VERIFY_WITH_TIMEOUT(!control.pending(), 2000);
            QVERIFY(control.lastSuccess());

            control.setShowOsd(false);
            QVERIFY(control.setPercent(QStringLiteral("display0"), 80));
            QTRY_COMPARE_WITH_TIMEOUT(display0.observedFlags.size(), 2, 2000);
            QCOMPARE(display0.observedFlags.last(), quint32(1));
            QCOMPARE(display0.brightness, 8000);
            QTRY_VERIFY_WITH_TIMEOUT(!control.pending(), 2000);
            QVERIFY(control.lastSuccess());

            // 6. Service owner loss clears availability and displays; re-registering recovers.
            QVERIFY(serverBus.unregisterService(QStringLiteral("org.kde.ScreenBrightness")));
            QTRY_VERIFY_WITH_TIMEOUT(!control.available(), 2000);
            QCOMPARE(control.displays().size(), 0);
            QVERIFY(serverBus.registerService(QStringLiteral("org.kde.ScreenBrightness")));
            QTRY_VERIFY_WITH_TIMEOUT(control.available(), 2000);
            QTRY_COMPARE_WITH_TIMEOUT(control.displays().size(), 2, 2000);

            // 7. Destroying the consumer with replies in flight must stay safe.
            controller.replyDelayMs = 300;
            control.refresh();
            QTest::qWait(60);
        }
        QTest::qWait(350);

        serverBus.unregisterObject(QStringLiteral("/org/kde/ScreenBrightness/display1"));
        serverBus.unregisterObject(QStringLiteral("/org/kde/ScreenBrightness/display0"));
        serverBus.unregisterObject(QStringLiteral("/org/kde/ScreenBrightness"));
        serverBus.unregisterService(QStringLiteral("org.kde.ScreenBrightness"));
        QDBusConnection::disconnectFromBus(serverName);
    }

    void keyboardBrightnessRefreshIsNonBlocking()
    {
        const QString serverName = QStringLiteral("mock-keyboard-server");
        QDBusConnection serverBus = QDBusConnection::connectToBus(
            QDBusConnection::SessionBus, serverName);
        QVERIFY(serverBus.isConnected());
        QVERIFY(serverBus.registerService(QStringLiteral("org.kde.Solid.PowerManagement")));

        DelayedKeyboardObject mockKb;
        QVERIFY(serverBus.registerVirtualObject(
            QStringLiteral("/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl"),
            &mockKb));

        {
            KeyboardBrightnessControl kb;
            QElapsedTimer timer;
            timer.start();
            kb.setMonitoring(true);
            const qint64 elapsedMs = timer.elapsed();
            qInfo() << "KeyboardBrightnessControl::setMonitoring(true) returned in" << elapsedMs << "ms";
            QVERIFY2(elapsedMs < 80, qPrintable(QStringLiteral("Blocked GUI thread for %1 ms").arg(elapsedMs)));

            QTRY_VERIFY_WITH_TIMEOUT(kb.available(), 2000);
            QCOMPARE(kb.maxBrightness(), 4);
            QCOMPARE(kb.brightness(), 2);
            QCOMPARE(kb.percent(), 50);

            QVERIFY(kb.setPercent(75));
            QTRY_COMPARE_WITH_TIMEOUT(kb.brightness(), 3, 2000);
            QCOMPARE(kb.percent(), 75);
            QCOMPARE(mockKb.curVal, 3);
        }

        serverBus.unregisterObject(
            QStringLiteral("/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl"));
        serverBus.unregisterService(QStringLiteral("org.kde.Solid.PowerManagement"));
        QDBusConnection::disconnectFromBus(serverName);
    }
};

QTEST_GUILESS_MAIN(ScreenBrightnessControlTest)
#include "screen_brightness_control_test.moc"
