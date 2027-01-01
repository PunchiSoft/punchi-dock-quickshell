// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusConnection>
#include <QDBusContext>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QTemporaryDir>
#include <KConfigGroup>
#include <KSharedConfig>

#include "adapters/kde/native/windows/kwinradialswitcher.h"

namespace {
void writeSwitcherPackage(const QString &dataRoot, const QString &id, const QString &name,
    const QString &authorName = {}, const QString &authorEmail = {}, const QString &website = {},
    const QString &declaredId = {}, const QString &bugReportUrl = {}, const QStringList &localizedNameLangs = {})
{
    const QString pkg = QDir(dataRoot).filePath(QStringLiteral("kwin/tabbox/") + id);
    QVERIFY(QDir().mkpath(QDir(pkg).filePath(QStringLiteral("contents/ui"))));

    QJsonObject plugin;
    plugin.insert(QStringLiteral("Id"), declaredId.isEmpty() ? id : declaredId);
    plugin.insert(QStringLiteral("Name"), name);
    for (const QString &lang : localizedNameLangs)
        plugin.insert(QStringLiteral("Name[") + lang + QLatin1Char(']'), name);
    if (!website.isEmpty())
        plugin.insert(QStringLiteral("Website"), website);
    if (!bugReportUrl.isEmpty())
        plugin.insert(QStringLiteral("BugReportUrl"), bugReportUrl);
    if (!authorName.isEmpty() || !authorEmail.isEmpty()) {
        QJsonObject author;
        if (!authorName.isEmpty())
            author.insert(QStringLiteral("Name"), authorName);
        if (!authorEmail.isEmpty())
            author.insert(QStringLiteral("Email"), authorEmail);
        plugin.insert(QStringLiteral("Authors"), QJsonArray{author});
    }
    QJsonObject meta;
    meta.insert(QStringLiteral("KPackageStructure"), QStringLiteral("KWin/WindowSwitcher"));
    meta.insert(QStringLiteral("KPlugin"), plugin);

    QFile metaFile(QDir(pkg).filePath(QStringLiteral("metadata.json")));
    QVERIFY(metaFile.open(QIODevice::WriteOnly | QIODevice::Truncate));
    metaFile.write(QJsonDocument(meta).toJson());
    metaFile.close();

    if (id == QLatin1String("punchi_radial")) {
        const QDir source(QFINDTESTDATA("../kwin/punchi_radial/contents/ui"));
        QVERIFY(source.exists(QStringLiteral("main.qml")));
        for (const auto &file : source.entryList(QDir::Files)) {
            QVERIFY(QFile::copy(source.filePath(file), QDir(pkg).filePath(QStringLiteral("contents/ui/") + file)));
        }
    } else {
        QFile mainFile(QDir(pkg).filePath(QStringLiteral("contents/ui/main.qml")));
        QVERIFY(mainFile.open(QIODevice::WriteOnly | QIODevice::Truncate));
        mainFile.write("import QtQuick\nItem {}\n");
    }
}

void writeKwinTabBox(const QString &layoutName, const QString &altLayout = {},
    bool showTabBox = true, bool present = true)
{
    auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    cfg->reparseConfiguration();
    KConfigGroup mainGrp(cfg, QStringLiteral("TabBox"));
    if (present)
        mainGrp.writeEntry(QStringLiteral("LayoutName"), layoutName);
    else
        mainGrp.deleteEntry(QStringLiteral("LayoutName"));
    mainGrp.writeEntry(QStringLiteral("ShowTabBox"), showTabBox);
    mainGrp.writeEntry(QStringLiteral("HighlightWindows"), true);

    KConfigGroup altGrp(cfg, QStringLiteral("TabBoxAlternative"));
    if (!altLayout.isEmpty())
        altGrp.writeEntry(QStringLiteral("LayoutName"), altLayout);
    else
        altGrp.deleteEntry(QStringLiteral("LayoutName"));

    QVERIFY(cfg->sync());
}

QString readMainLayout(bool *present = nullptr)
{
    auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    cfg->reparseConfiguration();
    KConfigGroup grp(cfg, QStringLiteral("TabBox"));
    if (present)
        *present = grp.hasKey(QStringLiteral("LayoutName"));
    return grp.readEntry(QStringLiteral("LayoutName"), QString());
}

class MockKWinDbusObject : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin")
public:
    bool failNext = false;
    int reconfigureCalls = 0;

public slots:
    Q_SCRIPTABLE void reconfigure()
    {
        ++reconfigureCalls;
        if (failNext) {
            sendErrorReply(QDBusError::Failed, QStringLiteral("simulated reconfigure failure"));
        }
    }
};
}

