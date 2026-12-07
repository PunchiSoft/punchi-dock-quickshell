// SPDX-License-Identifier: GPL-3.0-or-later
#include "weatherparser.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QRegularExpression>
#include <cmath>

namespace PunchiWeatherParser {

namespace {
bool finiteInRange(double value, double minVal, double maxVal)
{
    return std::isfinite(value) && value >= minVal && value <= maxVal;
}

QString formatDisplayName(const QString &name, const QString &admin1, const QString &country)
{
    QStringList parts;
    if (!name.isEmpty())
        parts.append(name);
    if (!admin1.isEmpty() && admin1.compare(name, Qt::CaseInsensitive) != 0)
        parts.append(admin1);
    else if (!country.isEmpty() && country.compare(name, Qt::CaseInsensitive) != 0)
        parts.append(country);
    return parts.join(QStringLiteral(", "));
}
} // namespace

QString sanitizeLabel(const QString &raw, int maxLength)
{
    QString cleaned;
    cleaned.reserve(qMin(raw.size(), maxLength));
    for (QChar ch : raw) {
        const ushort code = ch.unicode();
        if (code < 0x20 || code == 0x7f)
            continue;
        cleaned.append(ch);
        if (cleaned.size() >= maxLength)
            break;
    }
    return cleaned.simplified();
}

bool validCoordinates(double latitude, double longitude)
{
    return finiteInRange(latitude, -90.0, 90.0) && finiteInRange(longitude, -180.0, 180.0);
}

ConditionPresentation mapWmoCode(int wmoCode, bool isDay)
{
    if (wmoCode == 0) {
        return {QStringLiteral("clear"),
                isDay ? QStringLiteral("weather-clear") : QStringLiteral("weather-clear-night")};
    }
    if (wmoCode == 1 || wmoCode == 2) {
        return {QStringLiteral("partly-cloudy"),
                isDay ? QStringLiteral("weather-few-clouds") : QStringLiteral("weather-few-clouds-night")};
    }
    if (wmoCode == 3) {
        return {QStringLiteral("cloudy"), QStringLiteral("weather-clouds")};
    }
    if (wmoCode == 45 || wmoCode == 48) {
        return {QStringLiteral("fog"), QStringLiteral("weather-fog")};
    }
    if (wmoCode >= 51 && wmoCode <= 57) {
        return {QStringLiteral("drizzle"), QStringLiteral("weather-showers-scattered")};
    }
    if ((wmoCode >= 61 && wmoCode <= 67) || (wmoCode >= 80 && wmoCode <= 82)) {
        return {QStringLiteral("rain"), QStringLiteral("weather-showers")};
    }
    if ((wmoCode >= 71 && wmoCode <= 77) || wmoCode == 85 || wmoCode == 86) {
        return {QStringLiteral("snow"), QStringLiteral("weather-snow")};
    }
    if (wmoCode >= 95 && wmoCode <= 99) {
        return {QStringLiteral("thunderstorm"), QStringLiteral("weather-storm")};
    }
    return {QStringLiteral("unknown"), QStringLiteral("weather-none-available")};
}

QString sanitizeLanguageCode(const QString &bcp47)
{
    static const QRegularExpression kLangPattern(QStringLiteral("^([a-zA-Z]{2})(?:$|[-_])"));
    const auto match = kLangPattern.match(bcp47.trimmed());
    if (match.hasMatch())
        return match.captured(1).toLower();
    return QStringLiteral("en");
}

bool parseGeocodingResponse(const QByteArray &payload, QVariantList *outResults, QString *outError)
{
    if (!outResults)
        return false;
    outResults->clear();
    if (payload.isEmpty() || payload.size() > kMaxResponseBytes) {
        if (outError)
            *outError = QStringLiteral("invalid-size");
        return false;
    }

    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(payload, &parseError);
    if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
        if (outError)
            *outError = QStringLiteral("invalid-json");
        return false;
    }

    const QJsonObject root = doc.object();
    if (!root.contains(QStringLiteral("results"))) {
        return true; // Open-Meteo omits "results" when no match exists
    }
    const QJsonValue resultsVal = root.value(QStringLiteral("results"));
    if (!resultsVal.isArray()) {
        if (outError)
            *outError = QStringLiteral("invalid-schema");
        return false;
    }

    const QJsonArray arr = resultsVal.toArray();
    for (const QJsonValue &entryVal : arr) {
        if (!entryVal.isObject())
            continue;
        const QJsonObject obj = entryVal.toObject();
        const QString name = sanitizeLabel(obj.value(QStringLiteral("name")).toString(), 80);
        const QString admin1 = sanitizeLabel(obj.value(QStringLiteral("admin1")).toString(), 80);
        const QString country = sanitizeLabel(obj.value(QStringLiteral("country")).toString(), 64);
        const double lat = obj.value(QStringLiteral("latitude")).toDouble(qQNaN());
        const double lon = obj.value(QStringLiteral("longitude")).toDouble(qQNaN());
        if (name.isEmpty() || !validCoordinates(lat, lon))
            continue;

        QVariantMap item;
        item.insert(QStringLiteral("name"), name);
        item.insert(QStringLiteral("admin1"), admin1);
        item.insert(QStringLiteral("country"), country);
        item.insert(QStringLiteral("displayName"), formatDisplayName(name, admin1, country));
        item.insert(QStringLiteral("latitude"), lat);
        item.insert(QStringLiteral("longitude"), lon);
        outResults->append(item);
        if (outResults->size() >= kMaxSearchResults)
            break;
    }
    return true;
}

