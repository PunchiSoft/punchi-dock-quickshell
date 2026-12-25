// SPDX-License-Identifier: GPL-3.0-or-later
#include "translationcontroller.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QLocale>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QUrl>
#include <QVariantMap>

namespace {

constexpr int kMaximumCatalogs = 64;
constexpr qint64 kMaximumCatalogBytes = 4 * 1024 * 1024; // 4 MiB

const QRegularExpression &languageCodePattern()
{
    static const QRegularExpression pattern(QStringLiteral("^[a-z]{2,3}(?:_[A-Z]{2})?$"));
    return pattern;
}

const QRegularExpression &catalogFilenamePattern()
{
    static const QRegularExpression pattern(QStringLiteral("^punchi_([a-z]{2,3}(?:_[A-Z]{2})?)\\.qm$"));
    return pattern;
}

QString toLocalDirectoryPath(const QString &raw)
{
    const QString trimmed = raw.trimmed();
    if (trimmed.isEmpty())
        return {};
    if (trimmed.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
        const QUrl url(trimmed);
        if (!url.isLocalFile())
            return {};
        return url.toLocalFile();
    }
    return trimmed;
}

QString canonicalDirectory(const QString &raw)
{
    const QString local = toLocalDirectoryPath(raw);
    if (local.isEmpty() || !QDir::isAbsolutePath(local))
        return {};
    const QFileInfo info(local);
    if (!info.exists() || !info.isDir())
        return {};
    return info.canonicalFilePath();
}

bool isSafeCatalogFile(const QString &canonicalDir, const QString &filePath)
{
    if (canonicalDir.isEmpty())
        return false;
    const QFileInfo info(filePath);
    if (!info.exists() || !info.isFile())
        return false;
    if (info.size() <= 0 || info.size() > kMaximumCatalogBytes)
        return false;
    const QString canonicalFile = info.canonicalFilePath();
    const QString prefix = canonicalDir.endsWith(QLatin1Char('/'))
        ? canonicalDir
        : canonicalDir + QLatin1Char('/');
    return canonicalFile.startsWith(prefix);
}

QString capitalizeLabel(const QString &text)
{
    if (text.isEmpty())
        return text;
    return text.left(1).toUpper() + text.mid(1);
}

QStringList candidateCodesForLocaleTag(const QString &rawTag)
{
    const QString normalized = TranslationController::normalizeLocaleTag(rawTag);
    if (normalized.isEmpty())
        return {};

    const QStringList parts = normalized.split(QLatin1Char('_'), Qt::SkipEmptyParts);
    if (parts.isEmpty())
        return {};

    const QString lang = parts.first().toLower();
    if (!QRegularExpression(QStringLiteral("^[a-z]{2,3}$")).match(lang).hasMatch())
        return {};

    QStringList candidates;
    // Check an exact regional catalog first if one exists (e.g. pt_BR),
    // otherwise fall straight back to the universal base language (e.g. es for
    // es_CL, es_AR, es_MX, es_ES, es_419, es-Latn-CL).
    if (parts.size() >= 2) {
        const QString last = parts.last().toUpper();
        if (last.size() == 2
            && last[0].isLetter() && last[0].unicode() < 128
            && last[1].isLetter() && last[1].unicode() < 128) {
            const QString regional = lang + QLatin1Char('_') + last;
            if (TranslationController::validLanguageCode(regional))
                candidates.append(regional);
        }
    }
    candidates.append(lang);
    return candidates;
}

} // namespace

TranslationController::TranslationController(QObject *parent)
    : QObject(parent)
{
}

TranslationController::~TranslationController()
{
    if (m_translator && QCoreApplication::instance()) {
        QCoreApplication::removeTranslator(m_translator.get());
    }
}

QString TranslationController::translationsDir() const
{
    return m_translationsDir;
}

void TranslationController::setTranslationsDir(const QString &dir)
{
    if (m_translationsDir == dir)
        return;
    m_translationsDir = dir;
    emit translationsDirChanged();
    refresh();
}

QString TranslationController::languageMode() const
{
    return m_languageMode;
}

void TranslationController::setLanguageMode(const QString &mode)
{
    const QString trimmed = mode.trimmed();
    QString normalized = QStringLiteral("auto");
    if (trimmed == QStringLiteral("auto") || trimmed == QStringLiteral("en")) {
        normalized = trimmed;
    } else if (validLanguageCode(trimmed)) {
        normalized = trimmed;
    }
    if (m_languageMode == normalized)
        return;
    m_languageMode = normalized;
    emit languageModeChanged();
    applyTranslation();
}

QString TranslationController::activeLanguage() const
{
    return m_activeLanguage;
}

QVariantList TranslationController::availableLanguages() const
{
    return m_availableLanguages;
}

QString TranslationController::systemLocaleOverride() const
{
    return m_systemLocaleOverride;
}

void TranslationController::setSystemLocaleOverride(const QString &locale)
{
    const QString trimmed = locale.trimmed();
    if (m_systemLocaleOverride == trimmed)
        return;
    m_systemLocaleOverride = trimmed;
    emit systemLocaleOverrideChanged();
    applyTranslation();
}

bool TranslationController::validLanguageCode(const QString &code)
{
    return code.size() >= 2 && code.size() <= 6 && languageCodePattern().match(code).hasMatch();
}

QString TranslationController::normalizeLocaleTag(const QString &tag)
{
    QString clean = tag.trimmed();
    if (clean.isEmpty())
        return {};
    const int dot = clean.indexOf(QLatin1Char('.'));
    if (dot >= 0)
        clean.truncate(dot);
    const int at = clean.indexOf(QLatin1Char('@'));
    if (at >= 0)
        clean.truncate(at);
    clean.replace(QLatin1Char('-'), QLatin1Char('_'));
    return clean;
}