class KWinRadialSwitcherTest : public QObject {
    Q_OBJECT
private slots:
    void init()
    {
        m_temp = std::make_unique<QTemporaryDir>();
        QVERIFY(m_temp->isValid());
        m_cfgDir = m_temp->filePath(QStringLiteral("config"));
        m_stateDir = m_temp->filePath(QStringLiteral("state"));
        m_dataDir = m_temp->filePath(QStringLiteral("data"));
        QVERIFY(QDir().mkpath(m_cfgDir));
        QVERIFY(QDir().mkpath(m_stateDir));
        QVERIFY(QDir().mkpath(m_dataDir));

        qputenv("XDG_CONFIG_HOME", m_cfgDir.toUtf8());
        qputenv("XDG_STATE_HOME", m_stateDir.toUtf8());
        qputenv("XDG_DATA_HOME", m_dataDir.toUtf8());
        qputenv("XDG_DATA_DIRS", m_dataDir.toUtf8());
    }

    void enableDisablePersistsAcrossDestructionAndRestoresOriginalAbsentKey()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"), QStringLiteral("https://kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"), {}, QStringLiteral("https://github.com/PunchiSoft/punchi-dock-quickshell"));
        writeKwinTabBox(QString(), QStringLiteral("compact"), true, false);

        {
            KWinRadialSwitcherController ctrl;
            QVERIFY(ctrl.packageInstalled());
            QVERIFY(!ctrl.active());
            QVERIFY(!ctrl.ownedByPunchi());
            QCOMPARE(ctrl.effectiveStyle(), QStringLiteral("thumbnail_grid"));
            QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("kde"));
            QCOMPARE(ctrl.alternativeStyle(), QStringLiteral("compact"));