bool parseForecastResponse(const QByteArray &payload, bool celsius, QVariantMap *outForecast, QString *outError)
{
    if (!outForecast)
        return false;
    outForecast->clear();
    if (payload.isEmpty() || payload.size() > kMaxResponseBytes) {
        if (outError)
            *outError = QStringLiteral("invalid-size");
        return false;
    }

    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(payload, &parseError);
    if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
        if (outError)
            *outError = QStringLiteral("invalid-json");
        return false;
    }

    const QJsonObject root = doc.object();
    const QJsonObject current = root.value(QStringLiteral("current")).toObject();
    if (current.isEmpty()) {
        if (outError)
            *outError = QStringLiteral("missing-current");
        return false;
    }

    const double temp = current.value(QStringLiteral("temperature_2m")).toDouble(qQNaN());
    if (!finiteInRange(temp, -100.0, 150.0)) {
        if (outError)
            *outError = QStringLiteral("invalid-temperature");
        return false;
    }
    const int code = current.value(QStringLiteral("weather_code")).toInt(-1);
    const bool isDay = current.value(QStringLiteral("is_day")).toInt(1) != 0;
    const ConditionPresentation currentCond = mapWmoCode(code, isDay);

    const QJsonObject dailyObj = root.value(QStringLiteral("daily")).toObject();
    const QJsonArray timeArr = dailyObj.value(QStringLiteral("time")).toArray();
    const QJsonArray codeArr = dailyObj.value(QStringLiteral("weather_code")).toArray();
    const QJsonArray maxArr = dailyObj.value(QStringLiteral("temperature_2m_max")).toArray();
    const QJsonArray minArr = dailyObj.value(QStringLiteral("temperature_2m_min")).toArray();

    int todayHigh = qRound(temp);
    int todayLow = qRound(temp);
    QVariantList nextDays;

    const int dayCount = qMin(kMaxForecastDays,
        qMin(timeArr.size(), qMin(codeArr.size(), qMin(maxArr.size(), minArr.size()))));
    for (int i = 0; i < dayCount; ++i) {
        const double dMax = maxArr.at(i).toDouble(qQNaN());
        const double dMin = minArr.at(i).toDouble(qQNaN());
        if (!finiteInRange(dMax, -100.0, 150.0) || !finiteInRange(dMin, -100.0, 150.0))
            continue;
        if (i == 0) {
            todayHigh = qRound(dMax);
            todayLow = qRound(dMin);
            continue;
        }
        const QString dateStr = sanitizeLabel(timeArr.at(i).toString(), 16);
        const QDate parsedDate = QDate::fromString(dateStr, Qt::ISODate);
        const int dCode = codeArr.at(i).toInt(-1);
        const ConditionPresentation dCond = mapWmoCode(dCode, true);
        QVariantMap dayMap;
        dayMap.insert(QStringLiteral("dateIso"), parsedDate.isValid() ? dateStr : QString());
        dayMap.insert(QStringLiteral("dayOfWeek"), parsedDate.isValid() ? parsedDate.dayOfWeek() : 0);
        dayMap.insert(QStringLiteral("conditionCode"), dCode);
        dayMap.insert(QStringLiteral("conditionKey"), dCond.key);
        dayMap.insert(QStringLiteral("iconName"), dCond.iconName);
        dayMap.insert(QStringLiteral("highTemp"), qRound(dMax));
        dayMap.insert(QStringLiteral("lowTemp"), qRound(dMin));
        nextDays.append(dayMap);
        if (nextDays.size() >= 3)
            break;
    }

    outForecast->insert(QStringLiteral("valid"), true);
    outForecast->insert(QStringLiteral("temperature"), qRound(temp));
    outForecast->insert(QStringLiteral("conditionCode"), code);
    outForecast->insert(QStringLiteral("conditionKey"), currentCond.key);
    outForecast->insert(QStringLiteral("iconName"), currentCond.iconName);
    outForecast->insert(QStringLiteral("isDay"), isDay);
    outForecast->insert(QStringLiteral("highTemp"), todayHigh);
    outForecast->insert(QStringLiteral("lowTemp"), todayLow);
    outForecast->insert(QStringLiteral("unitSymbol"), celsius ? QStringLiteral("°C") : QStringLiteral("°F"));
    outForecast->insert(QStringLiteral("daily"), nextDays);
    return true;
}

} // namespace PunchiWeatherParser
