// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QByteArray>
#include <QDate>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace PunchiWeatherParser {

inline constexpr int kMaxResponseBytes = 131072; // 128 KiB cap per reply
inline constexpr int kMaxSearchResults = 8;
inline constexpr int kMaxForecastDays = 4; // today + next 3 days

struct ConditionPresentation {
    QString key;
    QString iconName;
};

// Strips ASCII control characters and collapses extraneous whitespace.
QString sanitizeLabel(const QString &raw, int maxLength = 96);

// Validates geographic coordinates within WGS84 bounds.
bool validCoordinates(double latitude, double longitude);

// Maps an Open-Meteo WMO weather interpretation code to a canonical condition key
// and Breeze/Freedesktop icon name.
ConditionPresentation mapWmoCode(int wmoCode, bool isDay = true);

// Maps a localized UI language code ("es", "en", etc.) to a 2-letter BCP47 tag
// accepted by Open-Meteo Geocoding; falls back to "en".
QString sanitizeLanguageCode(const QString &bcp47);

// Parses Open-Meteo Geocoding JSON into a QVariantList of normalized maps:
// { name, admin1, country, displayName, latitude, longitude }.
// Returns false with outError when the payload exceeds kMaxResponseBytes or is malformed.
bool parseGeocodingResponse(const QByteArray &payload, QVariantList *outResults, QString *outError);

// Parses Open-Meteo Forecast JSON into a normalized map:
// { valid, temperature, conditionCode, conditionKey, iconName, isDay,
//   highTemp, lowTemp, unitSymbol, daily: [{ dateIso, dayOfWeek, conditionCode,
//   conditionKey, iconName, highTemp, lowTemp }] }.
bool parseForecastResponse(const QByteArray &payload, bool celsius, QVariantMap *outForecast, QString *outError);

} // namespace PunchiWeatherParser
