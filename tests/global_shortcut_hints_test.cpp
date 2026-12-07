// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include "adapters/kde/native/shortcuts/globalshortcuthints.h"

class GlobalShortcutHintsTest : public QObject
{
    Q_OBJECT

private slots:
    void formatBestShortcutPrefersStandardModifierOverHardwareKey()
    {
        QCOMPARE(GlobalShortcutHints::formatBestShortcut({}), QString());
        const QList<QKeySequence> lockKeys{
            QKeySequence(Qt::Key_ScreenSaver),
            QKeySequence(Qt::META | Qt::Key_L)
        };
        QCOMPARE(GlobalShortcutHints::formatBestShortcut(lockKeys),
            QKeySequence(Qt::META | Qt::Key_L).toString(QKeySequence::NativeText));

        const QList<QKeySequence> screenSaverOnly{QKeySequence(Qt::Key_ScreenSaver)};
        QCOMPARE(GlobalShortcutHints::formatBestShortcut(screenSaverOnly),
            QKeySequence(Qt::Key_ScreenSaver).toString(QKeySequence::NativeText));

        const QList<QKeySequence> powerProfileKeys{
            QKeySequence(Qt::Key_Battery),
            QKeySequence(Qt::META | Qt::Key_B)
        };
        QCOMPARE(GlobalShortcutHints::formatBestShortcut(powerProfileKeys),
            QKeySequence(Qt::META | Qt::Key_B).toString(QKeySequence::NativeText));
    }

    void inactiveLookupReturnsEmptyWithoutQueryingService()
    {
        GlobalShortcutHints hints;
        QCOMPARE(hints.active(), false);
        QCOMPARE(hints.lookup(QStringLiteral("ksmserver"), QStringLiteral("Lock Session")), QString());
        QCOMPARE(hints.lockShortcut(), QString());
        QCOMPARE(hints.logoutShortcut(), QString());
        QCOMPARE(hints.systemMonitorShortcut(), QString());
        QCOMPARE(hints.powerProfileShortcut(), QString());
    }
};

QTEST_MAIN(GlobalShortcutHintsTest)
#include "global_shortcut_hints_test.moc"
