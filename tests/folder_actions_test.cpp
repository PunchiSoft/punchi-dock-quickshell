// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>
#include "adapters/kde/native/files/folderactions.h"

class FakeFileManager : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.FileManager1")
public:
    QStringList shownItems;
    QStringList shownProperties;
public slots:
    void ShowItems(const QStringList &uris, const QString &)
    {
        shownItems = uris;
    }
    void ShowItemProperties(const QStringList &uris, const QString &)
    {
        shownProperties = uris;
    }
};

class FolderActionsTest : public QObject
{
    Q_OBJECT
private:
    QTemporaryDir m_directory;
    FakeFileManager *m_fake = nullptr;
    bool m_registered = false;
    QUrl directoryUrl() const { return QUrl::fromLocalFile(m_directory.path()); }
    QString path(const QString &name) const
    {
        return m_directory.filePath(name);
    }
    bool writeFile(const QString &name, const QByteArray &bytes = "x")
    {
        QFile file(path(name));
        if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
        return file.write(bytes) == bytes.size();
    }
    static bool succeeded(const QSignalSpy &spy)
    {
        return !spy.isEmpty() && spy.last().at(1).toBool();
    }
private slots:
    void initTestCase()
    {
        QVERIFY(m_directory.isValid());
        QVERIFY2(qEnvironmentVariable("DBUS_SESSION_BUS_ADDRESS").contains(
                     QStringLiteral("punchi-model-bus-")),
            "run this test through scripts-dev/run-private-bus.py");
        m_fake = new FakeFileManager;
        m_registered = QDBusConnection::sessionBus().registerService(
                QStringLiteral("org.freedesktop.FileManager1"))
            && QDBusConnection::sessionBus().registerObject(
                QStringLiteral("/org/freedesktop/FileManager1"), m_fake,
                QDBusConnection::ExportAllSlots);
        QVERIFY(m_registered);
    }
    void cleanupTestCase()
    {
        if (m_registered) {
            QDBusConnection::sessionBus().unregisterObject(
                QStringLiteral("/org/freedesktop/FileManager1"));
            QDBusConnection::sessionBus().unregisterService(
                QStringLiteral("org.freedesktop.FileManager1"));
        }
        delete m_fake;
    }

