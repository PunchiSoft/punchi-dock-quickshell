// SPDX-License-Identifier: GPL-3.0-or-later
#include <QCoreApplication>
#include <QFile>
#include <QTemporaryDir>
#include <QtTest>

#include "translationcontroller.h"

class TranslationControllerTest : public QObject {
    Q_OBJECT

private slots:
    void normalizationAndValidation();
    void autoLocaleCascades();
    void liveSwitchAllCatalogs();
    void discoveryRejectsInvalidAndSymlinkTraversal();
};

void TranslationControllerTest::normalizationAndValidation()
{
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("es")));
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("en")));
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("de")));
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("pt_BR")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("es_es")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("../es")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("es;rm")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("")));

    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es-CL")), QStringLiteral("es_CL"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es_MX.UTF-8")), QStringLiteral("es_MX"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es_AR@euro")), QStringLiteral("es_AR"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es-419")), QStringLiteral("es_419"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("pt-BR.UTF-8")), QStringLiteral("pt_BR"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("de-AT")), QStringLiteral("de_AT"));
}

void TranslationControllerTest::autoLocaleCascades()
{
    const QString dir = QStringLiteral(PUNCHI_TEST_TRANSLATIONS_DIR);
    QVERIFY(!dir.isEmpty());

    // Universal Spanish: every regional Spanish variant resolves to punchi_es.qm.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_CL")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-CL")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_AR")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_MX.UTF-8")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_ES")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-419")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-Latn-CL")}), QStringLiteral("es"));

    // Brazilian Portuguese: matches pt_BR directly; pt_PT stays on English.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("pt_BR")}), QStringLiteral("pt_BR"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("pt-BR.UTF-8")}), QStringLiteral("pt_BR"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("pt_PT")}), QStringLiteral("en"));

    // Universal German: de, de_DE, de_AT, de_CH all resolve to punchi_de.qm.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("de")}), QStringLiteral("de"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("de_DE.UTF-8")}), QStringLiteral("de"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("de-AT")}), QStringLiteral("de"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("de_CH")}), QStringLiteral("de"));

    // Primary English must NOT skip to a secondary language.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("en_US"), QStringLiteral("es_CL")}), QStringLiteral("en"));
    // Unknown primary falls through to the next supported preference.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("fr_FR"), QStringLiteral("es_AR")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("fr_FR"), QStringLiteral("pt_BR")}), QStringLiteral("pt_BR"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("fr_FR"), QStringLiteral("de_DE")}), QStringLiteral("de"));
    // Unknown locale falls back to built-in English.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("ja_JP")}), QStringLiteral("en"));

    // Explicit overrides ignore the system locale list.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("en"),
             {QStringLiteral("es_CL")}), QStringLiteral("en"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("es"),
             {QStringLiteral("en_US")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("pt_BR"),
             {QStringLiteral("en_US")}), QStringLiteral("pt_BR"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("de"),
             {QStringLiteral("en_US")}), QStringLiteral("de"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("fr"),
             {QStringLiteral("es_CL")}), QStringLiteral("en"));
}

void TranslationControllerTest::liveSwitchAllCatalogs()
{
    TranslationController controller;
    controller.setTranslationsDir(QStringLiteral(PUNCHI_TEST_TRANSLATIONS_DIR));

    QStringList discoveredCodes;
    QMap<QString, QString> discoveredLabels;
    for (const QVariant &entry : controller.availableLanguages()) {
        const QVariantMap map = entry.toMap();
        const QString code = map.value(QStringLiteral("code")).toString();
        const QString label = map.value(QStringLiteral("label")).toString();
        discoveredCodes.append(code);
        discoveredLabels.insert(code, label);
        QVERIFY(!label.isEmpty());
    }
    discoveredCodes.sort();
    QCOMPARE(discoveredCodes, (QStringList{QStringLiteral("de"), QStringLiteral("es"), QStringLiteral("pt_BR")}));
    QCOMPARE(discoveredLabels.value(QStringLiteral("es")), QStringLiteral("Español (Latam)"));
    QCOMPARE(discoveredLabels.value(QStringLiteral("de")), QStringLiteral("Deutsch"));
    QVERIFY(discoveredLabels.value(QStringLiteral("pt_BR")).contains(QStringLiteral("Português")));

    // Universal Spanish via es_CL
    controller.setSystemLocaleOverride(QStringLiteral("es_CL"));
    controller.setLanguageMode(QStringLiteral("auto"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("es"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Idioma de la interfaz"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Language"),
             QStringLiteral("Idioma"));

    // Brazilian Portuguese via pt-BR
    controller.setSystemLocaleOverride(QStringLiteral("pt-BR"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("pt_BR"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Idioma da interface"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Language"),
             QStringLiteral("Idioma"));

    // German via de_AT
    controller.setSystemLocaleOverride(QStringLiteral("de_AT"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("de"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Oberflächensprache"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Language"),
             QStringLiteral("Sprache"));

    // Explicit English unloads translator
    controller.setLanguageMode(QStringLiteral("en"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("en"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Interface language"));
}

void TranslationControllerTest::discoveryRejectsInvalidAndSymlinkTraversal()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    QTemporaryDir outside;
    QVERIFY(outside.isValid());

    const QString realQm = QStringLiteral(PUNCHI_TEST_TRANSLATIONS_DIR "/punchi_es.qm");
    QVERIFY(QFile::exists(realQm));
    QVERIFY(QFile::copy(realQm, temp.filePath(QStringLiteral("punchi_es.qm"))));
    QVERIFY(QFile::copy(realQm, temp.filePath(QStringLiteral("punchi_BAD.qm"))));
    QVERIFY(QFile::copy(realQm, outside.filePath(QStringLiteral("punchi_fr.qm"))));
    QFile::link(outside.filePath(QStringLiteral("punchi_fr.qm")),
                temp.filePath(QStringLiteral("punchi_fr.qm")));

    TranslationController controller;
    controller.setTranslationsDir(temp.path());

    const QVariantList languages = controller.availableLanguages();
    QCOMPARE(languages.size(), 1);
    QCOMPARE(languages.first().toMap().value(QStringLiteral("code")).toString(),
             QStringLiteral("es"));
    QVERIFY(!languages.first().toMap().value(QStringLiteral("label")).toString().isEmpty());
}

QTEST_GUILESS_MAIN(TranslationControllerTest)
#include "translation_controller_test.moc"
