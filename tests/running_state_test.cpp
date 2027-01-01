// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QStandardItemModel>
#include <QDir>
#include <QImage>
#include <QPixmap>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QTemporaryDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QStandardPaths>
#include <KApplicationTrader>
#include <KSycoca>
#include <cstring>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/un.h>
#include <unistd.h>
#include "adapters/kde/window-state/snapshot.h"
#include "adapters/kde/window-state/desktoppreview.h"
#include "adapters/kde/native/applications/runningapplications.h"

class RunningStateTest : public QObject
{
    Q_OBJECT
private:
    static void write(const QString &path, const QByteArray &data) {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QSaveFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QCOMPARE(file.write(data), data.size());
        QVERIFY(file.commit());
    }
    static QString fixture(QTemporaryDir &directory) {
        const QString path = directory.filePath(QStringLiteral("observer.py"));
        write(path, "#!/usr/bin/python3\nimport pathlib,sys,select,time\n"
            "root=pathlib.Path(__file__).parent\nlast=None\n"
            "while True:\n"
            " if select.select([sys.stdin],[],[],0.02)[0] and sys.stdin.read(1)=='':\n"
            "  (root/'closed').write_text('EOF'); break\n"
            " current=(root/'state').read_bytes()\n"
            " if current!=last:\n"
            "  sys.stdout.buffer.write(current[:3]); sys.stdout.flush(); time.sleep(0.01)\n"
            "  sys.stdout.buffer.write(current[3:]); sys.stdout.flush(); last=current\n");
        QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
        return path;
    }
    // Prints the state file like fixture() and records every command it gets.
    static QString recorder(QTemporaryDir &directory) {
        const QString path = directory.filePath(QStringLiteral("recorder.py"));
        write(path, "#!/usr/bin/python3\nimport os,pathlib,select,sys\n"
            "root=pathlib.Path(__file__).parent\nlast=None\n"
            "with open(root/'starts','a') as f: f.write('x')\n"
            "while True:\n"
            " if (root/'die').exists(): (root/'die').unlink(); os._exit(2)\n"
            " current=(root/'state').read_bytes()\n"
            " if current!=last: sys.stdout.buffer.write(current); sys.stdout.flush(); last=current\n"
            " if select.select([0],[],[],0.02)[0]:\n"
            "  data=os.read(0,65536)\n"
            "  if not data: break\n"
            "  with open(root/'commands','ab') as f: f.write(data)\n");
        QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
        return path;
    }
    static QByteArray contents(const QTemporaryDir &directory, const QString &name) {
        QFile file(directory.filePath(name));
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    }
    // Replays the recorded commands the way the backend applies them.
    static QHash<QString, int> replayedIcons(const QByteArray &commands, int *longest = nullptr) {
        QHash<QString, int> icons;
        for (const auto &line : commands.split('\n')) {
            if (longest) *longest = qMax(*longest, int(line.size()));
            const auto command = QJsonDocument::fromJson(line).object();
            if (command.value(QStringLiteral("type")).toString() != QLatin1String("minimize-geometry")) continue;
            for (const auto id : command.value(QStringLiteral("removed")).toArray()) icons.remove(id.toString());
            for (const auto value : command.value(QStringLiteral("entries")).toArray()) {
                const auto entry = value.toObject();
                icons.insert(entry.value(QStringLiteral("desktopId")).toString(),
                    entry.value(QStringLiteral("x")).toInt());
            }
        }
        return icons;
    }
    static QVariantMap iconRect(const QString &id, int x) {
        return {{QStringLiteral("desktopId"), id}, {QStringLiteral("x"), x}, {QStringLiteral("y"), 700},
            {QStringLiteral("width"), 48}, {QStringLiteral("height"), 48}};
    }
    static int runBackend(const QString &argument) {
        QProcess process;
        process.start(QStringLiteral(PUNCHI_TEST_BACKEND), {argument});
        if (!process.waitForFinished(3000)) {
            process.kill();
            process.waitForFinished();
            return -1;
        }
        return process.exitCode();
    }
    static bool hasFileType(const QString &path, mode_t type) {
        struct stat info{};
        if (::lstat(QFile::encodeName(path).constData(), &info) != 0) return false;
        return (info.st_mode & S_IFMT) == type;
    }
private slots:
    void visibilityProjectionAndDesktopState() {
        QStandardItemModel model;
        model.setItemRoleNames({{Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "Geometry"},
            {Qt::UserRole + 3, "IsHidden"}, {Qt::UserRole + 4, "IsMinimized"}, {Qt::UserRole + 5, "SkipTaskbar"}});
        auto append = [&](QRect rect, bool hidden, bool minimized, bool helper) {
            auto item = new QStandardItem;
            item->setData(true, Qt::UserRole + 1); item->setData(rect, Qt::UserRole + 2);
            item->setData(hidden, Qt::UserRole + 3); item->setData(minimized, Qt::UserRole + 4);
            item->setData(helper, Qt::UserRole + 5); model.appendRow(item);
        };
        append(QRect(-1200, 800, 300, 100), false, false, false);
        append(QRect(-1200, 800, 300, 100), true, false, false);
        append(QRect(-1200, 800, 300, 100), false, true, false);
        append(QRect(-1200, 800, 300, 100), false, false, true);
        const auto snapshot = windowVisibilitySnapshot(&model, true, false);
        QCOMPARE(snapshot.value("rectangles").toArray().size(), 1);
        WindowVisibilityState visibility;
        visibility.accept(snapshot);
        QVERIFY(visibility.available());
        QVERIFY(visibility.overlaps(QRectF(-1200, 820, 480, 54)));
        QVERIFY(!visibility.overlaps(QRectF(1000, 820, 480, 54)));
        visibility.accept(windowVisibilitySnapshot(&model, true, true));
        QVERIFY(visibility.showingDesktop());
        QVERIFY(!visibility.overlaps(QRectF(-1200, 820, 480, 54)));
        model.item(0)->setData(QRect(), Qt::UserRole + 2);
        visibility.accept(windowVisibilitySnapshot(&model, true, false));
        QVERIFY(!visibility.available());
    }
    void activeWindowTokenTracksNormalWindows() {
        QStandardItemModel model;
        model.setItemRoleNames({
            {Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "Geometry"},
            {Qt::UserRole + 3, "IsHidden"}, {Qt::UserRole + 4, "IsMinimized"},
            {Qt::UserRole + 5, "SkipTaskbar"}, {Qt::UserRole + 6, "IsActive"},
            {Qt::UserRole + 7, "LastActivated"}, {Qt::UserRole + 8, "AppId"},
            {Qt::UserRole + 9, "WinIdList"}
        });
        auto append = [&](bool isWindow, bool skip, bool active, const QString &appId,
                const QStringList &winIds, qint64 msecs) {
            auto item = new QStandardItem;
            item->setData(isWindow, Qt::UserRole + 1);
            item->setData(QRect(0, 0, 800, 600), Qt::UserRole + 2);
            item->setData(false, Qt::UserRole + 3);
            item->setData(false, Qt::UserRole + 4);
            item->setData(skip, Qt::UserRole + 5);
            item->setData(active, Qt::UserRole + 6);
            item->setData(QDateTime::fromMSecsSinceEpoch(msecs), Qt::UserRole + 7);
            item->setData(appId, Qt::UserRole + 8);
            item->setData(winIds, Qt::UserRole + 9);
            model.appendRow(item);
        };
        // Non-normal active rows (helper / skip-taskbar) must not produce a token.
        append(false, false, true, "overlay.desktop", {"ov-1"}, 1000);
        append(true, true, true, "helper.desktop", {"hlp-1"}, 2000);
        WindowVisibilityState visibility;
        visibility.accept(windowVisibilitySnapshot(&model, true, false));
        QVERIFY(visibility.available());
        QCOMPARE(visibility.activeWindowToken(), QString());

        // Normal active window produces a stable token.
        append(true, false, true, "org.kde.dolphin.desktop", {"win-1"}, 3000);
        visibility.accept(windowVisibilitySnapshot(&model, true, false));
        const QString firstToken = visibility.activeWindowToken();
        QVERIFY(!firstToken.isEmpty());

        // Re-activating the same window updates LastActivated and changes the token.
        model.item(2)->setData(QDateTime::fromMSecsSinceEpoch(4000), Qt::UserRole + 7);
        visibility.accept(windowVisibilitySnapshot(&model, true, false));
        const QString secondToken = visibility.activeWindowToken();
        QVERIFY(!secondToken.isEmpty());
        QVERIFY(secondToken != firstToken);

        // Snapshots without activeWindowToken stay accepted as empty; oversized clears.
        QJsonObject legacy = windowVisibilitySnapshot(&model, true, false);
        legacy.remove("activeWindowToken");
        visibility.accept(legacy);
        QVERIFY(visibility.available());
        QCOMPARE(visibility.activeWindowToken(), QString());

        QJsonObject bad = legacy;
        bad.insert("activeWindowToken", QString(300, QLatin1Char('x')));
        visibility.accept(bad);
        QVERIFY(!visibility.available());
    }
    void pixmapIconTokenFallbackAndEviction() {
        QStandardItemModel model;
        model.setItemRoleNames({
            {Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "SkipTaskbar"},
            {Qt::UserRole + 3, "AppName"}, {Qt::UserRole + 4, "AppId"}
        });
        auto *pixmapItem = new QStandardItem;
        pixmapItem->setData(true, Qt::UserRole + 1);
        pixmapItem->setData(false, Qt::UserRole + 2);
        pixmapItem->setData(QStringLiteral("ThirdPartyApp"), Qt::UserRole + 3);
        pixmapItem->setData(QStringLiteral("third-party-app"), Qt::UserRole + 4);
        QImage image(64, 64, QImage::Format_ARGB32);
        image.fill(Qt::red);
        pixmapItem->setData(QIcon(QPixmap::fromImage(image)), Qt::DecorationRole);
        model.appendRow(pixmapItem);

        QMap<QString, QByteArray> payloads;
        const QJsonArray entries = runningApplicationEntries(model, &payloads);
        QCOMPARE(entries.size(), 1);
        const QJsonObject first = entries.at(0).toObject();
        const QString token = first.value(QStringLiteral("iconToken")).toString();
        QVERIFY(token.startsWith(QLatin1String("icon-")));
        QCOMPARE(token.size(), 21);
        QCOMPARE(payloads.size(), 1);
        QVERIFY(payloads.contains(token));
        QVERIFY(payloads.value(token).size() <= 65536);

        // Encoding the same icon yields a deterministic token and bounded PNG.
        QCOMPARE(encodeAppIconPng(QIcon(QPixmap::fromImage(image))), payloads.value(token));
        QImage oversized(256, 256, QImage::Format_ARGB32);
        oversized.fill(Qt::blue);
        const QByteArray downscaledPng = encodeAppIconPng(QIcon(QPixmap::fromImage(oversized)));
        const QImage decoded = QImage::fromData(downscaledPng, "PNG");
        QVERIFY(!decoded.isNull());
        QVERIFY(decoded.width() <= 128 && decoded.height() <= 128);

        // When an icon supplies both 32x32 and 256x256, pick 256x256 and downscale
        // to 128x128 rather than settling for the blurry 32x32 variant.
        QIcon multiSize;
        QImage small(32, 32, QImage::Format_ARGB32);
        small.fill(Qt::green);
        multiSize.addPixmap(QPixmap::fromImage(small));
        multiSize.addPixmap(QPixmap::fromImage(oversized));
        const QImage chosen = QImage::fromData(encodeAppIconPng(multiSize), "PNG");
        QCOMPARE(chosen.size(), QSize(128, 128));

        // A10: Two windows sharing one desktopId with distinct pixmaps must emit
        // only the token referenced by the snapshot, and switch cleanly when the
        // first window closes.
        auto *secondItem = new QStandardItem;
        secondItem->setData(true, Qt::UserRole + 1);
        secondItem->setData(false, Qt::UserRole + 2);
        secondItem->setData(QStringLiteral("ThirdPartyApp"), Qt::UserRole + 3);
        secondItem->setData(QStringLiteral("third-party-app"), Qt::UserRole + 4);
        QImage imageB(64, 64, QImage::Format_ARGB32);
        imageB.fill(Qt::yellow);
        secondItem->setData(QIcon(QPixmap::fromImage(imageB)), Qt::DecorationRole);
        model.appendRow(secondItem);

        QMap<QString, QByteArray> dualPayloads;
        const QJsonArray dualEntries = runningApplicationEntries(model, &dualPayloads);
        QCOMPARE(dualEntries.size(), 1);
        const QString tokenA = dualEntries.at(0).toObject().value(QStringLiteral("iconToken")).toString();
        QCOMPARE(tokenA, token);
        QCOMPARE(dualPayloads.size(), 1);
        QVERIFY(dualPayloads.contains(tokenA));

        model.removeRow(0);
        QMap<QString, QByteArray> afterClosePayloads;
        const QJsonArray afterClose = runningApplicationEntries(model, &afterClosePayloads);
        QCOMPARE(afterClose.size(), 1);
        const QString tokenB = afterClose.at(0).toObject().value(QStringLiteral("iconToken")).toString();
        QVERIFY(!tokenB.isEmpty() && tokenB != tokenA);
        QCOMPARE(afterClosePayloads.size(), 1);
        QVERIFY(afterClosePayloads.contains(tokenB));
    }
    void appIconRotationReproducesAndPreserves128AndSharedTokens() {
        auto makePngBase64 = [](int idx) -> QString {
            QImage img(4, 4, QImage::Format_ARGB32);
            img.fill(QColor((idx * 37) % 256, (idx * 73) % 256, (idx * 151) % 256));
            QByteArray png;
            QBuffer buf(&png);
            buf.open(QIODevice::WriteOnly);
            img.save(&buf, "PNG");
            return QString::fromLatin1(png.toBase64());
        };
        auto tokenFor = [](int idx) -> QString {
            return QStringLiteral("icon-%1").arg(idx, 16, 16, QLatin1Char('0'));
        };
        auto appIconLine = [&](int idx) -> QByteArray {
            return QJsonDocument(QJsonObject{
                {QStringLiteral("type"), QStringLiteral("app-icon")},
                {QStringLiteral("token"), tokenFor(idx)},
                {QStringLiteral("mime"), QStringLiteral("image/png")},
                {QStringLiteral("data"), makePngBase64(idx)},
            }).toJson(QJsonDocument::Compact) + '\n';
        };
        auto buildSnapshot = [&](const QList<QPair<QString, int>> &items) -> QByteArray {
            QStringList ids;
            QJsonArray apps;
            for (const auto &item : items) {
                ids.append(item.first);
                apps.append(QJsonObject{
                    {QStringLiteral("desktopId"), item.first},
                    {QStringLiteral("name"), item.first},
                    {QStringLiteral("iconName"), QStringLiteral("application-x-executable")},
                    {QStringLiteral("iconToken"), tokenFor(item.second)},
                });
            }
            return windowStateSnapshot(true, ids, {}, apps);
        };

        QTemporaryDir directory;
        QVERIFY(directory.isValid());
        const QString state = directory.filePath(QStringLiteral("state"));

        // Seed 128 distinct apps with 128 distinct tokens (current helper order).
        QList<QPair<QString, int>> items;
        QByteArray stream;
        for (int i = 0; i < 128; ++i) {
            items.append({QStringLiteral("app-%1").arg(i), i});
            stream += appIconLine(i);
        }
        stream += buildSnapshot(items);
        write(state, stream);

        QQmlEngine engine;
        RunningApplications provider;
        engine.setObjectOwnership(&provider, QQmlEngine::CppOwnership);
        QQmlEngine::setContextForObject(&provider, engine.rootContext());
        provider.setExecutable(fixture(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(provider.available() && provider.applicationEntries().size() == 128, 3000);
        auto *imageProvider = dynamic_cast<QQuickImageProvider *>(
            engine.imageProvider(QStringLiteral("punchi-app-icon")));
        QVERIFY(imageProvider != nullptr);

        auto countResolved = [&]() -> int {
            int ok = 0;
            for (const auto &item : items) {
                const QString expected = QStringLiteral("image://punchi-app-icon/") + tokenFor(item.second);
                if (provider.iconSource(item.first) != expected) continue;
                QSize sz;
                if (!imageProvider->requestImage(tokenFor(item.second), &sz, QSize()).isNull()) ++ok;
            }
            return ok;
        };
        QCOMPARE(countResolved(), 128);

        // Replace slot 0 with token #128 using snapshot-first helper order.
        // The receiver evicts token #0 before accepting #128, keeping 128/128 live.
        items[0] = {QStringLiteral("app-0"), 128};
        write(state, buildSnapshot(items) + appIconLine(128));
        QTRY_COMPARE_WITH_TIMEOUT(countResolved(), 128, 3000);
        QSize evictedSize;
        QVERIFY(imageProvider->requestImage(tokenFor(0), &evictedSize, QSize()).isNull());

        // 100 consecutive single-token rotations stay at 128/128 without retaining evicted tokens.
        for (int step = 0; step < 100; ++step) {
            const int slot = step % 128;
            const int prevToken = items[slot].second;
            const int nextToken = 200 + step;
            items[slot] = {QStringLiteral("app-%1").arg(slot), nextToken};
            write(state, buildSnapshot(items) + appIconLine(nextToken));
            QTRY_COMPARE_WITH_TIMEOUT(provider.iconSource(QStringLiteral("app-%1").arg(slot)),
                QStringLiteral("image://punchi-app-icon/") + tokenFor(nextToken), 3000);
            QVERIFY(imageProvider->requestImage(tokenFor(prevToken), &evictedSize, QSize()).isNull());
        }
        QCOMPARE(countResolved(), 128);

        // Full 128-token replacement arrives in one burst and coalesces changed() signals.
        QSignalSpy changedSpy(&provider, &RunningApplications::changed);
        items.clear();
        QByteArray burst;
        for (int i = 0; i < 128; ++i)
            items.append({QStringLiteral("app-%1").arg(i), 1000 + i});
        burst += buildSnapshot(items);
        for (int i = 0; i < 128; ++i)
            burst += appIconLine(1000 + i);
        write(state, burst);
        QTRY_COMPARE_WITH_TIMEOUT(countResolved(), 128, 3000);
        QVERIFY(changedSpy.count() < 20);

        // Invalid app-icon payload leaves provider available and uses theme fallback.
        items[0] = {QStringLiteral("app-0"), 9000};
        const QByteArray badIcon = QJsonDocument(QJsonObject{
            {QStringLiteral("type"), QStringLiteral("app-icon")},
            {QStringLiteral("token"), tokenFor(9000)},
            {QStringLiteral("mime"), QStringLiteral("image/png")},
            {QStringLiteral("data"), QStringLiteral("not-valid-png")},
        }).toJson(QJsonDocument::Compact) + '\n';
        write(state, buildSnapshot(items) + badIcon);
        QTRY_COMPARE_WITH_TIMEOUT(provider.iconSource(QStringLiteral("app-0")), QString(), 3000);
        QVERIFY(provider.available());

        // Shared token stays alive when one of two consumers closes, and evicts on last close.
        QList<QPair<QString, int>> shared{{QStringLiteral("app-a"), 5000}, {QStringLiteral("app-b"), 5000}};
        write(state, buildSnapshot(shared) + appIconLine(5000));
        QTRY_VERIFY_WITH_TIMEOUT(
            provider.iconSource(QStringLiteral("app-a")).endsWith(tokenFor(5000))
            && provider.iconSource(QStringLiteral("app-b")).endsWith(tokenFor(5000)), 3000);
        shared.removeFirst();
        write(state, buildSnapshot(shared));
        QTRY_COMPARE_WITH_TIMEOUT(provider.applicationEntries().size(), 1, 3000);
        QVERIFY(provider.iconSource(QStringLiteral("app-b")).endsWith(tokenFor(5000)));
        QVERIFY(!imageProvider->requestImage(tokenFor(5000), &evictedSize, QSize()).isNull());
        write(state, buildSnapshot({}));
        QTRY_VERIFY_WITH_TIMEOUT(provider.applicationEntries().isEmpty(), 3000);
        QVERIFY(imageProvider->requestImage(tokenFor(5000), &evictedSize, QSize()).isNull());

        provider.setEnabled(false);
        QVERIFY(imageProvider->requestImage(tokenFor(5000), &evictedSize, QSize()).isNull());
    }
    void desktopPreviewProjectionFiltersAndOrdersWindows() {
        QStandardItemModel model;
        model.setItemRoleNames({{Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "Geometry"},
            {Qt::UserRole + 3, "VirtualDesktops"}, {Qt::UserRole + 4, "IsOnAllVirtualDesktops"},
            {Qt::UserRole + 5, "StackingOrder"}, {Qt::UserRole + 6, "Activities"},
            {Qt::UserRole + 7, "IsMinimized"}, {Qt::UserRole + 8, "SkipTaskbar"},
            {Qt::UserRole + 9, "IsExcludedFromCapture"}, {Qt::UserRole + 10, "IsActive"}});
        auto append = [&](bool window, QRect rect, const QStringList &desktops, bool pinned,
                          int stacking, const QStringList &activities = {},
                          bool minimized = false, bool skip = false, bool excluded = false) {
            auto item = new QStandardItem;
            item->setData(window, Qt::UserRole + 1); item->setData(rect, Qt::UserRole + 2);
            item->setData(desktops, Qt::UserRole + 3); item->setData(pinned, Qt::UserRole + 4);
            item->setData(stacking, Qt::UserRole + 5); item->setData(activities, Qt::UserRole + 6);
            item->setData(minimized, Qt::UserRole + 7); item->setData(skip, Qt::UserRole + 8);
            item->setData(excluded, Qt::UserRole + 9);
            model.appendRow(item);
        };
        append(true, QRect(100, 100, 300, 200), {QStringLiteral("d1")}, false, 20,
            {QStringLiteral("a1")});
        append(true, QRect(0, 0, 50, 50), {QStringLiteral("d2")}, false, 10);
        append(true, QRect(10, 20, 30, 40), {}, true, 30, {QStringLiteral("a1")});
        append(true, QRect(0, 0, 50, 50), {QStringLiteral("d1")}, false, 40,
            {QStringLiteral("a1")}, true);
        append(true, QRect(0, 0, 50, 50), {QStringLiteral("d1")}, false, 50,
            {QStringLiteral("a1")}, false, true);
        append(true, QRect(0, 0, 50, 50), {QStringLiteral("d1")}, false, 60,
            {QStringLiteral("a1")}, false, false, true);
        append(false, QRect(0, 0, 50, 50), {QStringLiteral("d1")}, false, 70);
        append(true, QRect(0, 0, 50, 50), {QStringLiteral("d1")}, false, 80,
            {QStringLiteral("other")});
        append(true, QRect(200000, 0, 10, 10), {QStringLiteral("d1")}, false, 90);
        append(true, QRect(), {QStringLiteral("d1")}, false, 100);

        model.item(0)->setData(true, Qt::UserRole + 10);
        // Inconsistent state from a minimized task must not mark it active.
        model.item(3)->setData(true, Qt::UserRole + 10);
        const auto previews = desktopPreviewWindows(model, QStringLiteral("a1"));
        QCOMPARE(int(previews.size()), 4);
        const auto first = previews.at(0).toObject();
        QCOMPARE(first.value(QStringLiteral("desktops")).toArray().size(), 1);
        QCOMPARE(first.value(QStringLiteral("desktops")).toArray().first().toString(),
            QStringLiteral("d2"));
        QCOMPARE(first.value(QStringLiteral("x")).toInt(), 0);
        QCOMPARE(first.value(QStringLiteral("width")).toInt(), 50);
        QVERIFY(!first.value(QStringLiteral("pinned")).toBool());
        QVERIFY(!first.value(QStringLiteral("minimized")).toBool());
        const auto second = previews.at(1).toObject();
        QVERIFY(second.value(QStringLiteral("active")).toBool());
        QCOMPARE(second.value(QStringLiteral("x")).toInt(), 100);
        QCOMPARE(second.value(QStringLiteral("height")).toInt(), 200);
        const auto pinned = previews.at(2).toObject();
        QVERIFY(pinned.value(QStringLiteral("pinned")).toBool());
        QVERIFY(pinned.value(QStringLiteral("desktops")).toArray().isEmpty());
        const auto minimized = previews.at(3).toObject();
        QVERIFY(minimized.value(QStringLiteral("minimized")).toBool());
        QVERIFY(!minimized.value(QStringLiteral("active")).toBool());

        // Without activity metadata the activity filter stays inactive.
        const auto unfiltered = desktopPreviewWindows(model, {});
        QCOMPARE(int(unfiltered.size()), 5);
        QCOMPARE(unfiltered.at(4).toObject().value(QStringLiteral("x")).toInt(), 0);

        QStandardItemModel incomplete;
        incomplete.setItemRoleNames({{Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "Geometry"}});
        QVERIFY(desktopPreviewWindows(incomplete, {}).isEmpty());
    }
    void visibilityChannelIsReactiveIndependentAndBounded() {
        QTemporaryDir directory;
        const auto state = directory.filePath(QStringLiteral("state"));
        const QStringList ids{QStringLiteral("org.kde.konsole")};
        auto snapshot = [&](bool desktop, QJsonArray rectangles) {
            return windowStateSnapshot(true, ids, QJsonObject{{"available", true},
                {"showingDesktop", desktop}, {"rectangles", rectangles}});
        };
        write(state, snapshot(false, QJsonArray{QJsonArray{0, 0, 100, 100}}));
        RunningApplications provider;
        provider.setExecutable(fixture(directory)); provider.setEnabled(true); provider.componentComplete();
        auto *visibility = provider.visibilityState();
        QTRY_VERIFY(visibility->available());
        const int revision = provider.revision();
        QVERIFY(visibility->overlaps(QRectF(50, 50, 20, 20)));
        write(state, snapshot(false, QJsonArray{QJsonArray{500, 500, 100, 100}}));
        QTRY_VERIFY(!visibility->overlaps(QRectF(50, 50, 20, 20)));
        QCOMPARE(provider.revision(), revision);
        QVERIFY(provider.isRunning(ids.first()));
        write(state, snapshot(true, QJsonArray{QJsonArray{0, 0, 100, 100}}));
        QTRY_VERIFY(visibility->showingDesktop());
        QVERIFY(!visibility->overlaps(QRectF(50, 50, 20, 20)));
        write(state, snapshot(false, QJsonArray{QJsonArray{0, 0, -1, 100}}));
        QTRY_VERIFY(!visibility->available());
        QVERIFY(provider.available());
        QVERIFY(provider.isRunning(ids.first()));
        write(state, snapshot(false, QJsonArray{QJsonArray{0, 0, 100, 100}}));
        QTRY_VERIFY(visibility->available());
        provider.setEnabled(false);
        QVERIFY(!visibility->available());
        QTRY_VERIFY(QFileInfo::exists(directory.filePath(QStringLiteral("closed"))));
    }
    void windowsNotClicksAndLastWindowRemoval() {
        QStandardItemModel model;
        model.setItemRoleNames({{Qt::UserRole + 1, "IsWindow"}, {Qt::UserRole + 2, "SkipTaskbar"},
            {Qt::UserRole + 3, "AppId"}, {Qt::UserRole + 4, "LauncherUrlWithoutIcon"}});
        auto append = [&](QString id, bool window = true, bool skip = false) {
            auto item = new QStandardItem;
            item->setData(window, Qt::UserRole + 1);
            item->setData(skip, Qt::UserRole + 2);
            item->setData(id, Qt::UserRole + 3);
            item->setData(QUrl(QStringLiteral("applications:") + id + QStringLiteral(".desktop")), Qt::UserRole + 4);
            model.appendRow(item);
        };
        append(QStringLiteral("org.kde.konsole"));
        append(QStringLiteral("org.kde.konsole"));
        append(QStringLiteral("launcher-only"), false);
        append(QStringLiteral("helper"), true, true);
        QCOMPARE(runningDesktopIds(model), QStringList{QStringLiteral("org.kde.konsole")});
        model.removeRow(0);
        QCOMPARE(runningDesktopIds(model), QStringList{QStringLiteral("org.kde.konsole")});
        model.removeRow(0);
        QVERIFY(runningDesktopIds(model).isEmpty());
        QCOMPARE(normalizedApplicationId(QStringLiteral("org.kde.konsole.desktop")), QStringLiteral("org.kde.konsole"));
        QCOMPARE(normalizedApplicationId(QStringLiteral("ai.opencode.desktop.desktop")),
            QStringLiteral("ai.opencode"));
        QVERIFY(normalizedApplicationId(QStringLiteral("../unsafe.desktop")).isEmpty());
    }
    void applicationMetadataIsParsedAndClearedWithWindowState() {
        QTemporaryDir directory;
        const QString state = directory.filePath(QStringLiteral("state"));
        const QString desktopId = QStringLiteral("punchi-unlisted-plasmoid-settings");
        const QJsonArray applications{QJsonObject{{QStringLiteral("desktopId"), desktopId},
            {QStringLiteral("name"), QStringLiteral("Plasma Applet Settings")},
            {QStringLiteral("iconName"), QStringLiteral("preferences-system-windows")},
            {QStringLiteral("minimizedCount"), 2}}};
        write(state, windowStateSnapshot(true, {desktopId}, {}, applications));
        RunningApplications provider;
        provider.setExecutable(fixture(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 3000);
        QCOMPARE(provider.applicationEntries().size(), 1);
        const auto entry = provider.applicationEntries().first().toMap();
        QCOMPARE(entry.value(QStringLiteral("desktopId")).toString(), desktopId);
        QCOMPARE(entry.value(QStringLiteral("name")).toString(), QStringLiteral("Plasma Applet Settings"));
        QCOMPARE(entry.value(QStringLiteral("iconName")).toString(), QStringLiteral("preferences-system-windows"));
        QCOMPARE(entry.value(QStringLiteral("minimizedCount")).toInt(), 2);
        write(state, windowStateSnapshot(true, {desktopId}));
        QTRY_VERIFY_WITH_TIMEOUT(provider.applicationEntries().isEmpty(), 3000);
        provider.setEnabled(false);
    }
    void providerStreamingUpdatesUnavailableAndLifetime() {
        QTemporaryDir directory;
        QVERIFY(directory.isValid());
        const QString state = directory.filePath(QStringLiteral("state"));
        write(state, windowStateSnapshot(false));
        RunningApplications provider;
        provider.setExecutable(fixture(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        write(state, windowStateSnapshot(true, {QStringLiteral("org.kde.konsole")}));
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 3000);
        QVERIFY(provider.isRunning(QStringLiteral("org.kde.konsole.desktop")));
        QVERIFY(!provider.isRunning(QStringLiteral("other-app")));
        const int revision = provider.revision();
        write(state, windowStateSnapshot(true, {}));
        QTRY_VERIFY_WITH_TIMEOUT(!provider.isRunning(QStringLiteral("org.kde.konsole")), 3000);
        QVERIFY(provider.available());
        QVERIFY(provider.revision() > revision);
        write(state, windowStateSnapshot(false));
        QTRY_VERIFY_WITH_TIMEOUT(!provider.available(), 3000);
        provider.setEnabled(false);
        QTRY_VERIFY_WITH_TIMEOUT(QFileInfo::exists(directory.filePath(QStringLiteral("closed"))), 3000);
    }
    void malformedSnapshotStopsAndClearsProvider() {
        QTemporaryDir directory;
        const QString state = directory.filePath(QStringLiteral("state"));
        write(state, windowStateSnapshot(true, {QStringLiteral("org.kde.konsole")}));
        RunningApplications provider;
        provider.setExecutable(fixture(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 3000);
        write(state, "{\"version\":1,\"available\":true,\"desktopIds\":[\"../unsafe\"]}\n");
        QTRY_VERIFY_WITH_TIMEOUT(!provider.available(), 3000);
        QVERIFY(!provider.isRunning(QStringLiteral("org.kde.konsole")));
        QTRY_VERIFY_WITH_TIMEOUT(QFileInfo::exists(directory.filePath(QStringLiteral("closed"))), 3000);
    }
    void currentDesktopAndActivitiesAreParsed() {
        QTemporaryDir directory;
        const QString state = directory.filePath(QStringLiteral("state"));
        const QString first = QStringLiteral("org.kde.konsole");
        const QString second = QStringLiteral("org.kde.dolphin");
        const QJsonArray activities{
            QJsonObject{{QStringLiteral("id"), QStringLiteral("a-1")}, {QStringLiteral("name"),
                QStringLiteral("Desktop activity")}, {QStringLiteral("current"), true}},
            QJsonObject{{QStringLiteral("id"), QStringLiteral("a-2")}, {QStringLiteral("name"),
                QStringLiteral("Work")}, {QStringLiteral("current"), false}}};
        write(state, windowStateSnapshot(true, {first, second}, {}, {}, {first}, activities));
        RunningApplications provider;
        provider.setExecutable(fixture(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 3000);
        QCOMPARE(provider.currentDesktopIds(), QStringList{first});
        QCOMPARE(provider.activities().size(), 2);
        const auto activity = provider.activities().first().toMap();
        QCOMPARE(activity.value(QStringLiteral("id")).toString(), QStringLiteral("a-1"));
        QCOMPARE(activity.value(QStringLiteral("name")).toString(), QStringLiteral("Desktop activity"));
        QCOMPARE(activity.value(QStringLiteral("current")).toBool(), true);
        // An app outside the running list is rejected as malformed.
        write(state, windowStateSnapshot(true, {first}, {}, {}, {QStringLiteral("other-app")}, activities));
        QTRY_VERIFY_WITH_TIMEOUT(!provider.available(), 3000);
        provider.setEnabled(false);
    }
    void minimizeGeometryScalesAndSendsOnlyChanges() {
        QTemporaryDir directory;
        constexpr int count = 600;
        QStringList running;
        QVariantList icons;
        for (int i = 0; i < count; ++i) {
            running.append(QStringLiteral("org.example.application-with-a-long-name.%1").arg(i));
            icons.append(iconRect(running.last(), i));
        }
        icons.append(iconRect(QStringLiteral("org.example.closed"), 5));
        write(directory.filePath(QStringLiteral("state")), windowStateSnapshot(true, running));
        RunningApplications provider;
        provider.setExecutable(recorder(directory));
        provider.setEnabled(true);
        // Positions published before the backend is ready are not lost.
        provider.setMinimizeGeometry(QStringLiteral("DP-1"), icons);
        provider.componentComplete();
        const auto commands = [&]() { return contents(directory, QStringLiteral("commands")); };
        QTRY_COMPARE_WITH_TIMEOUT(replayedIcons(commands()).size(), count, 5000);
        int longest = 0;
        const auto known = replayedIcons(commands(), &longest);
        QVERIFY(longest > 0 && longest <= 2048);
        QVERIFY(!known.contains(QStringLiteral("org.example.closed")));

        const auto before = commands().size();
        provider.setMinimizeGeometry(QStringLiteral("DP-1"), icons);
        icons[3] = iconRect(running.at(3), 9000);
        provider.setMinimizeGeometry(QStringLiteral("DP-1"), icons);
        QTRY_COMPARE_WITH_TIMEOUT(replayedIcons(commands()).value(running.at(3)), 9000, 3000);
        QCOMPARE(replayedIcons(commands().mid(before)).size(), 1);
        QVERIFY(!commands().contains("\"vertical\":true"));

        // The backend shapes its surface after the edge of the dock.
        icons[4] = iconRect(running.at(4), 13);
        provider.setMinimizeGeometry(QStringLiteral("DP-1"), icons, true);
        QTRY_VERIFY_WITH_TIMEOUT(commands().contains("\"vertical\":true"), 3000);

        provider.setMinimizeGeometry(QStringLiteral("DP-1"), {});
        QTRY_VERIFY_WITH_TIMEOUT(replayedIcons(commands()).isEmpty(), 3000);
        QVERIFY(provider.available());
        provider.setEnabled(false);
    }
    void orientationChangesWithoutMovingTheIcon() {
        QTemporaryDir directory;
        const QString id = QStringLiteral("org.kde.konsole");
        const QString screen = QStringLiteral("DP-1");
        const QVariantList icons{iconRect(id, 40)};
        write(directory.filePath(QStringLiteral("state")), windowStateSnapshot(true, {id}));
        RunningApplications provider;
        provider.setExecutable(recorder(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        const auto commands = [&]() { return contents(directory, QStringLiteral("commands")); };
        provider.setMinimizeGeometry(screen, icons, false);
        QTRY_COMPARE_WITH_TIMEOUT(replayedIcons(commands()).value(id), 40, 3000);
        for (const bool vertical : {true, false}) {
            const auto before = commands().size();
            provider.setMinimizeGeometry(screen, icons, vertical);
            QTRY_COMPARE_WITH_TIMEOUT(replayedIcons(commands().mid(before)).value(id), 40, 3000);
            const auto update = QJsonDocument::fromJson(commands().mid(before)).object();
            QCOMPARE(update.value("screen").toString(), screen);
            QVERIFY(update.value("vertical").isBool());
            QCOMPARE(update.value("vertical").toBool(), vertical);
        }
        provider.setMinimizeGeometry(screen, {});
        QTRY_VERIFY_WITH_TIMEOUT(replayedIcons(commands()).isEmpty(), 3000);
        provider.setMinimizeGeometry(screen, icons, true);
        QTRY_COMPARE_WITH_TIMEOUT(replayedIcons(commands()).value(id), 40, 3000);
        provider.setEnabled(false);
    }
    void backendRestartsAfterUnexpectedExit() {
        QTemporaryDir directory;
        const QString id = QStringLiteral("org.kde.konsole");
        write(directory.filePath(QStringLiteral("state")), windowStateSnapshot(true, {id}));
        RunningApplications provider;
        provider.setExecutable(recorder(directory));
        provider.setEnabled(true);
        provider.componentComplete();
        provider.setMinimizeGeometry(QStringLiteral("DP-1"), {iconRect(id, 40)});
        QTRY_VERIFY_WITH_TIMEOUT(contents(directory, QStringLiteral("commands")).contains("konsole"), 3000);
        QVERIFY(QFile::remove(directory.filePath(QStringLiteral("commands"))));
        write(directory.filePath(QStringLiteral("die")), "x");
        QTRY_VERIFY_WITH_TIMEOUT(!provider.available(), 3000);
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 5000);
        QCOMPARE(contents(directory, QStringLiteral("starts")).size(), 2);
        // The new backend starts empty, so it needs the positions again.
        QTRY_VERIFY_WITH_TIMEOUT(contents(directory, QStringLiteral("commands")).contains("konsole"), 3000);
        provider.setEnabled(false);
        QTest::qWait(1500);
        QCOMPARE(contents(directory, QStringLiteral("starts")).size(), 2);
    }
    // An update replaces the backend file while its restart is pending.
    void backendRestartsOnceItsFileIsBack() {
        QTemporaryDir directory;
        write(directory.filePath(QStringLiteral("state")), windowStateSnapshot(true, {}));
        RunningApplications provider;
        const QString executable = recorder(directory);
        provider.setExecutable(executable);
        provider.setEnabled(true);
        provider.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 5000);
        QVERIFY(QFile::rename(executable, executable + QStringLiteral(".old")));
        write(directory.filePath(QStringLiteral("die")), "x");
        QTRY_VERIFY_WITH_TIMEOUT(!provider.available(), 3000);
        QTest::qWait(1500);
        QVERIFY(QFile::rename(executable + QStringLiteral(".old"), executable));
        QTRY_VERIFY_WITH_TIMEOUT(provider.available(), 6000);
        provider.setEnabled(false);
    }
    void backendUnavailableAndEofExit() {
        QProcess backend;
        backend.start(QStringLiteral(PUNCHI_TEST_BACKEND), {});
        QVERIFY(backend.waitForStarted());
        QTRY_VERIFY_WITH_TIMEOUT(backend.canReadLine(), 3000);
        const auto data = QJsonDocument::fromJson(backend.readLine()).object();
        QCOMPARE(data.value(QStringLiteral("available")).toBool(), false);
        QVERIFY(data.value(QStringLiteral("desktopIds")).toArray().isEmpty());
        backend.closeWriteChannel();
        QVERIFY(backend.waitForFinished(3000));
        QCOMPARE(backend.exitCode(), 0);
    }
    void scopedDesktopRegistrationAndCollision() {
        const QString path = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + QStringLiteral("/applications/org.punchi.Shell.WindowState.desktop");
        const QString backend = QStringLiteral(PUNCHI_TEST_BACKEND);
        QVERIFY(backend.endsWith(QStringLiteral("/punchi-window-state")));
        // A registration from another checkout, which this backend must migrate.
        const QString legacyExecutable
            = QStringLiteral("/tmp/punchi-shell/build/punchi-window-state");
        const QByteArray legacyRegistration = QStringLiteral("[Desktop Entry]\nType=Application\n"
            "Name=Punchi Shell Window State\nNoDisplay=true\nTerminal=false\n"
            "Exec=\"%1\"\nX-KDE-Wayland-Interfaces=org_kde_plasma_window_management\n")
            .arg(legacyExecutable).toUtf8();
        write(path, legacyRegistration);
        auto run = [&](QString argument) {
            QProcess process;
            process.start(QStringLiteral(PUNCHI_TEST_BACKEND), {argument});
            if (!process.waitForFinished(15000)) { process.kill(); process.waitForFinished(); return -1; }
            return process.exitCode();
        };
        QCOMPARE(run(QStringLiteral("--restore-desktop-settings")), 0);
        // KService compares directory and cache timestamps; separate the
        // initial cache load from the registration rebuild deterministically.
        QTest::qWait(1100);
        QCOMPARE(run(QStringLiteral("--register")), 0);
        QFile migrated(path);
        QVERIFY(migrated.open(QIODevice::ReadOnly));
        QVERIFY(migrated.readAll().contains("Name=Punchi Dock Quickshell Window State"));
        migrated.close();
        QCOMPARE(run(QStringLiteral("--register")), 0);
        KSycoca::self()->ensureCacheValid();
        const auto matches = KApplicationTrader::query([](const KService::Ptr &service) {
            const auto command = QProcess::splitCommand(service->exec());
            return !command.isEmpty() && QFileInfo(command.first()).canonicalFilePath()
                == QFileInfo(QStringLiteral(PUNCHI_TEST_BACKEND)).canonicalFilePath();
        });
        QCOMPARE(matches.size(), 1);
        QVERIFY(matches.first()->noDisplay());
        QCOMPARE(matches.first()->property<QStringList>(QStringLiteral("X-KDE-Wayland-Interfaces")),
                 (QStringList{QStringLiteral("org_kde_plasma_window_management"),
                     QStringLiteral("zwlr_layer_shell_v1")}));
        QCOMPARE(run(QStringLiteral("--unregister")), 0);
        QVERIFY(!QFileInfo::exists(path));
        const QByteArray otherInstallation = QStringLiteral("[Desktop Entry]\nType=Application\n"
            "Name=Punchi Dock Quickshell Window State\nNoDisplay=true\nTerminal=false\n"
            "Exec=\"/tmp/punchi-other/build/punchi-window-state\"\n"
            "X-KDE-Wayland-Interfaces=org_kde_plasma_window_management\n").toUtf8();
        write(path, otherInstallation);
        QCOMPARE(run(QStringLiteral("--register")), 0);
        QFile replaced(path);
        QVERIFY(replaced.open(QIODevice::ReadOnly));
        QVERIFY(replaced.readAll().contains(QStringLiteral(PUNCHI_TEST_BACKEND).toUtf8()));
        replaced.close();
        QCOMPARE(run(QStringLiteral("--unregister")), 0);
        QVERIFY(!QFileInfo::exists(path));
        write(path, "unrelated existing desktop entry\n");
        QVERIFY(run(QStringLiteral("--register")) != 0);
        QVERIFY(run(QStringLiteral("--unregister")) != 0);
        QFile existing(path);
        QVERIFY(existing.open(QIODevice::ReadOnly));
        QCOMPARE(existing.readAll(), QByteArray("unrelated existing desktop entry\n"));
        existing.close();
        QVERIFY(existing.remove());
    }
    void specialRegistrationFilesAreRejectedBeforeOpen() {
        const QString path = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + QStringLiteral("/applications/org.punchi.Shell.WindowState.desktop");
        QVERIFY(QDir().mkpath(QFileInfo(path).absolutePath()));
        QFile::remove(path);
        QDir().rmdir(path);

        QCOMPARE(::mkfifo(QFile::encodeName(path).constData(), 0600), 0);
        QVERIFY(hasFileType(path, S_IFIFO));
        QVERIFY(runBackend(QStringLiteral("--register")) > 0);
        QVERIFY(hasFileType(path, S_IFIFO));
        QVERIFY(runBackend(QStringLiteral("--unregister")) > 0);
        QVERIFY(hasFileType(path, S_IFIFO));
        QCOMPARE(::unlink(QFile::encodeName(path).constData()), 0);

        const QByteArray encoded = QFile::encodeName(path);
        const int socketFd = ::socket(AF_UNIX, SOCK_STREAM, 0);
        QVERIFY(socketFd >= 0);
        sockaddr_un address{};
        address.sun_family = AF_UNIX;
        QVERIFY(encoded.size() < static_cast<int>(sizeof(address.sun_path)));
        std::memcpy(address.sun_path, encoded.constData(), encoded.size());
        QCOMPARE(::bind(socketFd, reinterpret_cast<sockaddr *>(&address), sizeof(address)), 0);
        QVERIFY(hasFileType(path, S_IFSOCK));
        QVERIFY(runBackend(QStringLiteral("--register")) > 0);
        QVERIFY(hasFileType(path, S_IFSOCK));
        QVERIFY(runBackend(QStringLiteral("--unregister")) > 0);
        QVERIFY(hasFileType(path, S_IFSOCK));
        ::close(socketFd);
        QCOMPARE(::unlink(encoded.constData()), 0);

        QVERIFY(QDir().mkdir(path));
        QVERIFY(hasFileType(path, S_IFDIR));
        QVERIFY(runBackend(QStringLiteral("--register")) > 0);
        QVERIFY(hasFileType(path, S_IFDIR));
        QVERIFY(runBackend(QStringLiteral("--unregister")) > 0);
        QVERIFY(hasFileType(path, S_IFDIR));
        QVERIFY(QDir().rmdir(path));

        QTemporaryDir targetDirectory;
        QVERIFY(targetDirectory.isValid());
        const QString target = targetDirectory.filePath(QStringLiteral("target"));
        write(target, "unrelated target\n");
        QVERIFY(QFile::link(target, path));
        QVERIFY(hasFileType(path, S_IFLNK));
        QVERIFY(runBackend(QStringLiteral("--register")) > 0);
        QVERIFY(hasFileType(path, S_IFLNK));
        QVERIFY(runBackend(QStringLiteral("--unregister")) > 0);
        QVERIFY(hasFileType(path, S_IFLNK));
        QVERIFY(QFile::remove(path));

        if (::geteuid() == 0) {
            if (::mknod(QFile::encodeName(path).constData(), S_IFCHR | 0600, makedev(1, 3)) == 0) {
                QVERIFY(hasFileType(path, S_IFCHR));
                QVERIFY(runBackend(QStringLiteral("--register")) > 0);
                QVERIFY(hasFileType(path, S_IFCHR));
                QVERIFY(runBackend(QStringLiteral("--unregister")) > 0);
                QVERIFY(hasFileType(path, S_IFCHR));
                QCOMPARE(::unlink(QFile::encodeName(path).constData()), 0);
            } else {
                qWarning() << "Skipping device registration probe: mknod is unavailable";
            }
        }
    }
};
QTEST_MAIN(RunningStateTest)
#include "running_state_test.moc"
