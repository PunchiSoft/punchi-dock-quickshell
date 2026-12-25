// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QHash>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>
#include <QtQml/qqmlregistration.h>
#include <memory>

namespace KHolidays {
class HolidayRegion;
}

// Offline public-holiday provider backed by KF6::Holidays. Caches region
// metadata lazily and resolves "auto" using weatherCountry -> system timezone
// territory -> KHolidays::HolidayRegion::defaultRegionCode().
class HolidayProvider : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString regionSetting READ regionSetting WRITE setRegionSetting NOTIFY regionSettingChanged)
    Q_PROPERTY(QString weatherCountry READ weatherCountry WRITE setWeatherCountry NOTIFY weatherCountryChanged)
    Q_PROPERTY(QString effectiveRegionCode READ effectiveRegionCode NOTIFY effectiveRegionChanged)
    Q_PROPERTY(QString effectiveRegionName READ effectiveRegionName NOTIFY effectiveRegionChanged)
    Q_PROPERTY(QVariantList availableRegions READ availableRegions CONSTANT)
public:
    explicit HolidayProvider(QObject *parent = nullptr);
    ~HolidayProvider() override;

    QString regionSetting() const { return m_regionSetting; }
    void setRegionSetting(const QString &regionSetting);
    QString weatherCountry() const { return m_weatherCountry; }
    void setWeatherCountry(const QString &weatherCountry);
    QString effectiveRegionCode() const;
    QString effectiveRegionName() const;
    QVariantList availableRegions() const;

    // Dates use strict "YYYY-MM-DD" ISO format to avoid JS Date timezone shifts.
    Q_INVOKABLE QVariantMap holidaysForRange(const QString &startIso, const QString &endIso) const;

    static bool isValidRegionSetting(const QString &value);

signals:
    void regionSettingChanged();
    void weatherCountryChanged();
    void effectiveRegionChanged();

private:
    struct RegionEntry {
        QString code;
        QString name;
        QString displayName;
        QString countryCode;
        QString baseCountryCode;
        QString languageCode;
    };

    void ensureCatalog() const;
    void refreshEffectiveRegion();
    QString resolveAutoRegion(const QString &uiLanguage) const;
    QString matchCountryCode(const QString &countryCode, const QString &uiLanguage) const;
    QString matchCountryName(const QString &countryName, const QString &uiLanguage) const;
    int scoreCandidate(const RegionEntry &entry, const QString &uiLanguage) const;
    const RegionEntry *findEntry(const QString &code) const;
    void ensureActiveRegion(const QString &code) const;

    static QString sanitizeText(const QString &raw, int maxLength);

    QString m_regionSetting = QStringLiteral("auto");
    QString m_weatherCountry;
    QString m_effectiveRegionCode;
    QString m_effectiveRegionName;

    mutable bool m_catalogLoaded = false;
    mutable QVector<RegionEntry> m_catalog;
    mutable QHash<QString, int> m_codeIndex;
    mutable QVariantList m_availableRegions;
    mutable QString m_activeRegionCode;
    mutable std::unique_ptr<KHolidays::HolidayRegion> m_activeRegion;
};
