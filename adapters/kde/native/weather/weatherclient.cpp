// SPDX-License-Identifier: GPL-3.0-or-later
#include "weatherclient.h"
#include "weatherparser.h"

#include <QDateTime>
#include <QLocale>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>
#include <QUrlQuery>

namespace {
inline constexpr int kTransferTimeoutMs = 10000;

void configureRequest(QNetworkRequest &request)
{
    request.setTransferTimeout(kTransferTimeoutMs);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("punchi-dock-quickshell/0.2"));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
}
} // namespace

WeatherClient::WeatherClient(QObject *parent)
    : QObject(parent)
{
}

WeatherClient::~WeatherClient()
{
    abortSearchReply();
    abortForecastReply();
}

bool WeatherClient::defaultCelsius() const
{
    return QLocale::system().measurementSystem() != QLocale::ImperialUSSystem;
}

void WeatherClient::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    if (!m_active) {
        abortSearchReply();
        abortForecastReply();
        m_searching = false;
        m_loadingForecast = false;
        emit searchStateChanged();
        emit forecastStateChanged();
    }
    emit activeChanged();
}

QNetworkAccessManager *WeatherClient::ensureNetworkManager()
{
    if (!m_nam)
        m_nam = new QNetworkAccessManager(this);
    return m_nam;
}

void WeatherClient::abortSearchReply()
{
    ++m_searchGeneration;
    if (m_searchReply) {
        QNetworkReply *reply = m_searchReply.data();
        m_searchReply.clear();
        reply->disconnect(this);
        reply->abort();
        reply->deleteLater();
    }
}

void WeatherClient::abortForecastReply()
{
    ++m_forecastGeneration;
    if (m_forecastReply) {
        QNetworkReply *reply = m_forecastReply.data();
        m_forecastReply.clear();
        reply->disconnect(this);
        reply->abort();
        reply->deleteLater();
    }
}

void WeatherClient::clearSearch()
{
    abortSearchReply();
    m_searching = false;
    m_searchResults.clear();
    m_searchError.clear();
    emit searchStateChanged();
}

void WeatherClient::clearForecast()
{
    abortForecastReply();
    m_loadingForecast = false;
    m_forecast.clear();
    m_forecastError.clear();
    m_lastFetchedMs = 0;
    emit forecastStateChanged();
}

void WeatherClient::searchLocations(const QString &query)
{
    if (!m_active)
        return;
    const QString cleaned = PunchiWeatherParser::sanitizeLabel(query, 80);
    if (cleaned.size() < 2) {
        clearSearch();
        return;
    }

    abortSearchReply();
    const quint64 generation = m_searchGeneration;
    m_searching = true;
    m_searchError.clear();
    emit searchStateChanged();

    QUrl url(QStringLiteral("https://geocoding-api.open-meteo.com/v1/search"));
    QUrlQuery urlQuery;
    urlQuery.addQueryItem(QStringLiteral("name"), cleaned);
    urlQuery.addQueryItem(QStringLiteral("count"), QString::number(PunchiWeatherParser::kMaxSearchResults));
    urlQuery.addQueryItem(QStringLiteral("language"),
        PunchiWeatherParser::sanitizeLanguageCode(QLocale::system().bcp47Name()));
    urlQuery.addQueryItem(QStringLiteral("format"), QStringLiteral("json"));
    url.setQuery(urlQuery);

    QNetworkRequest request(url);
    configureRequest(request);
    QNetworkReply *reply = ensureNetworkManager()->get(request);
    m_searchReply = reply;

    connect(reply, &QNetworkReply::readyRead, this, [this, reply, generation]() {
        if (generation != m_searchGeneration || reply != m_searchReply.data())
            return;
        if (reply->bytesAvailable() > PunchiWeatherParser::kMaxResponseBytes) {
            reply->abort();
        }
    });

    connect(reply, &QNetworkReply::finished, this, [this, reply, generation]() {
        reply->deleteLater();
        if (generation != m_searchGeneration || reply != m_searchReply.data())
            return;
        m_searchReply.clear();
        m_searching = false;

        if (reply->error() != QNetworkReply::NoError) {
            m_searchResults.clear();
            m_searchError = QStringLiteral("network-error");
            emit searchStateChanged();
            return;
        }

        const QByteArray payload = reply->read(PunchiWeatherParser::kMaxResponseBytes + 1);
        QVariantList parsed;
        QString parseErr;
        if (!PunchiWeatherParser::parseGeocodingResponse(payload, &parsed, &parseErr)) {
            m_searchResults.clear();
            m_searchError = parseErr;
            emit searchStateChanged();
            return;
        }

        m_searchResults = parsed;
        m_searchError.clear();
        emit searchStateChanged();
    });
}

