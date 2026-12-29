// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusConnection>
#include <QFile>
#include <QTemporaryDir>
#include <QtTest>

#include "adapters/kde/native/desktop/kdetoollauncher.h"

class MockSpectacleObject : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.Spectacle")
public:
    QList<int> rectangularRegionCalls;
    QList<int> recordRegionCalls;

public slots:
    Q_SCRIPTABLE void RectangularRegion(int includeMousePointer)
    {
        rectangularRegionCalls.append(includeMousePointer);
    }
    Q_SCRIPTABLE void RecordRegion(int includeMousePointer)
    {
        recordRegionCalls.append(includeMousePointer);
    }
};

class MockKScreenOsdObject : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kscreen.osdService")
public:
    int showActionSelectorCalls = 0;

public slots:
    Q_SCRIPTABLE void showActionSelector()
    {
        ++showActionSelectorCalls;
    }
};

class KdeToolLauncherTest : public QObject
{
    Q_OBJECT
private slots:
    void screenCaptureUnavailableWhenSpectacleMissing();
    void launchScreenCaptureUsesCliFallbackWhenDbusAbsent();
    void launchScreenCaptureUsesDbusWhenSpectacleRegistered();
    void launchDisplayOsdCallsShowActionSelectorWhenRegistered();
    void allowsExpectedSettingsModulesAndWeatherLaunchers();
    void readsKwinEffectEnabledAndRejectsUnknownShortcuts();
    void resolvesLocalWallpaperUrlsAndRejectsRemote();
    void supportsAndLaunchesKwinTabBoxModule();
};

void KdeToolLauncherTest::screenCaptureUnavailableWhenSpectacleMissing()
{
    const QByteArray oldPath = qgetenv("PATH");
    QTemporaryDir emptyDir;
    QVERIFY(emptyDir.isValid());
    qputenv("PATH", emptyDir.path().toUtf8());

    KdeToolLauncher launcher;
    QCOMPARE(launcher.screenCaptureAvailable(), false);
    QCOMPARE(launcher.launchScreenCapture(false), false);
    QCOMPARE(launcher.launchScreenCapture(true), false);

    qputenv("PATH", oldPath);
}

void KdeToolLauncherTest::launchScreenCaptureUsesCliFallbackWhenDbusAbsent()
{
    const QByteArray oldPath = qgetenv("PATH");
    QTemporaryDir binDir;
    QVERIFY(binDir.isValid());
    const QString argsFile = binDir.filePath(QStringLiteral("args.log"));
    const QString scriptPath = binDir.filePath(QStringLiteral("spectacle"));
    QFile script(scriptPath);
    QVERIFY(script.open(QIODevice::WriteOnly | QIODevice::Truncate));
    script.write("#!/bin/sh\nprintf '%s\\n' \"$*\" >> \"");
    script.write(argsFile.toUtf8());
    script.write("\"\n");
    script.close();
    QVERIFY(script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));

    qputenv("PATH", binDir.path().toUtf8());
    KdeToolLauncher launcher;
    QCOMPARE(launcher.screenCaptureAvailable(), true);
    QVERIFY(launcher.launchScreenCapture(false));
    QVERIFY(launcher.launchScreenCapture(true));

    QFile log(argsFile);
    QTRY_VERIFY(log.exists());
    QList<QByteArray> lines;
    QTRY_VERIFY([&]() {
        if (!log.open(QIODevice::ReadOnly)) return false;
        lines = log.readAll().split('\n');
        log.close();
        lines.removeAll(QByteArray());
        return lines.size() == 2;
    }());
    QCOMPARE(QString::fromUtf8(lines.at(0)), QStringLiteral("--region"));
    QCOMPARE(QString::fromUtf8(lines.at(1)), QStringLiteral("--record region"));

    qputenv("PATH", oldPath);
}

void KdeToolLauncherTest::launchScreenCaptureUsesDbusWhenSpectacleRegistered()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    MockSpectacleObject spectacle;
    QVERIFY(bus.registerService(QStringLiteral("org.kde.Spectacle")));
    QVERIFY(bus.registerObject(QStringLiteral("/"), &spectacle, QDBusConnection::ExportAllSlots));

    KdeToolLauncher launcher;
    QVERIFY(launcher.launchScreenCapture(false));
    QTRY_COMPARE(spectacle.rectangularRegionCalls.size(), 1);
    QCOMPARE(spectacle.rectangularRegionCalls.first(), -1);

    QVERIFY(launcher.launchScreenCapture(true));
    QTRY_COMPARE(spectacle.recordRegionCalls.size(), 1);
    QCOMPARE(spectacle.recordRegionCalls.first(), -1);

    bus.unregisterObject(QStringLiteral("/"));
    bus.unregisterService(QStringLiteral("org.kde.Spectacle"));
}

