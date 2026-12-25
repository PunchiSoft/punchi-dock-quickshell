// SPDX-License-Identifier: GPL-3.0-or-later
#include "holidayprovider.h"

#include <KHolidays/Holiday>
#include <KHolidays/HolidayRegion>
#include <QCollator>
#include <QDate>
#include <QLocale>
#include <QSet>
#include <QTimeZone>
#include <algorithm>

namespace {
constexpr int kMaxRegionLength = 32;
constexpr int kMaxCountryLength = 96;
constexpr int kMaxRangeDays = 370;

QString normalizeLookup(const QString &value)
{
    return value.trimmed().toCaseFolded();
}
}

HolidayProvider::HolidayProvider(QObject *parent)
    : QObject(parent)
{
    refreshEffectiveRegion();
}

HolidayProvider::~HolidayProvider() = default;

QString HolidayProvider::sanitizeText(const QString &raw, int maxLength)
{
    if (raw.size() > maxLength) return QString();
    for (const QChar ch : raw) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f) return QString();
    }
    return raw.trimmed();
}

bool HolidayProvider::isValidRegionSetting(const QString &value)
{
    const QString cleaned = sanitizeText(value, kMaxRegionLength);
    if (cleaned.isEmpty()) return false;
    if (cleaned == QLatin1String("auto")) return true;
    if (cleaned.contains(QLatin1Char('/')) || cleaned.contains(QLatin1Char('\\'))
            || cleaned.contains(QStringLiteral(".."))) {
        return false;
    }
    return true;
}

void HolidayProvider::setRegionSetting(const QString &regionSetting)
{
    const QString next = isValidRegionSetting(regionSetting)
        ? regionSetting.trimmed()
        : QStringLiteral("auto");
    if (m_regionSetting == next) return;
    m_regionSetting = next;
    emit regionSettingChanged();
    refreshEffectiveRegion();
}

void HolidayProvider::setWeatherCountry(const QString &weatherCountry)
{
    const QString next = sanitizeText(weatherCountry, kMaxCountryLength);
    if (m_weatherCountry == next) return;
    m_weatherCountry = next;
    emit weatherCountryChanged();
    if (m_regionSetting == QLatin1String("auto")) {
        refreshEffectiveRegion();
    }
}

void HolidayProvider::ensureCatalog() const
{
    if (m_catalogLoaded) return;
    m_catalogLoaded = true;

    QHash<QString, int> nameCounts;
    const QStringList codes = KHolidays::HolidayRegion::regionCodes();
    m_catalog.reserve(codes.size());
    for (const QString &code : codes) {
        if (!isValidRegionSetting(code) || code == QLatin1String("auto")) continue;
        KHolidays::HolidayRegion region(code);
        if (!region.isValid()) continue;
        const QString name = region.name().trimmed();
        if (name.isEmpty()) continue;
        const QString country = region.countryCode().trimmed().toUpper();
        const int dash = country.indexOf(QLatin1Char('-'));
        RegionEntry entry;
        entry.code = code;
        entry.name = name;
        entry.countryCode = country;
        entry.baseCountryCode = dash > 0 ? country.left(dash) : country;
        entry.languageCode = region.languageCode().trimmed().toLower();
        nameCounts[name.toCaseFolded()] += 1;
        m_catalog.append(entry);
    }

    for (RegionEntry &entry : m_catalog) {
        if (nameCounts.value(entry.name.toCaseFolded()) > 1 && !entry.languageCode.isEmpty()) {
            entry.displayName = QStringLiteral("%1 (%2)").arg(entry.name, entry.languageCode);
        } else {
            entry.displayName = entry.name;
        }
    }

    QCollator collator;
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(m_catalog.begin(), m_catalog.end(),
        [&collator](const RegionEntry &a, const RegionEntry &b) {
            const int cmp = collator.compare(a.displayName, b.displayName);
            return cmp != 0 ? cmp < 0 : a.code < b.code;
        });

    m_codeIndex.clear();
    m_availableRegions.clear();
    m_availableRegions.reserve(m_catalog.size());
    for (int i = 0; i < m_catalog.size(); ++i) {
        const RegionEntry &entry = m_catalog.at(i);
        m_codeIndex.insert(entry.code, i);
        QVariantMap item;
        item.insert(QStringLiteral("code"), entry.code);
        item.insert(QStringLiteral("name"), entry.displayName);
        item.insert(QStringLiteral("countryCode"), entry.countryCode);
        m_availableRegions.append(item);
    }
}

const HolidayProvider::RegionEntry *HolidayProvider::findEntry(const QString &code) const
{
    ensureCatalog();
    const auto it = m_codeIndex.constFind(code);
    if (it == m_codeIndex.constEnd()) return nullptr;
    return &m_catalog.at(it.value());
}

int HolidayProvider::scoreCandidate(const RegionEntry &entry, const QString &uiLanguage) const
{
    int score = 0;
    // Prefer whole-country files over regional subdivisions on auto match.
    if (entry.countryCode == entry.baseCountryCode) score += 100;
    const QString uiPrefix = uiLanguage.left(2).toLower();
    if (!uiLanguage.isEmpty() && entry.languageCode == uiLanguage.toLower()) score += 40;
    else if (!uiPrefix.isEmpty() && entry.languageCode.startsWith(uiPrefix)) score += 25;
    if (entry.languageCode == QLatin1String("en")) score += 5;
    return score;
}

