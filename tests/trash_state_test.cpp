// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <KCoreDirLister>
#include <KFileItem>
#include <KJob>
#include <QStandardItemModel>
#include <QAbstractItemModelTester>
#include "adapters/kde/native/files/trashstate.h"
#include "adapters/kde/native/applications/dockitemcatalog.h"
#include "adapters/kde/native/applications/applicationcatalog.h"
#include "adapters/kde/native/applications/dockapplicationsmodel.h"

class OwnedLister : public KCoreDirLister {
    Q_OBJECT
public:
    void replace(bool full) {
        emit clear();
        if (full) add();
        emit completed();
    }
    void add() { emit itemsAdded(QUrl("trash:/"), {KFileItem(QUrl("trash:/owned-item"),"application/octet-stream",0100000)}); }
    void remove() { emit itemsDeleted({KFileItem(QUrl("trash:/owned-item"),"application/octet-stream",0100000)}); }
    void fail() { emit canceled(); }
};
class OwnedEmptyJob : public KJob {
public:
    void start() override {}
    void finish(bool success) { if (!success) { setError(1); setErrorText("Owned failure"); } emitResult(); }
};
class OwnedTrash : public TrashState {
public:
    OwnedLister *lister;
    OwnedEmptyJob *job = nullptr;
    int refreshes = 0, dispatched = 0;
    OwnedTrash() : TrashState(new OwnedLister, nullptr), lister(findChild<OwnedLister *>()) {}
    void refresh() override { ++refreshes; }
protected:
    KJob *createEmptyJob() override { ++dispatched; return job = new OwnedEmptyJob; }
};
class TrashStateTest : public QObject {
    Q_OBJECT
private slots:
    void specialMetadataIsTypedBeforeQmlBindings() {
        DockItemCatalog catalog;
        const auto trash = catalog.get(0);
        for (const char *field : {"appId", "desktopId", "title", "name", "description", "iconName", "appIconName"}) {
            const auto value = trash.value(QLatin1String(field));
            QVERIFY2(value.isValid(), field);
            QCOMPARE(value.metaType(), QMetaType::fromType<QString>());
        }
        QCOMPARE(trash.value("installed").metaType(), QMetaType::fromType<bool>());
        QCOMPARE(trash.value("title").toString(), QString());
        catalog.setTrashTitle("Owned translated title");
        QCOMPARE(catalog.get(0).value("title").toString(), "Owned translated title");
    }
    void nativeListingAndGuardedOwnedJobs() {
        OwnedTrash trash;
        QVERIFY(trash.lister);
        QVERIFY(trash.lister->showHiddenFiles());
        QSignalSpy changed(&trash,&TrashState::changed);
        QSignalSpy finished(&trash,&TrashState::operationFinished);
        QVERIFY(!trash.available()); QVERIFY(!trash.emptyAfterConfirmation());
        trash.lister->replace(false);
        QVERIFY(trash.available()); QVERIFY(!trash.hasItems()); QVERIFY(!trash.emptyAfterConfirmation());
        trash.lister->add(); QVERIFY(trash.hasItems());
        // Listing reloads must not flash an empty icon before completion.
        trash.lister->clear(); QVERIFY(trash.hasItems());
        trash.lister->add(); trash.lister->completed(); QVERIFY(trash.hasItems());
        QVERIFY(trash.emptyAfterConfirmation()); QVERIFY(trash.busy());
        QVERIFY(!trash.emptyAfterConfirmation()); QCOMPARE(trash.dispatched,1);
        trash.job->finish(true);
        QVERIFY(!trash.busy()); QCOMPARE(trash.refreshes,1);
        QVERIFY(trash.hasItems()); // Only the listing, not job success, owns icon state.
        QCOMPARE(finished.count(),1); QVERIFY(finished.first().first().toBool());
        trash.lister->remove(); QVERIFY(!trash.hasItems());
        trash.lister->replace(true);
        QVERIFY(trash.emptyAfterConfirmation()); trash.job->finish(false);
        QCOMPARE(finished.count(),2); QVERIFY(!finished.last().first().toBool());
        QCOMPARE(trash.refreshes,2); QVERIFY(trash.hasItems());
        trash.lister->fail(); QVERIFY(!trash.available()); QVERIFY(!trash.emptyAfterConfirmation());
        QVERIFY(changed.count()>0);
    }
    void specialCatalogIsReactiveOrderableAndNeverAnApplication() {
        QStandardItemModel apps, pins;
        apps.setItemRoleNames({{ApplicationCatalog::AppId,"appId"},{ApplicationCatalog::DesktopId,"desktopId"},
            {ApplicationCatalog::Title,"title"},{ApplicationCatalog::Icon,"iconName"},{ApplicationCatalog::Installed,"installed"}});
        auto *app=new QStandardItem;
        app->setData("files",ApplicationCatalog::AppId); app->setData("org.kde.dolphin.desktop",ApplicationCatalog::DesktopId);
        app->setData(true,ApplicationCatalog::Installed); apps.appendRow(app);
        DockItemCatalog catalog; catalog.setApplications(&apps); catalog.setTrashTitle("Owned Trash");
        QAbstractItemModelTester tester(&catalog,QAbstractItemModelTester::FailureReportingMode::QtTest);
        QCOMPARE(catalog.rowCount(),3);
        const auto trash=catalog.get(0);
        QCOMPARE(trash.value("appId").toString(),"item:trash"); QVERIFY(trash.value("desktopId").toString().isEmpty());
        QVERIFY(!trash.value("installed").toBool()); QVERIFY(catalog.application("item:trash").isEmpty());
        ApplicationSearchModel search; search.setSourceModel(&catalog); QCOMPARE(search.rowCount(),1);
        catalog.setTrashIconName("user-trash-full"); QCOMPARE(catalog.get(0).value("iconName").toString(),"user-trash-full");
        pins.setItemRoleNames(apps.roleNames());
        auto *pin=new QStandardItem;pin->setData("item:trash",ApplicationCatalog::AppId);pins.appendRow(pin);
        DockApplicationsModel dock;dock.setPinned(&pins);dock.setCatalog(&catalog);dock.setRunningDesktopIds({"org.kde.dolphin"});
        QTRY_COMPARE(dock.rowCount(),2); QCOMPARE(dock.get(1).value("appId").toString(),"item:trash");
        auto *filePin=app->clone(); pins.insertRow(1,filePin);
        QTRY_COMPARE(dock.get(0).value("appId").toString(),"item:trash"); // Explicitly moved before Files.
        QCOMPARE(dock.rowCount(),2);
    }
    void applicationByDesktopIdResolvesInstalledAppRowsOnly() {
        QStandardItemModel apps;
        apps.setItemRoleNames({
            {ApplicationCatalog::AppId, "appId"},
            {ApplicationCatalog::DesktopId, "desktopId"},
            {ApplicationCatalog::Title, "title"},
            {ApplicationCatalog::Name, "name"},
            {ApplicationCatalog::Icon, "iconName"},
            {ApplicationCatalog::ApplicationIcon, "appIconName"},
            {ApplicationCatalog::Installed, "installed"}
        });
        const auto addRow = [&apps](const QString &appId, const QString &desktopId,
                const QString &name, const QString &icon, const QString &appIcon, bool installed) {
            auto *row = new QStandardItem;
            row->setData(appId, ApplicationCatalog::AppId);
            row->setData(desktopId, ApplicationCatalog::DesktopId);
            row->setData(name, ApplicationCatalog::Title);
            row->setData(name, ApplicationCatalog::Name);
            row->setData(icon, ApplicationCatalog::Icon);
            row->setData(appIcon, ApplicationCatalog::ApplicationIcon);
            row->setData(installed, ApplicationCatalog::Installed);
            apps.appendRow(row);
            return row;
        };
        // Preset with distinct internal appId and desktopId, plus distinct iconName vs appIconName.
        addRow("files", "org.kde.dolphin.desktop", "Dolphin", "system-file-manager", "org.kde.dolphin", true);
        // Discovered entry with desktop: prefix.
        auto *kcalc = addRow("desktop:org.kde.kcalc.desktop", "org.kde.kcalc.desktop",
            "KCalc", "calc-fallback", "accessories-calculator", true);
        // Duplicate desktopId later in catalog: first installed match must win.
        addRow("desktop:duplicate-kcalc", "org.kde.kcalc.desktop",
            "Duplicate KCalc", "other", "other", true);
        // Uninstalled entry must be ignored.
        addRow("desktop:org.example.removed.desktop", "org.example.removed.desktop",
            "Removed App", "removed", "removed", false);
        // Special item-prefixed row must be ignored even if desktopId is populated.
        addRow("item:synthetic", "org.example.special.desktop", "Special", "folder", "folder", true);

        DockItemCatalog catalog;
        catalog.setApplications(&apps);
        catalog.setContainers({QVariantMap{{QStringLiteral("id"), QStringLiteral("docs")},
            {QStringLiteral("title"), QStringLiteral("Docs")},
            {QStringLiteral("icon"), QStringLiteral("folder-documents")}}});

        // Existing application(appId) contract remains intact.
        QCOMPARE(catalog.application("files").value("name").toString(), "Dolphin");
        QVERIFY(catalog.application("org.kde.dolphin.desktop").isEmpty());
        QVERIFY(catalog.application("org.kde.kcalc.desktop").isEmpty());

        // Exact desktopId lookup resolves both preset and discovered installed apps.
        const auto dolphin = catalog.applicationByDesktopId("org.kde.dolphin.desktop");
        QCOMPARE(dolphin.value("appId").toString(), "files");
        QCOMPARE(dolphin.value("name").toString(), "Dolphin");
        QCOMPARE(dolphin.value("iconName").toString(), "system-file-manager");
        QCOMPARE(dolphin.value("appIconName").toString(), "org.kde.dolphin");

        const auto calc = catalog.applicationByDesktopId("org.kde.kcalc.desktop");
        QCOMPARE(calc.value("appId").toString(), "desktop:org.kde.kcalc.desktop");
        QCOMPARE(calc.value("name").toString(), "KCalc");
        QCOMPARE(calc.value("appIconName").toString(), "accessories-calculator");

        // Uninstalled, special, empty, and malformed IDs return empty maps.
        QVERIFY(catalog.applicationByDesktopId("org.example.removed.desktop").isEmpty());
        QVERIFY(catalog.applicationByDesktopId("org.example.special.desktop").isEmpty());
        QVERIFY(catalog.applicationByDesktopId("").isEmpty());
        QVERIFY(catalog.applicationByDesktopId("bad\nid").isEmpty());
        QVERIFY(catalog.applicationByDesktopId("item:trash").isEmpty());

        // Uninstall updates revision and falls back to empty; reinstall restores metadata.
        const int revBefore = catalog.revision();
        kcalc->setData(false, ApplicationCatalog::Installed);
        QVERIFY(catalog.revision() > revBefore);
        // Now the second installed row with the same desktopId is returned; mark it uninstalled too.
        apps.item(2)->setData(false, ApplicationCatalog::Installed);
        QVERIFY(catalog.applicationByDesktopId("org.kde.kcalc.desktop").isEmpty());
        kcalc->setData(true, ApplicationCatalog::Installed);
        QCOMPARE(catalog.applicationByDesktopId("org.kde.kcalc.desktop").value("name").toString(), "KCalc");
    }
};
QTEST_GUILESS_MAIN(TrashStateTest)
#include "trash_state_test.moc"
