// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>

#include "adapters/kde/native/weather/weatherparser.h"

class WeatherParserTest : public QObject
{
    Q_OBJECT

private slots:
    void mapsWmoCodesAndSanitizesLabels()
    {
        const auto clearDay = PunchiWeatherParser::mapWmoCode(0, true);
        QCOMPARE(clearDay.key, QStringLiteral("clear"));
        QCOMPARE(clearDay.iconName, QStringLiteral("weather-clear"));

        const auto clearNight = PunchiWeatherParser::mapWmoCode(0, false);
        QCOMPARE(clearNight.key, QStringLiteral("clear"));
        QCOMPARE(clearNight.iconName, QStringLiteral("weather-clear-night"));

        const auto partly = PunchiWeatherParser::mapWmoCode(2, true);
        QCOMPARE(partly.key, QStringLiteral("partly-cloudy"));
        QCOMPARE(partly.iconName, QStringLiteral("weather-few-clouds"));

        const auto storm = PunchiWeatherParser::mapWmoCode(95, true);
        QCOMPARE(storm.key, QStringLiteral("thunderstorm"));
        QCOMPARE(storm.iconName, QStringLiteral("weather-storm"));

        QCOMPARE(PunchiWeatherParser::sanitizeLanguageCode(QStringLiteral("es_CL")), QStringLiteral("es"));
        QCOMPARE(PunchiWeatherParser::sanitizeLanguageCode(QStringLiteral("bad")), QStringLiteral("en"));
        QCOMPARE(PunchiWeatherParser::sanitizeLabel(QStringLiteral("  Los \tÁngeles\n\x01  "), 80),
            QStringLiteral("Los Ángeles"));
    }

    void parsesOpenMeteoGeocodingAndRejectsInvalidOrOversized()
    {
        const QByteArray sample = R"({
            "results": [
                {
                    "name": "Los Ángeles",
                    "admin1": "Biobío",
                    "country": "Chile",
                    "latitude": -37.4697,
                    "longitude": -72.3537
                },
                {
                    "name": "BadCoords",
                    "latitude": 120.0,
                    "longitude": 10.0
                }
            ]
        })";

        QVariantList results;
        QString err;
        QVERIFY(PunchiWeatherParser::parseGeocodingResponse(sample, &results, &err));
        QCOMPARE(err, QString());
        QCOMPARE(results.size(), 1);
        const QVariantMap first = results.first().toMap();
        QCOMPARE(first.value(QStringLiteral("name")).toString(), QStringLiteral("Los Ángeles"));
        QCOMPARE(first.value(QStringLiteral("admin1")).toString(), QStringLiteral("Biobío"));
        QCOMPARE(first.value(QStringLiteral("displayName")).toString(),
            QStringLiteral("Los Ángeles, Biobío"));

        // Missing results key is valid empty result.
        QVERIFY(PunchiWeatherParser::parseGeocodingResponse(QByteArray("{}"), &results, &err));
        QCOMPARE(results.size(), 0);

        // Oversized or malformed payload fails explicitly.
        const QByteArray tooLarge(PunchiWeatherParser::kMaxResponseBytes + 10, 'x');
        QVERIFY(!PunchiWeatherParser::parseGeocodingResponse(tooLarge, &results, &err));
        QCOMPARE(err, QStringLiteral("invalid-size"));
        QVERIFY(!PunchiWeatherParser::parseGeocodingResponse(QByteArray("{broken"), &results, &err));
        QCOMPARE(err, QStringLiteral("invalid-json"));
    }

    void parsesOpenMeteoForecastAndDailySummary()
    {
        const QByteArray payload = R"({
            "current": {
                "temperature_2m": 18.6,
                "weather_code": 2,
                "is_day": 1
            },
            "daily": {
                "time": ["2026-12-06", "2026-12-07", "2026-12-08", "2026-12-09"],
                "weather_code": [2, 0, 61, 3],
                "temperature_2m_max": [23.4, 25.1, 17.8, 20.2],
                "temperature_2m_min": [10.6, 9.8, 8.4, 9.1]
            }
        })";

        QVariantMap forecast;
        QString err;
        QVERIFY(PunchiWeatherParser::parseForecastResponse(payload, true, &forecast, &err));
        QCOMPARE(forecast.value(QStringLiteral("valid")).toBool(), true);
        QCOMPARE(forecast.value(QStringLiteral("temperature")).toInt(), 19);
        QCOMPARE(forecast.value(QStringLiteral("conditionKey")).toString(), QStringLiteral("partly-cloudy"));
        QCOMPARE(forecast.value(QStringLiteral("iconName")).toString(), QStringLiteral("weather-few-clouds"));
        QCOMPARE(forecast.value(QStringLiteral("highTemp")).toInt(), 23);
        QCOMPARE(forecast.value(QStringLiteral("lowTemp")).toInt(), 11);
        QCOMPARE(forecast.value(QStringLiteral("unitSymbol")).toString(), QStringLiteral("°C"));

        const QVariantList daily = forecast.value(QStringLiteral("daily")).toList();
        QCOMPARE(daily.size(), 3);
        QCOMPARE(daily.at(0).toMap().value(QStringLiteral("highTemp")).toInt(), 25);
        QCOMPARE(daily.at(1).toMap().value(QStringLiteral("iconName")).toString(), QStringLiteral("weather-showers"));

        QVERIFY(!PunchiWeatherParser::parseForecastResponse(QByteArray("{\"current\":{}}"), true, &forecast, &err));
        QCOMPARE(err, QStringLiteral("missing-current"));
    }
};

QTEST_MAIN(WeatherParserTest)
#include "weather_parser_test.moc"
