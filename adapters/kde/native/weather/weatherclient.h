// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QPointer>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;
class QNetworkReply;

// Bounded Open-Meteo HTTPS client. Performs requests only when explicitly asked
// via searchLocations() or fetchForecast(), aborts stale requests cleanly, caps
// payload sizes and transfer durations, and validates all coordinates/JSON.
class WeatherClient : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool defaultCelsius READ defaultCelsius CONSTANT)
    Q_PROPERTY(bool searching READ searching NOTIFY searchStateChanged)
    Q_PROPERTY(QVariantList searchResults READ searchResults NOTIFY searchStateChanged)
    Q_PROPERTY(QString searchError READ searchError NOTIFY searchStateChanged)
    Q_PROPERTY(bool loadingForecast READ loadingForecast NOTIFY forecastStateChanged)
    Q_PROPERTY(QVariantMap forecast READ forecast NOTIFY forecastStateChanged)
    Q_PROPERTY(QString forecastError READ forecastError NOTIFY forecastStateChanged)
    Q_PROPERTY(qint64 lastFetchedMs READ lastFetchedMs NOTIFY forecastStateChanged)

public:
    explicit WeatherClient(QObject *parent = nullptr);
    ~WeatherClient() override;

    bool active() const { return m_active; }
    void setActive(bool active);

    bool defaultCelsius() const;
    bool searching() const { return m_searching; }
    QVariantList searchResults() const { return m_searchResults; }
    QString searchError() const { return m_searchError; }
    bool loadingForecast() const { return m_loadingForecast; }
    QVariantMap forecast() const { return m_forecast; }
    QString forecastError() const { return m_forecastError; }
    qint64 lastFetchedMs() const { return m_lastFetchedMs; }

    Q_INVOKABLE void searchLocations(const QString &query);
    Q_INVOKABLE void clearSearch();
    Q_INVOKABLE void fetchForecast(double latitude, double longitude, bool celsius);
    Q_INVOKABLE void clearForecast();

signals:
    void activeChanged();
    void searchStateChanged();
    void forecastStateChanged();

private:
    void abortSearchReply();
    void abortForecastReply();
    QNetworkAccessManager *ensureNetworkManager();

    bool m_active = false;
    bool m_searching = false;
    QVariantList m_searchResults;
    QString m_searchError;
    bool m_loadingForecast = false;
    QVariantMap m_forecast;
    QString m_forecastError;
    qint64 m_lastFetchedMs = 0;

    quint64 m_searchGeneration = 0;
    quint64 m_forecastGeneration = 0;
    QPointer<QNetworkReply> m_searchReply;
    QPointer<QNetworkReply> m_forecastReply;
    QNetworkAccessManager *m_nam = nullptr;
};