QString TranslationController::catalogPathForCode(const QString &dir, const QString &code)
{
    if (!validLanguageCode(code))
        return {};
    const QString canonicalDir = canonicalDirectory(dir);
    if (canonicalDir.isEmpty())
        return {};
    const QString candidate = QDir(canonicalDir).filePath(
        QStringLiteral("punchi_%1.qm").arg(code));
    if (!isSafeCatalogFile(canonicalDir, candidate))
        return {};
    return QFileInfo(candidate).canonicalFilePath();
}

QString TranslationController::resolveCatalog(const QString &dir,
                                              const QString &mode,
                                              const QStringList &uiLanguages)
{
    const QString trimmed = mode.trimmed();
    if (trimmed == QStringLiteral("en"))
        return QStringLiteral("en");

    if (!trimmed.isEmpty() && trimmed != QStringLiteral("auto")) {
        if (validLanguageCode(trimmed) && !catalogPathForCode(dir, trimmed).isEmpty())
            return trimmed;
        return QStringLiteral("en");
    }

    const QString canonicalDir = canonicalDirectory(dir);
    if (canonicalDir.isEmpty())
        return QStringLiteral("en");

    for (const QString &tag : uiLanguages) {
        const QStringList candidates = candidateCodesForLocaleTag(tag);
        if (candidates.isEmpty())
            continue;
        for (const QString &candidate : candidates) {
            if (!catalogPathForCode(canonicalDir, candidate).isEmpty())
                return candidate;
            // English is the built-in source language; stop before falling down
            // to a lower-priority secondary language.
            if (candidate == QStringLiteral("en"))
                return QStringLiteral("en");
        }
    }
    return QStringLiteral("en");
}

QString TranslationController::normalizedDir() const
{
    return canonicalDirectory(m_translationsDir);
}

QStringList TranslationController::effectiveUiLanguages() const
{
    if (!m_systemLocaleOverride.isEmpty()) {
        return m_systemLocaleOverride.split(QLatin1Char(','), Qt::SkipEmptyParts);
    }
    QStringList langs = QLocale::system().uiLanguages();
    if (langs.isEmpty())
        langs.append(QLocale::system().name());
    return langs;
}

QString TranslationController::displayNameForCode(const QString &code)
{
    if (code == QStringLiteral("es"))
        return QStringLiteral("Español (Latam)");
    const QLocale locale(code);
    QString native = locale.nativeLanguageName();
    if (native.isEmpty() || native == QStringLiteral("C"))
        return code;
    native = capitalizeLabel(native);
    if (code.contains(QLatin1Char('_'))) {
        const QString territory = locale.nativeTerritoryName();
        if (!territory.isEmpty())
            return QStringLiteral("%1 (%2)").arg(native, territory);
    }
    return native;
}

void TranslationController::discoverLanguages()
{
    QVariantList discovered;
    const QString canonicalDir = normalizedDir();
    if (!canonicalDir.isEmpty()) {
        QDir dir(canonicalDir);
        const QStringList entries = dir.entryList(
            QStringList{QStringLiteral("punchi_*.qm")},
            QDir::Files | QDir::Readable,
            QDir::Name);
        int count = 0;
        for (const QString &filename : entries) {
            if (count >= kMaximumCatalogs)
                break;
            const QRegularExpressionMatch match = catalogFilenamePattern().match(filename);
            if (!match.hasMatch())
                continue;
            const QString code = match.captured(1);
            if (code == QStringLiteral("en"))
                continue;
            const QString fullPath = dir.filePath(filename);
            if (!isSafeCatalogFile(canonicalDir, fullPath))
                continue;
            QVariantMap item;
            item.insert(QStringLiteral("code"), code);
            item.insert(QStringLiteral("label"), displayNameForCode(code));
            discovered.append(item);
            ++count;
        }
    }

    if (m_availableLanguages != discovered) {
        m_availableLanguages = discovered;
        emit availableLanguagesChanged();
    }
}

void TranslationController::applyTranslation()
{
    const QString resolved = resolveCatalog(
        m_translationsDir, m_languageMode, effectiveUiLanguages());

    QString nextActive = QStringLiteral("en");
    std::unique_ptr<QTranslator> nextTranslator;

    if (resolved != QStringLiteral("en")) {
        const QString path = catalogPathForCode(m_translationsDir, resolved);
        if (!path.isEmpty()) {
            auto candidate = std::make_unique<QTranslator>();
            if (candidate->load(path)) {
                nextTranslator = std::move(candidate);
                nextActive = resolved;
            }
        }
    }

    bool changed = (nextActive != m_activeLanguage)
        || (static_cast<bool>(nextTranslator) != static_cast<bool>(m_translator));

    if (m_translator && QCoreApplication::instance()) {
        QCoreApplication::removeTranslator(m_translator.get());
        m_translator.reset();
    }

    if (nextTranslator && QCoreApplication::instance()) {
        if (QCoreApplication::installTranslator(nextTranslator.get())) {
            m_translator = std::move(nextTranslator);
        } else {
            nextActive = QStringLiteral("en");
            changed = (m_activeLanguage != nextActive);
        }
    }

    if (m_activeLanguage != nextActive) {
        m_activeLanguage = nextActive;
        emit activeLanguageChanged();
    }

    if (changed) {
        if (QQmlEngine *engine = qmlEngine(this)) {
            engine->retranslate();
        }
    }
}

void TranslationController::refresh()
{
    discoverLanguages();
    applyTranslation();
}