void KdeToolLauncherTest::launchDisplayOsdCallsShowActionSelectorWhenRegistered()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());
    MockKScreenOsdObject osd;
    QVERIFY(bus.registerService(QStringLiteral("org.kde.kscreen.osdService")));
    QVERIFY(bus.registerObject(QStringLiteral("/org/kde/kscreen/osdService"), &osd, QDBusConnection::ExportAllSlots));

    KdeToolLauncher launcher;
    QCOMPARE(launcher.displayOsdAvailable(), true);
    QVERIFY(launcher.launchDisplayOsd());
    QTRY_COMPARE(osd.showActionSelectorCalls, 1);

    bus.unregisterObject(QStringLiteral("/org/kde/kscreen/osdService"));
    bus.unregisterService(QStringLiteral("org.kde.kscreen.osdService"));
}

void KdeToolLauncherTest::allowsExpectedSettingsModulesAndWeatherLaunchers()
{
    KdeToolLauncher launcher;
    QCOMPARE(launcher.settingsModuleSupported(QStringLiteral("kcm_powerdevilprofilesconfig")), true);
    QCOMPARE(launcher.settingsModuleSupported(QStringLiteral("kcm_energyinfo")), true);
    QCOMPARE(launcher.settingsModuleSupported(QStringLiteral("kcm_clock")), true);
    QCOMPARE(launcher.settingsModuleSupported(QStringLiteral("kcm_regionandlang")), true);
    QCOMPARE(launcher.settingsModuleSupported(QStringLiteral("kcm_nonexistent")), false);
    QCOMPARE(launcher.openSettingsModule(QStringLiteral("kcm_nonexistent")), false);

    const QByteArray oldPath = qgetenv("PATH");
    QTemporaryDir binDir;
    QVERIFY(binDir.isValid());
    const QString argsFile = binDir.filePath(QStringLiteral("plasmaweather.log"));
    const QString scriptPath = binDir.filePath(QStringLiteral("plasmawindowed"));
    QFile script(scriptPath);
    QVERIFY(script.open(QIODevice::WriteOnly | QIODevice::Truncate));
    script.write("#!/bin/sh\nprintf '%s\\n' \"$*\" >> \"");
    script.write(argsFile.toUtf8());
    script.write("\"\n");
    script.close();
    QVERIFY(script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));

    qputenv("PATH", binDir.path().toUtf8());
    QCOMPARE(launcher.plasmaWeatherAvailable(), true);
    QCOMPARE(launcher.kweatherAvailable(), false);
    QCOMPARE(launcher.launchKWeather(), false);
    QVERIFY(launcher.launchPlasmaWeather());

    QFile log(argsFile);
    QTRY_VERIFY(log.exists());
    QList<QByteArray> lines;
    QTRY_VERIFY([&]() {
        if (!log.open(QIODevice::ReadOnly)) return false;
        lines = log.readAll().split('\n');
        log.close();
        lines.removeAll(QByteArray());
        return lines.size() == 1;
    }());
    QCOMPARE(QString::fromUtf8(lines.at(0)), QStringLiteral("org.kde.plasma.weather"));
    qputenv("PATH", oldPath);
}

void KdeToolLauncherTest::readsKwinEffectEnabledAndRejectsUnknownShortcuts()
{
    KdeToolLauncher launcher;
    QVERIFY(launcher.settingsModuleSupported(QStringLiteral("kcm_kwin_virtualdesktops")));
    QVERIFY(launcher.settingsModuleSupported(QStringLiteral("kcm_keyboard")));
    QCOMPARE(launcher.invokeKwinShortcut(QStringLiteral("UnknownAction")), false);

    const QByteArray oldConfigHome = qgetenv("XDG_CONFIG_HOME");
    QTemporaryDir configDir;
    QVERIFY(configDir.isValid());
    QFile kwinrc(configDir.filePath(QStringLiteral("kwinrc")));
    QVERIFY(kwinrc.open(QIODevice::WriteOnly | QIODevice::Truncate));
    kwinrc.write("[Plugins]\ncubeEnabled=true\noverviewEnabled=false\n");
    kwinrc.close();

    qputenv("XDG_CONFIG_HOME", configDir.path().toUtf8());
    QCOMPARE(launcher.kwinEffectEnabled(QStringLiteral("cube")), true);
    QCOMPARE(launcher.kwinEffectEnabled(QStringLiteral("overview")), false);
    QCOMPARE(launcher.kwinEffectEnabled(QStringLiteral("unknown")), false);

    if (oldConfigHome.isEmpty()) qunsetenv("XDG_CONFIG_HOME");
    else qputenv("XDG_CONFIG_HOME", oldConfigHome);
}

