// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>

#include "holidayprovider.h"

class HolidayProviderTest : public QObject
{
    Q_OBJECT

private slots:
    void validatesRegionSettings()
    {
        QVERIFY(HolidayProvider::isValidRegionSetting(QStringLiteral("auto")));
        QVERIFY(HolidayProvider::isValidRegionSetting(QStringLiteral("cl_es")));
        QVERIFY(HolidayProvider::isValidRegionSetting(QStringLiteral("us_en-us")));
        QVERIFY(!HolidayProvider::isValidRegionSetting(QString()));
        QVERIFY(!HolidayProvider::isValidRegionSetting(QStringLiteral("../etc/passwd")));
        QVERIFY(!HolidayProvider::isValidRegionSetting(QStringLiteral("cl/es")));
        QVERIFY(!HolidayProvider::isValidRegionSetting(QStringLiteral("bad\nvalue")));
        QVERIFY(!HolidayProvider::isValidRegionSetting(QString(40, QLatin1Char('a'))));
    }

    void discoversRegionsAndPrefersWeatherCountry()
    {
        HolidayProvider provider;
        const QVariantList regions = provider.availableRegions();
        QVERIFY(!regions.isEmpty());

        provider.setRegionSetting(QStringLiteral("auto"));
        provider.setWeatherCountry(QStringLiteral("Chile"));
        QVERIFY(provider.effectiveRegionCode().startsWith(QStringLiteral("cl_")));
        QVERIFY(!provider.effectiveRegionName().isEmpty());

        const QVariantMap dec = provider.holidaysForRange(
            QStringLiteral("2026-12-01"), QStringLiteral("2026-12-31"));
        QVERIFY(dec.contains(QStringLiteral("2026-12-25")));
        const QStringList dec25 = dec.value(QStringLiteral("2026-12-25")).toStringList();
        QVERIFY(!dec25.isEmpty());
    }

    void supportsExplicitRegionAndRejectsInvalidRanges()
    {
        HolidayProvider provider;
        provider.setRegionSetting(QStringLiteral("de_de"));
        QCOMPARE(provider.effectiveRegionCode(), QStringLiteral("de_de"));
        const QVariantMap dec = provider.holidaysForRange(
            QStringLiteral("2026-12-01"), QStringLiteral("2026-12-31"));
        QVERIFY(dec.contains(QStringLiteral("2026-12-25")));

        // Inverted or excessively wide ranges return empty maps safely.
        QVERIFY(provider.holidaysForRange(
            QStringLiteral("2026-12-31"), QStringLiteral("2026-12-01")).isEmpty());
        QVERIFY(provider.holidaysForRange(
            QStringLiteral("2024-01-01"), QStringLiteral("2026-12-31")).isEmpty());
        QVERIFY(provider.holidaysForRange(
            QStringLiteral("not-a-date"), QStringLiteral("2026-12-31")).isEmpty());

        // Malformed region setting falls back safely to auto.
        provider.setRegionSetting(QStringLiteral("../escape"));
        QCOMPARE(provider.regionSetting(), QStringLiteral("auto"));
    }
};

QTEST_MAIN(HolidayProviderTest)
#include "holiday_provider_test.moc"
