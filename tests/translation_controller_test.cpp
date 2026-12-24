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
    void autoUniversalSpanishCascade();
    void liveSwitchAndRealTranslation();
    void discoveryRejectsInvalidAndSymlinkTraversal();
};

void TranslationControllerTest::normalizationAndValidation()
{
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("es")));
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("en")));
    QVERIFY(TranslationController::validLanguageCode(QStringLiteral("pt_BR")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("es_es")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("../es")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("es;rm")));
    QVERIFY(!TranslationController::validLanguageCode(QStringLiteral("")));

    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es-CL")), QStringLiteral("es_CL"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es_MX.UTF-8")), QStringLiteral("es_MX"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es_AR@euro")), QStringLiteral("es_AR"));
    QCOMPARE(TranslationController::normalizeLocaleTag(QStringLiteral("es-419")), QStringLiteral("es_419"));
}

void TranslationControllerTest::autoUniversalSpanishCascade()
{
    const QString dir = QStringLiteral(PUNCHI_TEST_TRANSLATIONS_DIR);
    QVERIFY(!dir.isEmpty());

    // Every regional Spanish variant must resolve universally to punchi_es.qm.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_CL")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-CL")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_AR")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_MX.UTF-8")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es_ES")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-419")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"), {QStringLiteral("es-Latn-CL")}), QStringLiteral("es"));

    // Primary English must NOT skip to a secondary Spanish preference.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("en_US"), QStringLiteral("es_CL")}), QStringLiteral("en"));
    // Unknown primary falls through to Spanish secondary.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("fr_FR"), QStringLiteral("es_AR")}), QStringLiteral("es"));
    // Unknown locale falls back to built-in English.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("auto"),
             {QStringLiteral("ja_JP")}), QStringLiteral("en"));

    // Explicit overrides ignore the system locale list.
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("en"),
             {QStringLiteral("es_CL")}), QStringLiteral("en"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("es"),
             {QStringLiteral("en_US")}), QStringLiteral("es"));
    QCOMPARE(TranslationController::resolveCatalog(dir, QStringLiteral("fr"),
             {QStringLiteral("es_CL")}), QStringLiteral("en"));
}

void TranslationControllerTest::liveSwitchAndRealTranslation()
{
    TranslationController controller;
    controller.setTranslationsDir(QStringLiteral(PUNCHI_TEST_TRANSLATIONS_DIR));
    controller.setSystemLocaleOverride(QStringLiteral("es_CL"));
    controller.setLanguageMode(QStringLiteral("auto"));

    QCOMPARE(controller.activeLanguage(), QStringLiteral("es"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Idioma de la interfaz"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Language"),
             QStringLiteral("Idioma"));

    controller.setLanguageMode(QStringLiteral("en"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("en"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Interface language"),
             QStringLiteral("Interface language"));

    controller.setSystemLocaleOverride(QStringLiteral("en_US"));
    controller.setLanguageMode(QStringLiteral("es"));
    QCOMPARE(controller.activeLanguage(), QStringLiteral("es"));
    QCOMPARE(QCoreApplication::translate("PunchiDockLanguageSettings", "Language"),
             QStringLiteral("Idioma"));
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
