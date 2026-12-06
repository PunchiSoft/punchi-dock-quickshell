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

    void readsOsReleaseAndProcUptime()
    {
        qunsetenv("XDG_SESSION_DESKTOP");
        qputenv("XDG_CURRENT_DESKTOP", "KDE");
        qputenv("XDG_SESSION_TYPE", "wayland");

        DistributionInfo info;
        QVERIFY(!info.name().isEmpty());
        QCOMPARE(info.sessionName(), QStringLiteral("KDE · wayland"));
        QVERIFY(info.uptimeText().startsWith(QStringLiteral("up ")));
        info.refreshUptime();
        QVERIFY(info.uptimeText().startsWith(QStringLiteral("up ")));
    }
};

QTEST_MAIN(DistributionInfoTest)
#include "distribution_info_test.moc"
