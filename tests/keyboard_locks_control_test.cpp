// SPDX-License-Identifier: GPL-3.0-or-later

#include <QtTest>

#include "desktop/keyboardlockscontrol.h"

class KeyboardLocksControlTest : public QObject
{
    Q_OBJECT

private slots:
    void parsesBrightnessValues()
    {
        QVERIFY(!KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("0\n")));
        QVERIFY(!KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("")));
        QVERIFY(!KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("abc")));
        QVERIFY(!KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("-1")));
        QVERIFY(KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("1\n")));
        QVERIFY(KeyboardLocksControl::parseBrightnessValue(QByteArrayLiteral("255")));
    }

    void formatsBadgeAndStatusAcrossStates()
    {
        QCOMPARE(KeyboardLocksControl::formatBadge(false, false), QString());
        QCOMPARE(KeyboardLocksControl::formatBadge(true, false), QStringLiteral("CAPS"));
        QCOMPARE(KeyboardLocksControl::formatBadge(false, true), QStringLiteral("NUM"));
        QCOMPARE(KeyboardLocksControl::formatBadge(true, true), QStringLiteral("CAPS · NUM"));

        QCOMPARE(KeyboardLocksControl::formatStatus(false, true, true, QStringLiteral("IBus")),
                 QStringLiteral("Keyboard lock LEDs unavailable"));
        QCOMPARE(KeyboardLocksControl::formatStatus(true, false, false, QString()),
                 QStringLiteral("Locks off"));
        QCOMPARE(KeyboardLocksControl::formatStatus(true, true, false, QStringLiteral("IBus")),
                 QStringLiteral("Caps Lock on · IBus active"));
        QCOMPARE(KeyboardLocksControl::formatStatus(true, true, true, QStringLiteral("Fcitx5")),
                 QStringLiteral("Caps Lock on · Num Lock on · Fcitx5 active"));
    }

    void updatesReactivePropertiesOnlyOnChange()
    {
        KeyboardLocksControl control;
        QSignalSpy spy(&control, &KeyboardLocksControl::stateChanged);
        QSignalSpy toggleSpy(&control, &KeyboardLocksControl::lockToggled);

        control.applyState(true, false, false, QString());
        QCOMPARE(spy.count(), 1);
        // Initial snapshot must never trigger an OSD toggle alert.
        QCOMPARE(toggleSpy.count(), 0);
        QCOMPARE(control.available(), true);
        QCOMPARE(control.anyLockOn(), false);
        QCOMPARE(control.badgeText(), QString());

        // Duplicate state does not emit redundant notifications.
        control.applyState(true, false, false, QString());
        QCOMPARE(spy.count(), 1);
        QCOMPARE(toggleSpy.count(), 0);

        control.applyState(true, true, true, QStringLiteral("IBus"));
        QCOMPARE(spy.count(), 2);
        QCOMPARE(toggleSpy.count(), 2);
        QCOMPARE(toggleSpy.at(0).at(0).toString(), QStringLiteral("caps"));
        QCOMPARE(toggleSpy.at(0).at(1).toBool(), true);
        QCOMPARE(toggleSpy.at(1).at(0).toString(), QStringLiteral("num"));
        QCOMPARE(toggleSpy.at(1).at(1).toBool(), true);
        QCOMPARE(control.capsLock(), true);
        QCOMPARE(control.numLock(), true);
        QCOMPARE(control.anyLockOn(), true);
        QCOMPARE(control.badgeText(), QStringLiteral("CAPS · NUM"));
        QCOMPARE(control.inputMethodName(), QStringLiteral("IBus"));

        // Toggling only Caps Lock emits only a caps event.
        control.applyState(true, false, true, QStringLiteral("IBus"));
        QCOMPARE(toggleSpy.count(), 3);
        QCOMPARE(toggleSpy.at(2).at(0).toString(), QStringLiteral("caps"));
        QCOMPARE(toggleSpy.at(2).at(1).toBool(), false);
    }
};

QTEST_MAIN(KeyboardLocksControlTest)
#include "keyboard_locks_control_test.moc"