void KdeToolLauncherTest::resolvesLocalWallpaperUrlsAndRejectsRemote()
{
    const QByteArray oldConfigHome = qgetenv("XDG_CONFIG_HOME");
    QTemporaryDir configDir;
    QVERIFY(configDir.isValid());

    const QString directFile = configDir.filePath(QStringLiteral("screen0.png"));
    QFile img0(directFile);
    QVERIFY(img0.open(QIODevice::WriteOnly | QIODevice::Truncate));
    img0.write("png");
    img0.close();

    QDir pkgDir(configDir.filePath(QStringLiteral("pkg")));
    QVERIFY(pkgDir.mkpath(QStringLiteral("contents/images")));
    QVERIFY(pkgDir.mkpath(QStringLiteral("contents/images_dark")));
    const QString pkgLight = pkgDir.filePath(QStringLiteral("contents/images/1920x1080.png"));
    const QString pkgDark = pkgDir.filePath(QStringLiteral("contents/images_dark/1920x1080.png"));
    for (const QString &p : {pkgLight, pkgDark}) {
        QFile f(p);
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write("png");
        f.close();
    }

    QFile appletsRc(configDir.filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc")));
    QVERIFY(appletsRc.open(QIODevice::WriteOnly | QIODevice::Truncate));
    appletsRc.write(
        "[Containments][10]\n"
        "activityId=act1\n"
        "lastScreen=0\n"
        "plugin=org.kde.desktopcontainment\n"
        "wallpaperplugin=org.kde.image\n\n"
        "[Containments][10][Wallpaper][org.kde.image][General]\n"
        "Image=file://" + directFile.toUtf8() + "\n\n"
        "[Containments][20]\n"
        "activityId=act1\n"
        "lastScreen=1\n"
        "plugin=org.kde.plasma.folder\n"
        "wallpaperplugin=org.kde.image\n\n"
        "[Containments][20][Wallpaper][org.kde.image][General]\n"
        "Image=file://" + pkgDir.path().toUtf8() + "/\n\n"
        "[Containments][30]\n"
        "activityId=act1\n"
        "lastScreen=2\n"
        "plugin=org.kde.desktopcontainment\n"
        "wallpaperplugin=org.kde.image\n\n"
        "[Containments][30][Wallpaper][org.kde.image][General]\n"
        "Image=https://example.com/evil.png\n"
    );
    appletsRc.close();

    qputenv("XDG_CONFIG_HOME", configDir.path().toUtf8());
    KdeToolLauncher launcher;
    QCOMPARE(launcher.desktopWallpaperUrl(0, true), QUrl::fromLocalFile(QFileInfo(directFile).canonicalFilePath()).toString());
    QCOMPARE(launcher.desktopWallpaperUrl(1, true), QUrl::fromLocalFile(QFileInfo(pkgDark).canonicalFilePath()).toString());
    QCOMPARE(launcher.desktopWallpaperUrl(1, false), QUrl::fromLocalFile(QFileInfo(pkgLight).canonicalFilePath()).toString());
    QCOMPARE(launcher.desktopWallpaperUrl(2, true), QUrl::fromLocalFile(QFileInfo(directFile).canonicalFilePath()).toString());

    if (oldConfigHome.isEmpty()) qunsetenv("XDG_CONFIG_HOME");
    else qputenv("XDG_CONFIG_HOME", oldConfigHome);
}

void KdeToolLauncherTest::supportsAndLaunchesKwinTabBoxModule()
{
    KdeToolLauncher launcher;
    QVERIFY(launcher.settingsModuleSupported(QStringLiteral("kcm_kwintabbox")));

    const QByteArray oldPath = qgetenv("PATH");
    QTemporaryDir emptyDir;
    QVERIFY(emptyDir.isValid());
    qputenv("PATH", emptyDir.path().toUtf8());
    QCOMPARE(launcher.settingsModuleAvailable(QStringLiteral("kcm_kwintabbox")), false);

    QTemporaryDir binDir;
    QVERIFY(binDir.isValid());
    const QString argsFile = binDir.filePath(QStringLiteral("kcmshell.log"));
    const QString scriptPath = binDir.filePath(QStringLiteral("kcmshell6"));
    QFile script(scriptPath);
    QVERIFY(script.open(QIODevice::WriteOnly | QIODevice::Truncate));
    script.write("#!/bin/sh\nprintf '%s\\n' \"$*\" >> \"");
    script.write(argsFile.toUtf8());
    script.write("\"\n");
    script.close();
    QVERIFY(script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));

    qputenv("PATH", binDir.path().toUtf8());
    QCOMPARE(launcher.settingsModuleAvailable(QStringLiteral("kcm_kwintabbox")), true);
    QVERIFY(launcher.openSettingsModule(QStringLiteral("kcm_kwintabbox")));

    QFile log(argsFile);
    QTRY_VERIFY(log.exists());
    QList<QByteArray> lines;
    QTRY_VERIFY([&]() {
        if (!log.open(QIODevice::ReadOnly)) return false;
        lines = log.readAll().split('\n');
        log.close();
        lines.removeAll(QByteArray());
        return lines.size() == 1;
    }());
    QCOMPARE(QString::fromUtf8(lines.at(0)), QStringLiteral("kcm_kwintabbox"));
    qputenv("PATH", oldPath);
}

QTEST_MAIN(KdeToolLauncherTest)
#include "kde_tool_launcher_test.moc"