QString HolidayProvider::matchCountryCode(const QString &countryCode, const QString &uiLanguage) const
{
    ensureCatalog();
    const QString target = countryCode.trimmed().toUpper();
    if (target.isEmpty() || target == QLatin1String("XX")) return QString();

    int bestScore = -1;
    QString bestCode;
    for (const RegionEntry &entry : m_catalog) {
        if (entry.countryCode != target && entry.baseCountryCode != target) continue;
        const int score = scoreCandidate(entry, uiLanguage);
        if (score > bestScore || (score == bestScore && entry.code < bestCode)) {
            bestScore = score;
            bestCode = entry.code;
        }
    }
    return bestCode;
}

QString HolidayProvider::matchCountryName(const QString &countryName, const QString &uiLanguage) const
{
    ensureCatalog();
    const QString target = normalizeLookup(countryName);
    if (target.isEmpty()) return QString();

    if (target.size() == 2) {
        const QString byCode = matchCountryCode(target.toUpper(), uiLanguage);
        if (!byCode.isEmpty()) return byCode;
    }

    const QLocale englishLocale(QLocale::English);
    const QLocale systemLocale = QLocale::system();

    int bestScore = -1;
    QString bestCode;
    for (const RegionEntry &entry : m_catalog) {
        bool matches = normalizeLookup(entry.name) == target;
        if (!matches && entry.baseCountryCode.size() == 2) {
            const QLocale::Territory territory = QLocale::codeToTerritory(entry.baseCountryCode);
            if (territory != QLocale::AnyTerritory) {
                const QString enName = normalizeLookup(englishLocale.territoryToString(territory));
                const QString sysName = normalizeLookup(systemLocale.territoryToString(territory));
                const QString staticName = normalizeLookup(QLocale::territoryToString(territory));
                matches = (target == enName || target == sysName || target == staticName);
            }
        }
        if (!matches) continue;
        const int score = scoreCandidate(entry, uiLanguage);
        if (score > bestScore || (score == bestScore && entry.code < bestCode)) {
            bestScore = score;
            bestCode = entry.code;
        }
    }
    return bestCode;
}

QString HolidayProvider::resolveAutoRegion(const QString &uiLanguage) const
{
    if (!m_weatherCountry.isEmpty()) {
        const QString fromWeather = matchCountryName(m_weatherCountry, uiLanguage);
        if (!fromWeather.isEmpty()) return fromWeather;
    }

    const QLocale::Territory tzTerritory = QTimeZone::systemTimeZone().territory();
    if (tzTerritory != QLocale::AnyTerritory) {
        const QString isoCode = QLocale::territoryToCode(tzTerritory);
        const QString fromTimezone = matchCountryCode(isoCode, uiLanguage);
        if (!fromTimezone.isEmpty()) return fromTimezone;
    }

    const QString fallback = KHolidays::HolidayRegion::defaultRegionCode();
    return findEntry(fallback) ? fallback : QString();
}

void HolidayProvider::refreshEffectiveRegion()
{
    ensureCatalog();
    QString nextCode;
    if (m_regionSetting == QLatin1String("auto")) {
        const QString uiLang = QLocale().name().replace(QLatin1Char('-'), QLatin1Char('_'));
        nextCode = resolveAutoRegion(uiLang);
    } else if (const RegionEntry *explicitEntry = findEntry(m_regionSetting)) {
        nextCode = explicitEntry->code;
    }

    const RegionEntry *resolved = findEntry(nextCode);
    const QString nextName = resolved ? resolved->displayName : QString();
    if (m_effectiveRegionCode == nextCode && m_effectiveRegionName == nextName) return;

    m_effectiveRegionCode = nextCode;
    m_effectiveRegionName = nextName;
    emit effectiveRegionChanged();
}

QString HolidayProvider::effectiveRegionCode() const
{
    return m_effectiveRegionCode;
}

QString HolidayProvider::effectiveRegionName() const
{
    return m_effectiveRegionName;
}

QVariantList HolidayProvider::availableRegions() const
{
    ensureCatalog();
    return m_availableRegions;
}

void HolidayProvider::ensureActiveRegion(const QString &code) const
{
    if (m_activeRegionCode == code && m_activeRegion) return;
    m_activeRegionCode = code;
    if (code.isEmpty()) {
        m_activeRegion.reset();
        return;
    }
    m_activeRegion = std::make_unique<KHolidays::HolidayRegion>(code);
    if (!m_activeRegion->isValid()) {
        m_activeRegion.reset();
    }
}

QVariantMap HolidayProvider::holidaysForRange(const QString &startIso, const QString &endIso) const
{
    QVariantMap result;
    const QDate start = QDate::fromString(startIso, Qt::ISODate);
    const QDate end = QDate::fromString(endIso, Qt::ISODate);
    if (!start.isValid() || !end.isValid() || start > end) return result;
    if (start.daysTo(end) > kMaxRangeDays) return result;

    const QString code = effectiveRegionCode();
    if (code.isEmpty()) return result;
    ensureActiveRegion(code);
    if (!m_activeRegion || !m_activeRegion->isValid()) return result;

    const KHolidays::Holiday::List holidays = m_activeRegion->rawHolidays(start, end);
    QHash<QString, QStringList> grouped;
    for (const KHolidays::Holiday &holiday : holidays) {
        if (holiday.dayType() != KHolidays::Holiday::NonWorkday) continue;
        const QString title = holiday.name().trimmed();
        if (title.isEmpty()) continue;
        const QDate from = std::max(start, holiday.observedStartDate());
        const QDate to = std::min(end, holiday.observedEndDate());
        if (!from.isValid() || !to.isValid() || from > to) continue;
        for (QDate d = from; d <= to; d = d.addDays(1)) {
            const QString key = d.toString(Qt::ISODate);
            QStringList &names = grouped[key];
            if (!names.contains(title)) names.append(title);
        }
    }

    for (auto it = grouped.constBegin(); it != grouped.constEnd(); ++it) {
        result.insert(it.key(), it.value());
    }
    return result;
}