            QVERIFY(ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
            QVERIFY(ctrl.active());
            QVERIFY(ctrl.ownedByPunchi());
            QVERIFY(ctrl.previousStyleRecoverable());
            QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("punchi"));
            QVERIFY(QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));
        }

        // Persistent contract: destroying controller MUST NOT revert TabBox!
        bool present = false;
        QCOMPARE(readMainLayout(&present), QStringLiteral("punchi_radial"));
        QVERIFY(present);

        // New controller instance reflects active + owned state and disables cleanly, deleting LayoutName.
        KWinRadialSwitcherController ctrl2;
        QVERIFY(ctrl2.active());
        QVERIFY(ctrl2.ownedByPunchi());
        QVERIFY(ctrl2.setEnabled(false, QStringLiteral("punchi_radial")));
        QVERIFY(!ctrl2.active());
        QVERIFY(!ctrl2.ownedByPunchi());
        QCOMPARE(readMainLayout(&present), QString());
        QVERIFY(!present);
        QVERIFY(!QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));

        // Alternative style remained untouched throughout.
        auto cfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
        cfg->reparseConfiguration();
        QCOMPARE(KConfigGroup(cfg, QStringLiteral("TabBoxAlternative")).readEntry("LayoutName", QString()),
            QStringLiteral("compact"));
    }

    void conflictAbortsStaleApplyAndExternalEditWins()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("compact"), QStringLiteral("Compact"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"));
        writeKwinTabBox(QStringLiteral("thumbnail_grid"));

        KWinRadialSwitcherController ctrl;
        // External change before user clicks Apply -> conflict abort.
        writeKwinTabBox(QStringLiteral("compact"));
        QVERIFY(!ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("conflict"));
        QCOMPARE(ctrl.effectiveStyle(), QStringLiteral("compact"));

        // Now apply with refreshed expected style.
        QVERIFY(ctrl.setEnabled(true, QStringLiteral("compact")));
        QVERIFY(ctrl.ownedByPunchi());

        // External change while Radial was owned -> disabling preserves external choice and drops ownership.
        writeKwinTabBox(QStringLiteral("thumbnail_grid"));
        QVERIFY(ctrl.setEnabled(false));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
        QVERIFY(!QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));
    }

    void missingPreviousPackageFallsBackToUsableKdeDefault()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("custom_third"), QStringLiteral("Third Party"),
            QStringLiteral("External Author"), QStringLiteral("ext@example.org"),
            QStringLiteral("https://github.com/vendor/custom-third"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"));
        writeKwinTabBox(QStringLiteral("custom_third"));

        KWinRadialSwitcherController ctrl;
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("third-party"));
        QVERIFY(ctrl.setEnabled(true, QStringLiteral("custom_third")));

        // Remove the previous package from disk before disabling.
        QVERIFY(QDir(QDir(m_dataDir).filePath(QStringLiteral("kwin/tabbox/custom_third"))).removeRecursively());
        ctrl.refresh();
        QVERIFY(!ctrl.previousStyleRecoverable());

        QVERIFY(ctrl.setEnabled(false, QStringLiteral("punchi_radial")));
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("fallback-default"));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
    }

    void externalRadialWithoutSnapshotNeverFabricatesOwnershipAndAllowsExplicitFallback()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"));
        writeKwinTabBox(QStringLiteral("punchi_radial"));

        KWinRadialSwitcherController ctrl;
        QVERIFY(ctrl.active());
        QVERIFY(!ctrl.ownedByPunchi());

        QVERIFY(!ctrl.setEnabled(false));
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("external-unowned"));
        QCOMPARE(readMainLayout(), QStringLiteral("punchi_radial"));

        // Explicit user default recovery succeeds.
        QVERIFY(ctrl.restoreKdeDefault());
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("fallback-default"));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
    }

    void invalidPackageRejectedAndUninstallProtectsAlternativeReference()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeKwinTabBox(QStringLiteral("thumbnail_grid"));

        // Package absent -> refuses activation without touching kwinrc.
        KWinRadialSwitcherController ctrl;
        QVERIFY(!ctrl.packageInstalled());
        QVERIFY(!ctrl.setEnabled(true));
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("invalid-package"));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));

        // Install Radial, enable main, AND set Alternative to punchi_radial -> uninstall must refuse!
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"));
        ctrl.refresh();
        QVERIFY(ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
        writeKwinTabBox(QStringLiteral("punchi_radial"), QStringLiteral("punchi_radial"));

        QString notice;
        QVERIFY(!KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, false));
        QCOMPARE(notice, QStringLiteral("alternative-in-use"));
        QCOMPARE(readMainLayout(), QStringLiteral("punchi_radial"));

        // Once user changes Alternative away from punchi_radial, uninstall restores main cleanly.
        writeKwinTabBox(QStringLiteral("punchi_radial"), QStringLiteral("compact"));
        notice.clear();
        QVERIFY(KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, false));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
    }

    void interruptedPendingWriteReconcilesCleanly()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"));
        writeKwinTabBox(QStringLiteral("punchi_radial"));

        // Simulate crash after kwinrc sync but before committing `written` (only `pending` persisted).
        const QString recPath = KWinRadialSwitcherController::ownershipRecordPath();
        QVERIFY(QDir().mkpath(QFileInfo(recPath).absolutePath()));
        QFile recFile(recPath);
        QVERIFY(recFile.open(QIODevice::WriteOnly | QIODevice::Truncate));
        recFile.write(R"({
            "version": 1,
            "scope": "kwin-tabbox-main",
            "original": { "present": true, "value": "thumbnail_grid" },
            "pending": { "present": true, "value": "punchi_radial" }
        })");
        recFile.close();

        KWinRadialSwitcherController ctrl;
        QVERIFY(ctrl.active());
        QVERIFY(ctrl.ownedByPunchi());
        QVERIFY(ctrl.setEnabled(false));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
    }

    void visualPreferencesProjectionWritesValidatedOwnerOnlyIni()
    {
        KWinRadialSwitcherController ctrl;
        QVariantMap prefs;
        prefs.insert(QStringLiteral("size"), QStringLiteral("large"));
        prefs.insert(QStringLiteral("capacity"), 10);
        prefs.insert(QStringLiteral("hoverAnimation"), QStringLiteral("bounce"));
        prefs.insert(QStringLiteral("showApplicationName"), false);
        prefs.insert(QStringLiteral("showWindowTitle"), true);
        prefs.insert(QStringLiteral("showPageDots"), false);
        prefs.insert(QStringLiteral("animatePageTransitions"), true);
        prefs.insert(QStringLiteral("animateCenterTransitions"), false);
        prefs.insert(QStringLiteral("ringMode"), QStringLiteral("rotating"));
        QVERIFY(ctrl.writeVisualPreferences(prefs));

        const QString iniPath = KWinRadialSwitcherController::visualPreferencesPath();
        QFileInfo info(iniPath);
        QVERIFY(info.isFile());
        QCOMPARE(info.permissions() & (QFileDevice::ReadGroup | QFileDevice::WriteGroup
            | QFileDevice::ReadOther | QFileDevice::WriteOther), QFileDevice::Permissions());

        {
            QSettings readBack(iniPath, QSettings::IniFormat);
            readBack.beginGroup(QStringLiteral("Radial"));
            QCOMPARE(readBack.value(QStringLiteral("version")).toInt(), 1);
            QCOMPARE(readBack.value(QStringLiteral("size")).toString(), QStringLiteral("large"));
            QCOMPARE(readBack.value(QStringLiteral("capacity")).toInt(), 10);
            QCOMPARE(readBack.value(QStringLiteral("hoverAnimation")).toString(), QStringLiteral("bounce"));
            QCOMPARE(readBack.value(QStringLiteral("showApplicationName")).toBool(), false);
            QCOMPARE(readBack.value(QStringLiteral("showPageDots")).toBool(), false);
            QCOMPARE(readBack.value(QStringLiteral("animateCenterTransitions")).toBool(), false);
            QCOMPARE(readBack.value(QStringLiteral("ringMode")).toString(), QStringLiteral("rotating"));
        }

        // Invalid values fall back safely.
        QVariantMap bad;
        bad.insert(QStringLiteral("size"), QStringLiteral("enormous"));
        bad.insert(QStringLiteral("capacity"), 999);
        bad.insert(QStringLiteral("hoverAnimation"), QStringLiteral("explode"));
        bad.insert(QStringLiteral("ringMode"), QStringLiteral("spinning"));
        QVERIFY(ctrl.writeVisualPreferences(bad));
        {
            QSettings readBack2(iniPath, QSettings::IniFormat);
            readBack2.beginGroup(QStringLiteral("Radial"));
            QCOMPARE(readBack2.value(QStringLiteral("size")).toString(), QStringLiteral("normal"));
            QCOMPARE(readBack2.value(QStringLiteral("capacity")).toInt(), 8);
            QCOMPARE(readBack2.value(QStringLiteral("hoverAnimation")).toString(), QStringLiteral("radialHop"));
            QCOMPARE(readBack2.value(QStringLiteral("ringMode")).toString(), QStringLiteral("fixed"));
        }
    }

    void unknownProvenanceNeverGuessesThirdParty()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("mystery_switcher"), QStringLiteral("Mystery"));
        writeKwinTabBox(QStringLiteral("mystery_switcher"));
        KWinRadialSwitcherController ctrl;
        QCOMPARE(ctrl.effectiveStyle(), QStringLiteral("mystery_switcher"));
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("unknown"));
        QVERIFY(ctrl.effectiveStyleVerified());
    }

    void provenanceClassificationPreventsFalseAttribution()
    {
        const QString sysDir = m_temp->filePath(QStringLiteral("sysdata"));
        QVERIFY(QDir().mkpath(sysDir));
        qputenv("XDG_DATA_DIRS", sysDir.toUtf8());

        // Authentic Punchi Radial -> "punchi"
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"), {}, QStringLiteral("https://github.com/PunchiSoft/punchi-dock-quickshell"));
        writeKwinTabBox(QStringLiteral("punchi_radial"));
        KWinRadialSwitcherController ctrl;
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("punchi"));

        // Spoofed punchi_radial without Punchi metadata -> NOT "punchi"
        QVERIFY(QDir(QDir(m_dataDir).filePath(QStringLiteral("kwin/tabbox/punchi_radial"))).removeRecursively());
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Fake Radial"),
            QStringLiteral("Someone Else"));
        ctrl.refresh();
        QVERIFY(ctrl.effectiveStyleProvenance() != QStringLiteral("punchi"));
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("unknown"));

        // Official KDE switcher with @kde.org -> "kde"
        writeSwitcherPackage(m_dataDir, QStringLiteral("kde_official_email"), QStringLiteral("KDE Email"),
            QStringLiteral("Dev"), QStringLiteral("dev@kde.org"));
        writeKwinTabBox(QStringLiteral("kde_official_email"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("kde"));

        // Official KDE switchers in system root with personal @gmail.com emails -> "kde"
        writeSwitcherPackage(sysDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("Chris Holland"), QStringLiteral("zrenfire@gmail.com"));
        writeKwinTabBox(QStringLiteral("thumbnail_grid"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("kde"));

        writeSwitcherPackage(sysDir, QStringLiteral("coverswitch"), QStringLiteral("Cover Switch"),
            QStringLiteral("Ismael Asensio"), QStringLiteral("isma.af@gmail.com"));
        writeKwinTabBox(QStringLiteral("coverswitch"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("kde"));

        // Future official KDE switcher in system root with >=5 Name[*] translations -> "kde"
        writeSwitcherPackage(sysDir, QStringLiteral("future_kde_switcher"), QStringLiteral("Future KDE"),
            QStringLiteral("Maintainer"), QStringLiteral("maint@gmail.com"), {}, {}, {},
            {QStringLiteral("de"), QStringLiteral("es"), QStringLiteral("fr"), QStringLiteral("it"), QStringLiteral("pt_BR")});
        writeKwinTabBox(QStringLiteral("future_kde_switcher"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("kde"));

        // Spoofed fakekde.org website -> NOT "kde"
        writeSwitcherPackage(m_dataDir, QStringLiteral("spoofed_kde"), QStringLiteral("Spoofed"),
            QStringLiteral("Spoofer"), QStringLiteral("s@example.org"), QStringLiteral("https://fakekde.org"));
        writeKwinTabBox(QStringLiteral("spoofed_kde"));
        ctrl.refresh();
        QVERIFY(ctrl.effectiveStyleProvenance() != QStringLiteral("kde"));
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("third-party"));

        // Author metadata ONLY (no external website / reverse-DNS) -> "unknown"
        writeSwitcherPackage(m_dataDir, QStringLiteral("author_only"), QStringLiteral("Author Only"),
            QStringLiteral("Some Dev"), QStringLiteral("dev@gmail.com"));
        writeKwinTabBox(QStringLiteral("author_only"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("unknown"));

        // Website metadata ONLY (no author) -> "unknown"
        writeSwitcherPackage(m_dataDir, QStringLiteral("website_only"), QStringLiteral("Website Only"),
            {}, {}, QStringLiteral("https://example.org/switcher"));
        writeKwinTabBox(QStringLiteral("website_only"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("unknown"));

        // Corroborated third-party: external website + author -> "third-party"
        writeSwitcherPackage(m_dataDir, QStringLiteral("real_third_party"), QStringLiteral("Vendor Switcher"),
            QStringLiteral("Vendor"), QStringLiteral("vendor@example.org"),
            QStringLiteral("https://github.com/vendor/switcher"));
        writeKwinTabBox(QStringLiteral("real_third_party"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("third-party"));

        // store.kde.org is a community store, NOT official KDE -> "third-party" when author/name present
        writeSwitcherPackage(m_dataDir, QStringLiteral("store_pkg"), QStringLiteral("Store Switcher"),
            QStringLiteral("Community Author"), {}, QStringLiteral("https://store.kde.org/p/12345"));
        writeKwinTabBox(QStringLiteral("store_pkg"));
        ctrl.refresh();
        QCOMPARE(ctrl.effectiveStyleProvenance(), QStringLiteral("third-party"));
    }

    void r02_invalidRootSyntaxRejectedBeforeActivation()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"), {}, QStringLiteral("https://github.com/PunchiSoft/punchi-dock-quickshell"));
        writeKwinTabBox(QStringLiteral("thumbnail_grid"));

        const QString mainPath = QDir(m_dataDir).filePath(QStringLiteral("kwin/tabbox/punchi_radial/contents/ui/main.qml"));
        const QString fallbackPath = QDir(m_dataDir).filePath(QStringLiteral("kwin/tabbox/punchi_radial/contents/ui/RadialFallback.qml"));

        // Positive control: valid package is detected.
        KWinRadialSwitcherController ctrl;
        QVERIFY(ctrl.packageInstalled());

        QFile original(mainPath);
        QVERIFY(original.open(QIODevice::ReadOnly));
        const QByteArray validRoot = original.readAll();
        original.close();
        const QList<QByteArray> invalidRoots = {
            "import Nonexistent.Punchi.Module 1.0\n" + validRoot,
            "import QtQuick\nimport org.kde.kwin as KWin\n// KWin.TabBoxSwitcher\nItem {}",
            "import org.kde.kwin as KWin\nKWin.TabBoxSwitcher { property int x: ??? }",
        };
        for (const auto &invalid : invalidRoots) {
            QVERIFY(original.open(QIODevice::WriteOnly | QIODevice::Truncate));
            QCOMPARE(original.write(invalid), invalid.size());
            original.close();
            QVERIFY(!ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
            QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("invalid-package"));
            QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
            QVERIFY(!QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));
        }

        // 1. Syntactically broken main.qml rejected before writing kwinrc.
        {
            QFile f(mainPath);
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
            f.write("import org.kde.kwin as KWin\nKWin.TabBoxSwitcher { broken ((( \n");
            f.close();
        }
        ctrl.refresh();
        QVERIFY(!ctrl.packageInstalled());
        QVERIFY(!ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
        QCOMPARE(ctrl.lastNoticeCode(), QStringLiteral("invalid-package"));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));

        // 2. Balanced but missing TabBoxSwitcher contract rejected.
        {
            QFile f(mainPath);
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
            f.write("import QtQuick\nItem {}\n");
            f.close();
        }
        ctrl.refresh();
        QVERIFY(!ctrl.packageInstalled());

        // 3. Valid main.qml but missing RadialFallback.qml rejected.
        {
            QFile f(mainPath);
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
            QCOMPARE(f.write(validRoot), validRoot.size());
            f.close();
        }
        ctrl.refresh();
        QVERIFY(ctrl.packageInstalled());
        QVERIFY(QFile::remove(fallbackPath));
        ctrl.refresh();
        QVERIFY(!ctrl.packageInstalled());
        QVERIFY(!ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
        QCOMPARE(readMainLayout(), QStringLiteral("thumbnail_grid"));
    }

    void r03_blockingReconfigureFailurePreservesRecordUntilRetry_data()
    {
        QTest::addColumn<bool>("present");
        QTest::addColumn<bool>("external");
        QTest::newRow("original") << true << false;
        QTest::newRow("absent") << false << false;
        QTest::newRow("external-change") << true << true;
    }

    void r03_blockingReconfigureFailurePreservesRecordUntilRetry()
    {
        writeSwitcherPackage(m_dataDir, QStringLiteral("thumbnail_grid"), QStringLiteral("Thumbnail Grid"),
            QStringLiteral("KDE"), QStringLiteral("dev@kde.org"));
        writeSwitcherPackage(m_dataDir, QStringLiteral("punchi_radial"), QStringLiteral("Punchi Radial"),
            QStringLiteral("PunchiSoft"), {}, QStringLiteral("https://github.com/PunchiSoft/punchi-dock-quickshell"));
        QFETCH(bool, present);
        QFETCH(bool, external);
        writeKwinTabBox(QStringLiteral("thumbnail_grid"), {}, true, present);

        KWinRadialSwitcherController ctrl;
        QVERIFY(ctrl.setEnabled(true, QStringLiteral("thumbnail_grid")));
        QVERIFY(QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());
        MockKWinDbusObject mockKwin;
        mockKwin.failNext = true;
        QVERIFY(bus.registerService(QStringLiteral("org.kde.KWin")));
        QVERIFY(bus.registerObject(QStringLiteral("/KWin"), &mockKwin, QDBusConnection::ExportAllSlots));

        // Blocking reconfigure error -> returns false, sets notice, preserves ownership record.
        QString notice;
        QVERIFY(!KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, true));
        QCOMPARE(notice, QStringLiteral("reconfigure-failed"));
        QCOMPARE(mockKwin.reconfigureCalls, 1);
        QVERIFY(QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));
        bool restoredPresent = false;
        QCOMPARE(readMainLayout(&restoredPresent), present ? QStringLiteral("thumbnail_grid") : QString());
        QCOMPARE(restoredPresent, present);
        QVERIFY(ctrl.setEnabled(false));
        QVERIFY(QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));

        // The restored value on disk does not prove the request reached KWin.
        notice.clear();
        QVERIFY(!KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, true));
        QCOMPARE(notice, QStringLiteral("reconfigure-failed"));
        QCOMPARE(mockKwin.reconfigureCalls, 2);
        QVERIFY(QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));

        // Retry after KWin recovers -> succeeds and cleans up ownership record cleanly.
        if (external)
            writeKwinTabBox(QStringLiteral("compact"));
        mockKwin.failNext = false;
        notice.clear();
        QVERIFY(KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, true));
        QVERIFY(!QFileInfo::exists(KWinRadialSwitcherController::ownershipRecordPath()));

        QCOMPARE(mockKwin.reconfigureCalls, external ? 2 : 3);
        if (external)
            QCOMPARE(readMainLayout(), QStringLiteral("compact"));
        bus.unregisterObject(QStringLiteral("/KWin"));
        bus.unregisterService(QStringLiteral("org.kde.KWin"));
    }

private:
    std::unique_ptr<QTemporaryDir> m_temp;
    QString m_cfgDir;
    QString m_stateDir;
    QString m_dataDir;
};

QTEST_MAIN(KWinRadialSwitcherTest)
#include "kwin_radial_switcher_test.moc"
