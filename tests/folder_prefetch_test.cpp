// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <KCoreDirLister>
#include <QElapsedTimer>
#include <QFile>
#include <QTemporaryDir>
#include "adapters/kde/native/files/foldercontents.h"
#include "adapters/kde/native/files/folderprefetch.h"

class FolderPrefetchTest : public QObject {
    Q_OBJECT
    static void write(const QString &path) {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QVERIFY(file.write("Owned fixture.\n") > 0);
    }
    static QVariantMap container(const QString &id, const QString &path,
                                 const QString &memoryMode = QStringLiteral("startup")) {
        return {{QStringLiteral("id"), id}, {QStringLiteral("path"), path},
                {QStringLiteral("memoryMode"), memoryMode}};
    }
    static qint64 openUntilReady(const QUrl &url, int expected) {
        FolderContents contents;
        contents.setLocation(url);
        QElapsedTimer timer;
        timer.start();
        contents.setActive(true);
        if (!QTest::qWaitFor([&] { return contents.ready() && contents.count() == expected; }, 20000)) return -1;
        const qint64 elapsed = timer.elapsed();
        contents.setActive(false);
        return elapsed;
    }
private slots:
    void resolvesContainersLikeTheFolderPopup() {
        QCOMPARE(FolderPrefetch::locationFor(container("home", "")),
            QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::HomeLocation)));
        QCOMPARE(FolderPrefetch::locationFor(container("downloads", "")),
            QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)));
        QCOMPARE(FolderPrefetch::locationFor(container("folder-1", "/tmp/a/../b")), QUrl::fromLocalFile("/tmp/b"));
        QVERIFY(FolderPrefetch::locationFor(container("folder-1", "relative/path")).isEmpty());
    }
    void holdsEachFolderOnlyAsItsMemoryModeAsks() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const QString never = owned.filePath("never");
        const QString unset = owned.filePath("unset");
        const QString opened = owned.filePath("opened");
        const QString startup = owned.filePath("startup");
        for (const auto &path : {never, unset, opened, startup}) QVERIFY(QDir().mkpath(path));
        QVariantMap unsetContainer = container("folder-2", unset);
        unsetContainer.remove(QStringLiteral("memoryMode"));
        QVariantList containers{container("folder-1", never, "none"), unsetContainer,
                                container("folder-3", opened, "afterOpen"),
                                container("folder-4", startup, "startup")};
        FolderPrefetch prefetch;
        prefetch.setDelay(200);
        prefetch.setContainers(containers);
        prefetch.setActive(true);
        // Only the startup folder is listed, and only after the delay.
        QVERIFY(prefetch.heldLocations().isEmpty());
        QTRY_COMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(startup)});
        QTest::qWait(300);
        QCOMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(startup)});

        // Opening holds an "afterOpen" folder; "none" and no mode never do.
        prefetch.noteOpened(containers.at(0).toMap());
        prefetch.noteOpened(unsetContainer);
        QCOMPARE(prefetch.heldLocations().size(), 1);
        prefetch.noteOpened(containers.at(2).toMap());
        QCOMPARE(prefetch.heldLocations().size(), 2);
        QVERIFY(prefetch.heldLocations().contains(QUrl::fromLocalFile(opened)));

        // "none" releases it; back to "afterOpen" holds it without reopening.
        containers[2] = container("folder-3", opened, "none");
        prefetch.setContainers(containers);
        QVERIFY(!prefetch.heldLocations().contains(QUrl::fromLocalFile(opened)));
        containers[2] = container("folder-3", opened, "afterOpen");
        prefetch.setContainers(containers);
        QVERIFY(prefetch.heldLocations().contains(QUrl::fromLocalFile(opened)));
    }
    void startupFolderOpenedBeforeTheDelayIsHeldAtOnce() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const QVariantMap entry = container("folder-1", owned.path(), "startup");
        FolderPrefetch prefetch;
        prefetch.setDelay(60000);
        prefetch.setContainers({entry});
        prefetch.setActive(true);
        QVERIFY(prefetch.heldLocations().isEmpty());
        prefetch.noteOpened(entry);
        QCOMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(owned.path())});
    }
    void waitsForTheDelayAndHoldsBoundedLocalFolders() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        QVariantList containers;
        for (int index = 0; index < FolderPrefetch::MaximumLocations + 2; ++index) {
            const QString path = owned.filePath(QStringLiteral("dir-%1").arg(index));
            QVERIFY(QDir().mkpath(path));
            containers.append(container(QStringLiteral("folder-%1").arg(index), path));
        }
        // A duplicate and an unusable path never take a slot.
        containers.prepend(container("folder-x", "relative/path"));
        containers.insert(1, containers.at(1));
        FolderPrefetch prefetch;
        prefetch.setDelay(200);
        prefetch.setContainers(containers);
        prefetch.setActive(true);
        QVERIFY(prefetch.heldLocations().isEmpty());
        QTRY_COMPARE(prefetch.heldLocations().size(), FolderPrefetch::MaximumLocations);
        for (int index = 0; index < FolderPrefetch::MaximumLocations; ++index)
            QVERIFY(prefetch.heldLocations().contains(
                QUrl::fromLocalFile(owned.filePath(QStringLiteral("dir-%1").arg(index)))));

        // Removing a container releases its folder; deactivating releases all.
        containers.removeAt(1);
        containers.removeAt(1);
        prefetch.setContainers(containers);
        QVERIFY(!prefetch.heldLocations().contains(QUrl::fromLocalFile(owned.filePath("dir-0"))));
        QCOMPARE(prefetch.heldLocations().size(), FolderPrefetch::MaximumLocations);
        prefetch.setActive(false);
        QVERIFY(prefetch.heldLocations().isEmpty());
        prefetch.setActive(true);
        QCOMPARE(prefetch.heldLocations().size(), FolderPrefetch::MaximumLocations);
    }
    void dropsMissingFoldersAndFoldersPastTheCeiling() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const QString large = owned.filePath("large");
        QVERIFY(QDir().mkpath(large));
        for (int index = 0; index <= FolderContents::MaximumEntries; ++index)
            write(large + QStringLiteral("/entry-%1.txt").arg(index));
        const QString small = owned.filePath("small");
        QVERIFY(QDir().mkpath(small));
        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers({container("folder-1", owned.filePath("missing")),
                                container("folder-2", large), container("folder-3", small)});
        prefetch.setActive(true);
        QTRY_COMPARE_WITH_TIMEOUT(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(small)}, 30000);
    }
    void openingOneContainerDoesNotOptInAnotherAtTheSamePath() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const auto never = container("first", owned.path(), "none");
        const auto onOpen = container("second", owned.path(), "afterOpen");
        FolderPrefetch prefetch;
        prefetch.setContainers({never, onOpen});
        prefetch.setActive(true);
        prefetch.noteOpened(never);
        QVERIFY(prefetch.heldLocations().isEmpty());
        prefetch.noteOpened(onOpen);
        QCOMPARE(prefetch.heldLocations().size(), 1);
        prefetch.setContainers({never});
        prefetch.setContainers({never, onOpen});
        QVERIFY(prefetch.heldLocations().isEmpty());
        prefetch.noteOpened(onOpen);
        prefetch.setContainers({container("second", owned.filePath("other"), "afterOpen")});
        prefetch.setContainers({onOpen});
        QVERIFY(prefetch.heldLocations().isEmpty());
    }
    void anObsoleteCheckCannotRetainAnUnpinnedRoot() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const auto first = container("first", owned.path(), "afterOpen");
        const auto secondPath = owned.filePath("next");
        QVERIFY(QDir().mkpath(secondPath));
        const auto second = container("second", secondPath, "afterOpen");
        FolderPrefetch prefetch;
        prefetch.setActive(true);
        prefetch.setContainers({first});
        prefetch.noteOpened(first);
        prefetch.setContainers({second});
        prefetch.noteOpened(second);
        QTRY_COMPARE(prefetch.readyContainerIds(), QStringList({"second"}));
        QCOMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(secondPath)});
        prefetch.setActive(false);
        QVERIFY(prefetch.readyContainerIds().isEmpty());
        prefetch.setActive(true);
        QVERIFY(prefetch.heldLocations().isEmpty());
    }
    void hiddenEntriesCountTowardsTheLimit() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        write(owned.filePath("visible"));
        for (int i = 0; i < FolderContents::MaximumEntries; ++i)
            write(owned.filePath(QStringLiteral(".hidden-%1").arg(i)));
        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers({container("hidden", owned.path())});
        QSignalSpy changes(&prefetch, &FolderPrefetch::heldLocationsChanged);
        prefetch.setActive(true);
        QTRY_VERIFY(changes.count() >= 2 && prefetch.heldLocations().isEmpty());
    }
    void sharedBudgetIncludesGrowthWhileClosed() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const auto first = owned.filePath("first");
        const auto second = owned.filePath("second");
        const auto last = owned.filePath("last");
        for (const auto &path : {first, second, last}) QVERIFY(QDir().mkpath(path));
        for (int i = 0; i < FolderContents::MaximumEntries - 1; ++i)
            write(first + QStringLiteral("/entry-%1").arg(i));
        write(second + "/visible");
        write(last + "/extra");

        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers({container("first", first), container("second", second),
                                container("last", last)});
        prefetch.setActive(true);
        QTRY_COMPARE(prefetch.readyContainerIds(), QStringList({"first", "second"}));
        QTRY_COMPARE(prefetch.heldLocations().size(), 2);
        QVERIFY(!prefetch.heldLocations().contains(QUrl::fromLocalFile(last)));
        write(second + "/.hidden");
        QTRY_COMPARE(prefetch.readyContainerIds(), QStringList({"first"}));
        QCOMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(first)});
    }
    void deletedRootMakesRoomForTheNextFolder() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        QVariantList folders;
        for (int i = 0; i <= FolderPrefetch::MaximumLocations; ++i) {
            const QString name = QStringLiteral("dir-%1").arg(i);
            QVERIFY(QDir().mkpath(owned.filePath(name)));
            folders.append(container(name, owned.filePath(name)));
        }
        write(owned.filePath("dir-0/entry"));
        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers(folders);
        prefetch.setActive(true);
        const auto file = QUrl::fromLocalFile(owned.filePath("dir-0/entry"));
        QTRY_VERIFY(!KCoreDirLister::cachedItemForUrl(file).isNull());
        QVERIFY(QFile::remove(file.toLocalFile()));
        QVERIFY(QDir().rmdir(owned.filePath("dir-0")));
        QTRY_VERIFY(prefetch.readyContainerIds().contains("dir-4"));
        QVERIFY(prefetch.heldLocations().contains(QUrl::fromLocalFile(owned.filePath("dir-4"))));
        QVERIFY(!prefetch.heldLocations().contains(QUrl::fromLocalFile(owned.filePath("dir-0"))));
    }
    void prefetchedFolderOpensFromMemoryAndStaysCurrent() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const int files = 3000;
        const QString cold = owned.filePath("cold");
        const QString warm = owned.filePath("warm");
        for (const auto &path : {cold, warm}) {
            QVERIFY(QDir().mkpath(path));
            for (int index = 0; index < files; ++index)
                write(path + QStringLiteral("/entry-%1.txt").arg(index));
        }
        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers({container("folder-1", warm)});
        prefetch.setActive(true);
        QTRY_COMPARE(prefetch.readyContainerIds(), QStringList({"folder-1"}));
        const qint64 coldMs = openUntilReady(QUrl::fromLocalFile(cold), files);
        const qint64 warmMs = openUntilReady(QUrl::fromLocalFile(warm), files);
        QVERIFY(coldMs >= 0);
        QVERIFY(warmMs >= 0);
        qInfo("open %d entries: cold %lld ms, prefetched %lld ms", files, coldMs, warmMs);

        // Observe the update before a reopen could mask a broken watch.
        const auto added = QUrl::fromLocalFile(warm + QStringLiteral("/added-while-closed.txt"));
        write(added.toLocalFile());
        QTRY_VERIFY(!KCoreDirLister::cachedItemForUrl(added).isNull());
        FolderContents contents;
        contents.setLocation(QUrl::fromLocalFile(warm));
        contents.setActive(true);
        QTRY_VERIFY(contents.ready());
        QTRY_VERIFY(contents.indexOfUrl(QUrl::fromLocalFile(warm + "/added-while-closed.txt")) >= 0);
        contents.setActive(false);
    }
    void explicitReopenRecoversTransientlySkippedRoot() {
        QTemporaryDir owned;
        QVERIFY(owned.isValid());
        const QString path = owned.filePath("transient");
        const auto pin = QVariantMap{
            {QStringLiteral("id"), QStringLiteral("transient")},
            {QStringLiteral("path"), path},
            {QStringLiteral("memoryMode"), QStringLiteral("afterOpen")},
        };
        FolderPrefetch prefetch;
        prefetch.setDelay(0);
        prefetch.setContainers({pin});
        prefetch.setActive(true);

        // First open while the directory does not exist skips it without crashing.
        prefetch.noteOpened(pin);
        QTRY_VERIFY(prefetch.heldLocations().isEmpty());
        QVERIFY(prefetch.readyContainerIds().isEmpty());

        // Creating the folder does not trigger background polling by itself.
        QVERIFY(QDir().mkpath(path));
        write(path + QStringLiteral("/entry.txt"));
        QTest::qWait(150);
        QVERIFY(prefetch.readyContainerIds().isEmpty());

        // A second explicit open retries once and recovers into readyContainerIds.
        prefetch.noteOpened(pin);
        QTRY_COMPARE(prefetch.readyContainerIds(), QStringList({QStringLiteral("transient")}));
        QCOMPARE(prefetch.heldLocations(), QList<QUrl>{QUrl::fromLocalFile(path)});
    }
};
QTEST_MAIN(FolderPrefetchTest)
#include "folder_prefetch_test.moc"
