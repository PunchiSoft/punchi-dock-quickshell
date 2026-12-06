// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include "adapters/kde/native/profile/distributioninfo.h"

class DistributionInfoTest : public QObject
{
    Q_OBJECT
private slots:
    void formatsUptimeMinutesHoursDays()
    {
        QCOMPARE(DistributionInfo::formatUptimeSeconds(0.0), QStringLiteral("up 0m"));
        QCOMPARE(DistributionInfo::formatUptimeSeconds(42.0 * 60.0), QStringLiteral("up 42m"));
        QCOMPARE(DistributionInfo::formatUptimeSeconds(3600.0 + 23.0 * 60.0), QStringLiteral("up 1h 23m"));
        QCOMPARE(DistributionInfo::formatUptimeSeconds(26.0 * 3600.0), QStringLiteral("up 1d 2h"));
        QCOMPARE(DistributionInfo::formatUptimeSeconds(-5.0), QString());
    }

    void formatsUniversalSessionAndCompositorLabels()
    {
        const QString desktopFile = QStringLiteral(
            "[Desktop Entry]\n"
            "Name=Plasma\n"
            "X-KDE-PluginInfo-Version=6.8.4\n");
        QCOMPARE(DistributionInfo::parseDesktopEntryVersion(desktopFile), QStringLiteral("6.8.4"));
        QCOMPARE(DistributionInfo::normalizeSessionProtocol(QStringLiteral("wayland")),
                 QStringLiteral("Wayland"));
        QCOMPARE(DistributionInfo::normalizeSessionProtocol(QStringLiteral("x11")),
                 QStringLiteral("X11"));
        QCOMPARE(DistributionInfo::formatSessionSummary(
                     QStringLiteral("KDE"), QStringLiteral("6.8.4"), QStringLiteral("Wayland")),
                 QStringLiteral("KDE Plasma 6.8.4 · Wayland"));
        QCOMPARE(DistributionInfo::formatSessionSummary(
                     QStringLiteral("KDE"), QString(), QStringLiteral("Wayland")),
                 QStringLiteral("KDE Plasma · Wayland"));
        QCOMPARE(DistributionInfo::formatSessionSummary(
                     QStringLiteral("GNOME"), QString(), QStringLiteral("Wayland")),
                 QStringLiteral("GNOME · Wayland"));
        QCOMPARE(DistributionInfo::formatCompositorLabel(QStringLiteral("KDE"), QStringLiteral("6.11.2")),
                 QStringLiteral("KWin · Qt 6.11"));
    }

    void readsOsReleaseAndProcUptime()
    {
        qunsetenv("XDG_SESSION_DESKTOP");
        qputenv("XDG_CURRENT_DESKTOP", "KDE");
        qputenv("XDG_SESSION_TYPE", "wayland");

        DistributionInfo info;
        QVERIFY(!info.name().isEmpty());
        QCOMPARE(info.sessionName(), QStringLiteral("KDE · wayland"));
        QCOMPARE(info.sessionProtocol(), QStringLiteral("Wayland"));
        QVERIFY(info.sessionSummary().contains(QStringLiteral("KDE Plasma")));
        QVERIFY(info.sessionSummary().contains(QStringLiteral("Wayland")));
        QVERIFY(!info.kernelVersion().isEmpty());
        QVERIFY(!info.hostName().isEmpty());
        QVERIFY(info.compositorLabel().startsWith(QStringLiteral("KWin")));
        QVERIFY(info.shellLabel().startsWith(QStringLiteral("Quickshell")));
        QVERIFY(info.uptimeText().startsWith(QStringLiteral("up ")));
        info.refreshUptime();
        QVERIFY(info.uptimeText().startsWith(QStringLiteral("up ")));
    }
};

QTEST_MAIN(DistributionInfoTest)
#include "distribution_info_test.moc"
