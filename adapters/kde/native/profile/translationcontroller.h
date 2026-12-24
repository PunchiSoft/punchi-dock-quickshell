// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QTranslator>
#include <QVariantList>
#include <memory>
#include <qqmlintegration.h>

// Loads Qt .qm translation catalogs for Quickshell and exposes reactive language
// state. Supports "auto" (normalizing regional variants like es_CL/es_AR/es_MX
// to a universal base catalog such as punchi_es.qm), "en" (built-in source),
// or an explicit discovered catalog code.
class TranslationController : public QObject {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString translationsDir READ translationsDir WRITE setTranslationsDir NOTIFY translationsDirChanged)
    Q_PROPERTY(QString languageMode READ languageMode WRITE setLanguageMode NOTIFY languageModeChanged)
    Q_PROPERTY(QString activeLanguage READ activeLanguage NOTIFY activeLanguageChanged)
    Q_PROPERTY(QVariantList availableLanguages READ availableLanguages NOTIFY availableLanguagesChanged)
    Q_PROPERTY(QString systemLocaleOverride READ systemLocaleOverride WRITE setSystemLocaleOverride NOTIFY systemLocaleOverrideChanged)

public:
    explicit TranslationController(QObject *parent = nullptr);
    ~TranslationController() override;

    QString translationsDir() const;
    void setTranslationsDir(const QString &dir);

    QString languageMode() const;
    void setLanguageMode(const QString &mode);

    QString activeLanguage() const;
    QVariantList availableLanguages() const;

    QString systemLocaleOverride() const;
    void setSystemLocaleOverride(const QString &locale);

    // Pure helpers exported for tests and diagnostics.
    Q_INVOKABLE static bool validLanguageCode(const QString &code);
    Q_INVOKABLE static QString normalizeLocaleTag(const QString &tag);
    Q_INVOKABLE static QString resolveCatalog(const QString &dir,
                                              const QString &mode,
                                              const QStringList &uiLanguages);
    Q_INVOKABLE static QString catalogPathForCode(const QString &dir,
                                                  const QString &code);
    Q_INVOKABLE void refresh();

signals:
    void translationsDirChanged();
    void languageModeChanged();
    void activeLanguageChanged();
    void availableLanguagesChanged();
    void systemLocaleOverrideChanged();

private:
    QString normalizedDir() const;
    QStringList effectiveUiLanguages() const;
    void discoverLanguages();
    void applyTranslation();
    static QString displayNameForCode(const QString &code);

    QString m_translationsDir;
    QString m_languageMode = QStringLiteral("auto");
    QString m_activeLanguage = QStringLiteral("en");
    QVariantList m_availableLanguages;
    QString m_systemLocaleOverride;
    std::unique_ptr<QTranslator> m_translator;
};