void WeatherClient::fetchForecast(double latitude, double longitude, bool celsius)
{
    if (!m_active || !PunchiWeatherParser::validCoordinates(latitude, longitude))
        return;

    abortForecastReply();
    const quint64 generation = m_forecastGeneration;
    m_loadingForecast = true;
    m_forecastError.clear();
    emit forecastStateChanged();

    QUrl url(QStringLiteral("https://api.open-meteo.com/v1/forecast"));
    QUrlQuery urlQuery;
    urlQuery.addQueryItem(QStringLiteral("latitude"), QString::number(latitude, 'f', 4));
    urlQuery.addQueryItem(QStringLiteral("longitude"), QString::number(longitude, 'f', 4));
    urlQuery.addQueryItem(QStringLiteral("current"), QStringLiteral("temperature_2m,weather_code,is_day"));
    urlQuery.addQueryItem(QStringLiteral("daily"), QStringLiteral("weather_code,temperature_2m_max,temperature_2m_min"));
    urlQuery.addQueryItem(QStringLiteral("forecast_days"), QString::number(PunchiWeatherParser::kMaxForecastDays));
    urlQuery.addQueryItem(QStringLiteral("timezone"), QStringLiteral("auto"));
    urlQuery.addQueryItem(QStringLiteral("temperature_unit"),
        celsius ? QStringLiteral("celsius") : QStringLiteral("fahrenheit"));
    url.setQuery(urlQuery);

    QNetworkRequest request(url);
    configureRequest(request);
    QNetworkReply *reply = ensureNetworkManager()->get(request);
    m_forecastReply = reply;

    connect(reply, &QNetworkReply::readyRead, this, [this, reply, generation]() {
        if (generation != m_forecastGeneration || reply != m_forecastReply.data())
            return;
        if (reply->bytesAvailable() > PunchiWeatherParser::kMaxResponseBytes) {
            reply->abort();
        }
    });

    const QString fetchKey = QStringLiteral("%1,%2:%3")
        .arg(QString::number(latitude, 'f', 4),
             QString::number(longitude, 'f', 4),
             celsius ? QStringLiteral("c") : QStringLiteral("f"));

    connect(reply, &QNetworkReply::finished, this, [this, reply, generation, celsius, fetchKey]() {
        reply->deleteLater();
        if (generation != m_forecastGeneration || reply != m_forecastReply.data())
            return;
        m_forecastReply.clear();
        m_loadingForecast = false;

        if (reply->error() != QNetworkReply::NoError) {
            m_forecastError = QStringLiteral("network-error");
            emit forecastStateChanged();
            return;
        }

        const QByteArray payload = reply->read(PunchiWeatherParser::kMaxResponseBytes + 1);
        QVariantMap parsed;
        QString parseErr;
        if (!PunchiWeatherParser::parseForecastResponse(payload, celsius, &parsed, &parseErr)) {
            m_forecastError = parseErr;
            emit forecastStateChanged();
            return;
        }

        parsed.insert(QStringLiteral("fetchKey"), fetchKey);
        m_forecast = parsed;
        m_forecastError.clear();
        m_lastFetchedMs = QDateTime::currentMSecsSinceEpoch();
        emit forecastStateChanged();
    });
}