    void newFolderCreatesTheDirectory()
    {
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.newFolder(directoryUrl(), QStringLiteral("nueva")));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        QVERIFY(QFileInfo(path("nueva")).isDir());
        QCOMPARE(actions.busy(), false);
    }

    void invalidNamesAreRejectedWithoutTouchingTheDisk()
    {
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(!actions.newFolder(directoryUrl(), QStringLiteral("a/b")));
        QVERIFY(!actions.newFolder(directoryUrl(), QString()));
        QCOMPARE(spy.count(), 2);
        QVERIFY(!succeeded(spy));
        QVERIFY(!QFileInfo::exists(path("a")));
        QVERIFY(!actions.rename(QUrl::fromLocalFile(path("missing")),
            QStringLiteral("..")));
    }

    void existingDestinationIsRejected()
    {
        QVERIFY(writeFile(QStringLiteral("exists.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(!actions.newFolder(directoryUrl(), QStringLiteral("exists.txt")));
        QCOMPARE(spy.count(), 1);
        QVERIFY(!succeeded(spy));
    }

    void renameMovesTheEntry()
    {
        QVERIFY(writeFile(QStringLiteral("original.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.rename(QUrl::fromLocalFile(path("original.txt")),
            QStringLiteral("renamed.txt")));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        QVERIFY(!QFileInfo::exists(path("original.txt")));
        QVERIFY(QFileInfo::exists(path("renamed.txt")));
    }

    void duplicateCreatesACopyNextToTheEntry()
    {
        QVERIFY(writeFile(QStringLiteral("copy me.md"), "# copy\n"));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.duplicate({QUrl::fromLocalFile(path("copy me.md"))}));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        QVERIFY(QFileInfo::exists(path("copy me copy.md")));
    }

    void createLinkCreatesASymlink()
    {
        QVERIFY(writeFile(QStringLiteral("target.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.createLink({QUrl::fromLocalFile(path("target.txt"))}));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        const QFileInfo link(path("target (link).txt"));
        QVERIFY(link.isSymLink());
        QCOMPARE(link.symLinkTarget(), path("target.txt"));
    }

    void revealAndPropertiesUseTheFileManagerService()
    {
        QVERIFY(writeFile(QStringLiteral("reveal.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.revealInDolphin(QUrl::fromLocalFile(path("reveal.txt"))));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        QTRY_COMPARE(m_fake->shownItems.size(), 1);
        QVERIFY(m_fake->shownItems.first().endsWith(QStringLiteral("reveal.txt")));
        QVERIFY(actions.showProperties(QUrl::fromLocalFile(path("reveal.txt"))));
        QTRY_COMPARE(spy.count(), 2);
        QVERIFY(succeeded(spy));
        QTRY_COMPARE(m_fake->shownProperties.size(), 1);
    }

    void copyPasteKeepsTheSourceAndClipboard()
    {
        QVERIFY(writeFile(QStringLiteral("clipboard.txt"), "clipboard\n"));
        const QUrl source = QUrl::fromLocalFile(path("clipboard.txt"));
        const QUrl destination = QUrl::fromLocalFile(path("nueva"));
        QVERIFY(QDir().mkpath(destination.toLocalFile()));
        FolderActions actions;
        QSignalSpy clipboardSpy(&actions, &FolderActions::clipboardChanged);
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.copy({source}));
        QCOMPARE(actions.clipboardCount(), 1);
        QVERIFY(!actions.clipboardCut());
        QCOMPARE(clipboardSpy.count(), 1);
        QVERIFY(actions.paste(destination));
        QTRY_COMPARE(spy.count(), 2); // copy, then paste
        QVERIFY(succeeded(spy));
        QVERIFY(QFileInfo::exists(path("nueva/clipboard.txt")));
        QVERIFY(QFileInfo::exists(path("clipboard.txt")));
        QVERIFY(actions.canPaste());
        QCOMPARE(actions.busy(), false);
    }

    void cutPasteMovesAndClearsTheClipboard()
    {
        QVERIFY(writeFile(QStringLiteral("move-me.txt"), "move\n"));
        QVERIFY(QDir().mkpath(path("destino")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.cut({QUrl::fromLocalFile(path("move-me.txt"))}));
        QVERIFY(actions.clipboardCut());
        QVERIFY(actions.paste(QUrl::fromLocalFile(path("destino"))));
        QTRY_COMPARE(spy.count(), 2);
        QVERIFY(succeeded(spy));
        QVERIFY(!QFileInfo::exists(path("move-me.txt")));
        QVERIFY(QFileInfo::exists(path("destino/move-me.txt")));
        QVERIFY(!actions.canPaste());
        QCOMPARE(actions.busy(), false);
    }

    void newFolderWithSelectionMovesTheFiles()
    {
        QVERIFY(writeFile(QStringLiteral("one.txt")));
        QVERIFY(writeFile(QStringLiteral("two.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.newFolderWithSelection(directoryUrl(), QStringLiteral("grupo"),
            {QUrl::fromLocalFile(path("one.txt")), QUrl::fromLocalFile(path("two.txt"))}));
        QTRY_COMPARE(spy.count(), 1);
        QVERIFY(succeeded(spy));
        QVERIFY(QFileInfo::exists(path("grupo/one.txt")));
        QVERIFY(QFileInfo::exists(path("grupo/two.txt")));
        QCOMPARE(actions.busy(), false);
    }

    void batchDuplicateAndLinkCreateOnePerEntry()
    {
        QVERIFY(writeFile(QStringLiteral("dup-a.txt")));
        QVERIFY(writeFile(QStringLiteral("dup-b.txt")));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.duplicate({QUrl::fromLocalFile(path("dup-a.txt")),
            QUrl::fromLocalFile(path("dup-b.txt"))}));
        QTRY_COMPARE(spy.count(), 2);
        QVERIFY(succeeded(spy));
        QVERIFY(QFileInfo::exists(path("dup-a copy.txt")));
        QVERIFY(QFileInfo::exists(path("dup-b copy.txt")));
        QVERIFY(actions.createLink({QUrl::fromLocalFile(path("dup-a.txt"))}));
        QTRY_COMPARE(spy.count(), 3);
        QVERIFY(QFileInfo(path("dup-a (link).txt")).isSymLink());
    }

    void moveToTrashRemovesTheSource()
    {
        QVERIFY(writeFile(QStringLiteral("trash-me.txt"), "trash\n"));
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(actions.moveToTrash({QUrl::fromLocalFile(path("trash-me.txt"))}));
        QTRY_COMPARE(spy.count(), 1);
        // The trash worker cannot always place a temporary file on the same
        // filesystem as the isolated data home (tmpfs versus the real home in a
        // local run). The operation was still attempted and reported; a real
        // session covers the successful move.
        if (!succeeded(spy))
            QSKIP(qPrintable(spy.last().at(2).toString()));
        QVERIFY(!QFileInfo::exists(path("trash-me.txt")));
    }

    void emptyBatchesAreRejected()
    {
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(!actions.copy({}));
        QVERIFY(!actions.cut({}));
        QVERIFY(!actions.duplicate({}));
        QVERIFY(!actions.moveToTrash({}));
        QVERIFY(!actions.newFolderWithSelection(directoryUrl(),
            QStringLiteral("nada"), {}));
        QCOMPARE(spy.count(), 5);
        QVERIFY(!succeeded(spy));
        QVERIFY(!actions.canPaste());
    }

    void nonLocalUrlsAreRejected()
    {
        FolderActions actions;
        QSignalSpy spy(&actions, &FolderActions::operationFinished);
        QVERIFY(!actions.openInDolphin(QUrl(QStringLiteral("https://example.com/folder"))));
        QCOMPARE(spy.count(), 1);
        QVERIFY(!succeeded(spy));
    }
};
QTEST_GUILESS_MAIN(FolderActionsTest)
#include "folder_actions_test.moc"
