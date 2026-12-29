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
        QCOMPARE(hints.providerAvailable(), false);
        QVERIFY(hints.windowSwitcherMainShortcuts().isEmpty());
        QVERIFY(hints.windowSwitcherAlternativeShortcuts().isEmpty());
    }

    void formatAllShortcutsDeduplicatesAndPreservesOrder()
    {
        QVERIFY(GlobalShortcutHints::formatAllShortcuts({}).isEmpty());
        const QList<QKeySequence> keys{
            QKeySequence(Qt::ALT | Qt::Key_Tab),
            QKeySequence(),
            QKeySequence(Qt::ALT | Qt::Key_Tab),
            QKeySequence(Qt::META | Qt::Key_Tab)
        };
        const QStringList expected{
            QKeySequence(Qt::ALT | Qt::Key_Tab).toString(QKeySequence::NativeText),
            QKeySequence(Qt::META | Qt::Key_Tab).toString(QKeySequence::NativeText)
        };
        QCOMPARE(GlobalShortcutHints::formatAllShortcuts(keys), expected);
    }

    void buildShortcutEntryDistinguishesAssignedUnassignedAndUnavailable()
    {
        const QVariantMap assigned = GlobalShortcutHints::buildShortcutEntry(
            QStringLiteral("forward"), {QStringLiteral("Alt+Tab"), QStringLiteral("Meta+Tab")}, true);
        QCOMPARE(assigned.value(QStringLiteral("id")).toString(), QStringLiteral("forward"));
        QCOMPARE(assigned.value(QStringLiteral("available")).toBool(), true);
        QCOMPARE(assigned.value(QStringLiteral("assigned")).toBool(), true);
        QCOMPARE(assigned.value(QStringLiteral("bindings")).toStringList().size(), 2);

        const QVariantMap unassigned = GlobalShortcutHints::buildShortcutEntry(
            QStringLiteral("altForward"), {}, true);
        QCOMPARE(unassigned.value(QStringLiteral("available")).toBool(), true);
        QCOMPARE(unassigned.value(QStringLiteral("assigned")).toBool(), false);
        QVERIFY(unassigned.value(QStringLiteral("bindings")).toStringList().isEmpty());

        const QVariantMap unavailable = GlobalShortcutHints::buildShortcutEntry(
            QStringLiteral("forward"), {QStringLiteral("Alt+Tab")}, false);
        QCOMPARE(unavailable.value(QStringLiteral("available")).toBool(), false);
        QCOMPARE(unavailable.value(QStringLiteral("assigned")).toBool(), false);
        QVERIFY(unavailable.value(QStringLiteral("bindings")).toStringList().isEmpty());
    }
};

QTEST_MAIN(GlobalShortcutHintsTest)
#include "global_shortcut_hints_test.moc"
