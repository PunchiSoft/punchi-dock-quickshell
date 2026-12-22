// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QAbstractItemModelTester>
#include <QFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <KCoreDirLister>
#include <KIO/DeleteJob>
#include "adapters/kde/native/files/foldercontents.h"

class FolderContentsTest : public QObject {
    Q_OBJECT
    static void write(const QString &path) {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QVERIFY(file.write("Owned fixture.\n") > 0);
    }
private slots:
    void standardLocationsResolveThroughQt() {
        FolderContents contents;
        QCOMPARE(contents.homeUrl(),
            QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::HomeLocation)));
        QCOMPARE(contents.downloadsUrl(),
            QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)));
        QVERIFY(!contents.standardUserDirsOnly());
    }
    void configuredPathsRoundTripThroughQUrlEncoded() {
        FolderContents contents;
        const QString path = QStringLiteral("/tmp/punchi #1?/a b");
        const QUrl url = contents.urlForPath(path);
        QVERIFY(url.isLocalFile());
        QCOMPARE(url.toLocalFile(), path);
        const QByteArray encoded = url.toEncoded();
        QVERIFY(encoded.contains("%23"));
        QVERIFY(encoded.contains("%3F"));
        QVERIFY(!encoded.contains('#'));
        QVERIFY(!encoded.contains('?'));
    }
    void nativeRowsWatchChangesAndCancel() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        write(owned.filePath("first.txt"));
        write(owned.filePath(".hidden"));
        QVERIFY(QDir(owned.path()).mkdir("nested"));
        FolderContents contents;
        QAbstractItemModelTester tester(&contents, QAbstractItemModelTester::FailureReportingMode::QtTest);
        FolderEntriesModel grid;
        grid.setContents(&contents);
        QAbstractItemModelTester gridTester(&grid, QAbstractItemModelTester::FailureReportingMode::QtTest);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        QCOMPARE(contents.count(), 0);
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QCOMPARE(contents.error(), QString());
        QCOMPARE(contents.count(), 2);
        QCOMPARE(grid.rowCount(), 3);
        QVERIFY(grid.data(grid.index(2, 0), FolderEntriesModel::LocationAction).toBool());
        QVERIFY(!grid.data(grid.index(0, 0), FolderEntriesModel::LocationAction).toBool());
        const auto firstUrl = QUrl::fromLocalFile(owned.filePath("first.txt"));
        const auto first = contents.indexOfUrl(firstUrl);
        QVERIFY(first >= 0);
        QCOMPARE(contents.get(first).value("entryName").toString(), "first.txt");
        QCOMPARE(contents.sortMode(), "modified");
        contents.setSortMode("invalid");
        QCOMPARE(contents.sortMode(), "modified");
        contents.setSortMode("name");
        QCOMPARE(contents.sortMode(), "name");
        contents.setSortMode("created");
        QCOMPARE(contents.sortMode(), "created");
        contents.setSortMode("kind");
        QCOMPARE(contents.sortMode(), "kind");
        contents.setSortMode("modified");
        QVERIFY(!contents.get(first).value("description").toString().isEmpty());
        QVERIFY(!contents.itemForUrl(firstUrl).isNull());
        QVERIFY(contents.itemForUrl(QUrl::fromLocalFile(owned.filePath(".hidden"))).isNull());
        QVERIFY(contents.itemForUrl(QUrl("https://example.invalid/file")).isNull());
        const auto revision = contents.revision();
        write(owned.filePath("added.txt"));
        QTRY_COMPARE(contents.count(), 3);
        QVERIFY(contents.revision() > revision);
        QCOMPARE(grid.rowCount(), 4);
        QVERIFY(QFile::rename(owned.filePath("first.txt"), owned.filePath("renamed.txt")));
        QTRY_VERIFY(contents.indexOfUrl(firstUrl) < 0);
        const auto renamed = QUrl::fromLocalFile(owned.filePath("renamed.txt"));
        QTRY_VERIFY(contents.indexOfUrl(renamed) >= 0);
        // KDE file operations notify the native directory cache as well as
        // changing the filesystem; exercise that contract with an owned file.
        int deleteError = -1;
        QObject completionContext;
        auto *removal = KIO::del(QUrl::fromLocalFile(owned.filePath("added.txt")), KIO::HideProgressInfo);
        removal->setUiDelegate(nullptr);
        connect(removal, &KJob::result, &completionContext, [&deleteError](KJob *job) { deleteError = job->error(); });
        QTRY_COMPARE(deleteError, 0);
        QTRY_COMPARE(contents.count(), 2);
        contents.setActive(false);
        QVERIFY(!contents.loading());
        QVERIFY(contents.itemForUrl(renamed).isNull());
        write(owned.filePath("closed.txt"));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QTRY_COMPARE(contents.count(), 3);
        contents.setLocation(QUrl::fromLocalFile(owned.filePath("nested")));
        contents.setActive(false);
        QVERIFY(!contents.loading());
    }
    void sortsFilesBySizeLargestFirst() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const auto writeSized = [&owned](const QString &name, qsizetype size) {
            QFile file(owned.filePath(name));
            QVERIFY(file.open(QIODevice::WriteOnly));
            QCOMPARE(file.write(QByteArray(size, 'x')), size);
        };
        writeSized("small.txt", 1);
        writeSized("medium.pdf", 10);
        writeSized("large.txt", 100);

        FolderContents contents;
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QCOMPARE(contents.count(), 3);
        contents.setSortMode("size");
        QCOMPARE(contents.sortMode(), "size");
        QCOMPARE(contents.get(0).value("entryName").toString(), "large.txt");
        QCOMPARE(contents.get(1).value("entryName").toString(), "medium.pdf");
        QCOMPARE(contents.get(2).value("entryName").toString(), "small.txt");
        contents.setActive(false);
    }
    void hiddenNamesFilterTheListingWithoutHidingThemFromSettings() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        write(owned.filePath("keep.txt"));
        write(owned.filePath("skip.txt"));
        QVERIFY(QDir(owned.path()).mkdir("nested"));

        FolderContents contents;
        QAbstractItemModelTester tester(&contents, QAbstractItemModelTester::FailureReportingMode::QtTest);
        FolderEntriesModel grid;
        grid.setContents(&contents);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QCOMPARE(contents.count(), 3);
        QCOMPARE(grid.rowCount(), 4);

        contents.setHiddenEntries({QStringLiteral("skip.txt")});
        QCOMPARE(contents.hiddenEntries(), QStringList({QStringLiteral("skip.txt")}));
        QCOMPARE(contents.count(), 2);
        QCOMPARE(grid.rowCount(), 3);
        for (int row = 0; row < contents.count(); ++row)
            QVERIFY(contents.get(row).value("entryName").toString() != "skip.txt");
        QVERIFY(contents.indexOfUrl(QUrl::fromLocalFile(owned.filePath("skip.txt"))) < 0);
        QVERIFY(contents.indexOfUrl(QUrl::fromLocalFile(owned.filePath("keep.txt"))) >= 0);

        // Names that could leave the folder are refused instead of stored.
        contents.setHiddenEntries({QStringLiteral("../keep.txt"), QStringLiteral(""),
            QStringLiteral(".."), QStringLiteral("keep.txt"), QStringLiteral("keep.txt")});
        QCOMPARE(contents.hiddenEntries(), QStringList({QStringLiteral("keep.txt")}));
        QCOMPARE(contents.count(), 2);

        // A cleared list shows everything again, so new files need no new choice.
        contents.setHiddenEntries({});
        QVERIFY(contents.hiddenEntries().isEmpty());
        QCOMPARE(contents.count(), 3);
        write(owned.filePath("added.txt"));
        QTRY_COMPARE(contents.count(), 4);
        contents.setHiddenEntries({QStringLiteral("added.txt")});
        QCOMPARE(contents.count(), 3);
        contents.setActive(false);
    }
    // Qt Quick asks for a row while it applies a model change, so the popup can
    // request a row the listing already dropped. Every reported row must map to
    // a live source instead of reaching a missing one.
    void entriesIndexStaysValidWhileTheListingChanges() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        for (const QString &name : {QStringLiteral("a.txt"), QStringLiteral("b.txt"), QStringLiteral("c.txt")})
            write(owned.filePath(name));

        FolderContents contents;
        FolderEntriesModel grid;
        grid.setContents(&contents);
        QAbstractItemModelTester tester(&grid, QAbstractItemModelTester::FailureReportingMode::QtTest);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QCOMPARE(contents.count(), 3);
        QCOMPARE(grid.rowCount(), 4);

        const auto verifyRows = [&grid]() {
            for (int row = 0; row < grid.rowCount(); ++row) {
                const auto index = grid.index(row, 0);
                if (!index.isValid() || index.model() != &grid) return false;
            }
            return !grid.index(grid.rowCount(), 0).isValid() && !grid.index(-1, 0).isValid();
        };
        QVERIFY(verifyRows());

        // A row a delegate still holds becomes invalid, with empty data, instead
        // of reading a source the listing no longer has.
        const QPersistentModelIndex heldEntry(grid.index(2, 0));
        QVERIFY(heldEntry.isValid());
        contents.setHiddenEntries({QStringLiteral("a.txt"), QStringLiteral("b.txt")});
        QCOMPARE(contents.count(), 1);
        QCOMPARE(grid.rowCount(), 2);
        QVERIFY(!heldEntry.isValid());
        QCOMPARE(grid.data(heldEntry, FolderEntriesModel::LocationAction), QVariant());
        QVERIFY(verifyRows());

        // Dropping the listing keeps only the open-location cell.
        grid.setContents(nullptr);
        QCOMPARE(grid.rowCount(), 1);
        QVERIFY(grid.index(0, 0).isValid());
        QVERIFY(grid.data(grid.index(0, 0), FolderEntriesModel::LocationAction).toBool());
        QVERIFY(!grid.index(1, 0).isValid());
        QCOMPARE(grid.data(grid.index(5, 0), FolderContents::EntryName), QVariant());
        contents.setActive(false);
    }
    void rejectRemoteUrlsAndReportMissingFolders() {
        QTemporaryDir owned;
        FolderContents contents;
        const auto original = contents.location();
        for (const QUrl &invalid : {QUrl("https://example.invalid/"), QUrl("file://remote/path"),
                                   QUrl("file:relative"), QUrl("file:///tmp/file?query"), QUrl("file:///tmp/file#fragment")}) {
            contents.setLocation(invalid);
            QCOMPARE(contents.location(), original);
            QVERIFY(!FolderContents::localUrl(invalid));
        }
        contents.setLocation(QUrl::fromLocalFile(owned.filePath("missing")));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QVERIFY(!contents.error().isEmpty());
        QCOMPARE(contents.count(), 0);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        QTRY_VERIFY(!contents.loading());
        QCOMPARE(contents.error(), QString());
        contents.setActive(false);
    }
    void listingCeilingBoundsTheRows() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        for (int index = 0; index <= FolderContents::MaximumEntries; ++index)
            write(owned.filePath(QStringLiteral("entry-%1.txt").arg(index)));
        FolderContents contents;
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY_WITH_TIMEOUT(!contents.loading(), 30000);
        QCOMPARE(contents.count(), FolderContents::MaximumEntries);
        QVERIFY(contents.ready());
        contents.setActive(false);
        QVERIFY(!contents.ready());
    }
    void readinessDistinguishesInitialLoadFromIncrementalAutoUpdate() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        QVERIFY(QDir(owned.path()).mkdir("sub"));

        FolderContents contents;
        QVERIFY(!contents.ready());
        QVERIFY(!contents.loading());

        // Settled empty directory still becomes ready.
        contents.setLocation(QUrl::fromLocalFile(owned.filePath("sub")));
        contents.setActive(true);
        QVERIFY(contents.loading());
        QVERIFY(!contents.ready());
        QTRY_VERIFY(!contents.loading());
        QVERIFY(contents.ready());
        QCOMPARE(contents.count(), 0);

        // Live filesystem addition updates rows without clearing readiness.
        bool sawUnreadyAfterReady = false;
        connect(&contents, &FolderContents::stateChanged, &contents, [&]() {
            if (!contents.ready())
                sawUnreadyAfterReady = true;
        });
        write(owned.filePath("sub/live.txt"));
        QTRY_COMPARE(contents.count(), 1);
        QVERIFY(contents.ready());
        QVERIFY(!sawUnreadyAfterReady);

        // Navigating to a different folder resets readiness until the new listing settles.
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        QVERIFY(!contents.ready());
        QTRY_VERIFY(!contents.loading());
        QVERIFY(contents.ready());

        // Closing resets readiness immediately.
        contents.setActive(false);
        QVERIFY(!contents.ready());
        QVERIFY(!contents.loading());

        // Missing folder settles with an error and remains not ready.
        contents.setLocation(QUrl::fromLocalFile(owned.filePath("does-not-exist")));
        contents.setActive(true);
        QTRY_VERIFY(!contents.loading());
        QVERIFY(!contents.error().isEmpty());
        QVERIFY(!contents.ready());
        contents.setActive(false);
    }
    void keptRowsRejectDeletedRoot_data() {
        QTest::addColumn<bool>("watched");
        QTest::addColumn<bool>("waitForRemoval");
        QTest::newRow("unwatched") << false << false;
        QTest::newRow("watcher-notified") << true << true;
        QTest::newRow("watcher-pending") << true << false;
    }
    void keptRowsRejectDeletedRoot() {
        QFETCH(bool, watched);
        QFETCH(bool, waitForRemoval);
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const auto root = owned.filePath("folder");
        const auto url = QUrl::fromLocalFile(root);
        QVERIFY(QDir().mkdir(root));
        write(owned.filePath("folder/original.txt"));
        FolderContents contents;
        contents.setKeepRows(true);
        contents.setLocation(url);
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QCOMPARE(contents.count(), 1);

        KCoreDirLister watcher;
        if (watched) {
            watcher.setAutoErrorHandlingEnabled(false);
            QVERIFY(watcher.openUrl(url));
            QTRY_VERIFY(watcher.isFinished());
        }
        contents.setActive(false);
        QVERIFY(QFile::remove(owned.filePath("folder/original.txt")));
        QVERIFY(QDir().rmdir(root));
        if (waitForRemoval)
            QTRY_VERIFY(watcher.rootItem().isNull());

        contents.setActive(true);
        QTRY_VERIFY_WITH_TIMEOUT(!contents.error().isEmpty(), 2000);
        QVERIFY(!contents.loading());
        QVERIFY(!contents.ready());
        QCOMPARE(contents.count(), 0);
        contents.setActive(false);

        // A new directory at the same URL must get a fresh listing.
        QVERIFY(QDir().mkdir(root));
        write(owned.filePath("folder/replacement.txt"));
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QVERIFY(contents.error().isEmpty());
        QCOMPARE(contents.count(), 1);
        QCOMPARE(contents.get(0).value("entryName").toString(), "replacement.txt");
        contents.setActive(false);
    }
    void closedUnretainedFolderClearsRowsAndReopens() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        write(owned.filePath("a.txt"));
        write(owned.filePath("b.txt"));

        FolderContents contents;
        contents.setKeepRows(false);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QCOMPARE(contents.count(), 2);

        // Closing in Never mode releases rows after the event loop turns.
        contents.setActive(false);
        QTRY_COMPARE(contents.count(), 0);
        QVERIFY(!contents.ready());

        // Immediate reopen cancels a queued clear and lists cleanly again.
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QCOMPARE(contents.count(), 2);

        // Switching from kept to unretained while closed drops the retained rows.
        contents.setKeepRows(true);
        contents.setActive(false);
        QCOMPARE(contents.count(), 2);
        contents.setKeepRows(false);
        QTRY_COMPARE(contents.count(), 0);
    }
    // A kept folder reopens with its rows in place: no reset or removal, so the
    // views keep their delegates, and changes made while closed still arrive.
    void keptRowsReopenWithoutResetAndCatchUp() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        write(owned.filePath("a.txt"));
        write(owned.filePath("b.txt"));

        FolderContents contents;
        contents.setKeepRows(true);
        contents.setLocation(QUrl::fromLocalFile(owned.path()));
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QCOMPARE(contents.count(), 2);
        contents.setActive(false);

        write(owned.filePath("c.txt"));
        QSignalSpy resets(&contents, &QAbstractItemModel::modelReset);
        QSignalSpy removals(&contents, &QAbstractItemModel::rowsRemoved);
        contents.setActive(true);
        QVERIFY(contents.ready());
        QCOMPARE(contents.count(), 2);
        QTRY_COMPARE(contents.count(), 3);
        QTRY_VERIFY(!contents.loading());
        QVERIFY(contents.ready());
        QCOMPARE(resets.count(), 0);
        QCOMPARE(removals.count(), 0);
        contents.setActive(false);

        // Without keepRows a reopen lists the folder again from nothing.
        contents.setKeepRows(false);
        contents.setActive(true);
        QVERIFY(!contents.ready());
        QTRY_VERIFY(contents.ready());
        QCOMPARE(contents.count(), 3);
        contents.setActive(false);
    }
};
QTEST_MAIN(FolderContentsTest)
#include "folder_contents_test.moc"
