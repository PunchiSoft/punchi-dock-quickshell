// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusConnection>
#include <QFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include "adapters/kde/native/applications/desktoplauncher.h"

class FakeFileManager : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.FileManager1")
public:
    QStringList shown;
public slots:
    void ShowItems(const QStringList &uris, const QString &) { shown = uris; }
};

// Files dropped on a file manager are shown in their folder, never opened as one.
class DesktopLauncherDropTest : public QObject {
    Q_OBJECT
    QTemporaryDir m_owned;
    FakeFileManager m_manager;
    QString m_log;
    QUrl m_file, m_folder;

    static void write(const QString &path, const QByteArray &text) {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QCOMPARE(file.write(text), text.size());
    }
    void manager(const QString &name) {
        const QString applications = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + QStringLiteral("/applications");
        QVERIFY(QDir().mkpath(applications));
        write(applications + QLatin1Char('/') + name + QStringLiteral(".desktop"),
            "[Desktop Entry]\nType=Application\nName=Owned manager\nCategories=FileManager;\n"
            "MimeType=inode/directory;\nStartupNotify=false\nExec=/bin/sh "
            + m_owned.filePath(QStringLiteral("log.sh")).toUtf8() + " %U\n");
    }
    QStringList logged() const {
        QFile file(m_log);
        return file.open(QIODevice::ReadOnly)
            ? QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts) : QStringList();
    }
private slots:
    void initTestCase() {
        QVERIFY(m_owned.isValid());
        m_log = m_owned.filePath(QStringLiteral("log"));
        write(m_owned.filePath(QStringLiteral("log.sh")), "printf '%s\\n' \"$@\" > '" + m_log.toUtf8() + "'\n");
        QVERIFY(QDir(m_owned.path()).mkdir(QStringLiteral("folder")));
        write(m_owned.filePath(QStringLiteral("wallpaper.svg")), "<svg/>");
        m_file = QUrl::fromLocalFile(m_owned.filePath(QStringLiteral("wallpaper.svg")));
        m_folder = QUrl::fromLocalFile(m_owned.filePath(QStringLiteral("folder")));
        manager(QStringLiteral("punchi-default-manager"));
        manager(QStringLiteral("punchi-other-manager"));
        const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
        QVERIFY(QDir().mkpath(config));
        write(config + QStringLiteral("/mimeapps.list"),
            "[Default Applications]\ninode/directory=punchi-default-manager.desktop;\n");
        auto bus = QDBusConnection::sessionBus();
        QVERIFY(bus.registerObject(QStringLiteral("/org/freedesktop/FileManager1"), &m_manager,
            QDBusConnection::ExportAllSlots));
        QVERIFY(bus.registerService(QStringLiteral("org.freedesktop.FileManager1")));
    }
    void init() { m_manager.shown.clear(); QFile::remove(m_log); }

    void defaultManagerHighlightsFiles() {
        DesktopLauncher launcher;
        QSignalSpy finished(&launcher, &DesktopLauncher::launchFinished);
        QVERIFY(launcher.openUrls(QStringLiteral("punchi-default-manager"), {m_file}));
        QTRY_COMPARE(m_manager.shown, QStringList{m_file.toString()});
        QTRY_COMPARE(finished.count(), 1);
        QVERIFY(finished.first().at(1).toBool());
        QVERIFY(logged().isEmpty());
    }
    void foldersOpenDirectly() {
        DesktopLauncher launcher;
        QVERIFY(launcher.openUrls(QStringLiteral("punchi-default-manager"), {m_folder}));
        QTRY_COMPARE(logged(), QStringList{m_folder.toLocalFile()});
        QVERIFY(m_manager.shown.isEmpty());
    }
    void anotherManagerOpensTheContainingFolder() {
        DesktopLauncher launcher;
        QVERIFY(launcher.openUrls(QStringLiteral("punchi-other-manager"), {m_file}));
        QTRY_COMPARE(logged(), QStringList{m_owned.path()});
        QVERIFY(m_manager.shown.isEmpty());
    }
    void webAddressesAreRejected() {
        DesktopLauncher launcher;
        QVERIFY(!launcher.canOpenUrls(QStringLiteral("punchi-default-manager"),
            {QUrl(QStringLiteral("https://example.org/a.png"))}));
    }
};
QTEST_MAIN(DesktopLauncherDropTest)
#include "desktop_launcher_drop_test.moc"
