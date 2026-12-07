// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusVirtualObject>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>

#include "storage/storageparser.h"

using InterfacePropertiesMap = QMap<QString, QVariantMap>;
using ManagedObjectsWireMap = QMap<QDBusObjectPath, InterfacePropertiesMap>;
Q_DECLARE_METATYPE(InterfacePropertiesMap)
Q_DECLARE_METATYPE(ManagedObjectsWireMap)

using namespace PunchiStorage;

namespace {
const QString kDrivePath = QStringLiteral("/org/freedesktop/UDisks2/drives/Kingston");
const QString kInternalPath = QStringLiteral("/org/freedesktop/UDisks2/drives/Internal");
const QString kBlockOne = QStringLiteral("/org/freedesktop/UDisks2/block_devices/sdb1");
const QString kBlockTwo = QStringLiteral("/org/freedesktop/UDisks2/block_devices/sdb2");
const QString kDriveInterface = QStringLiteral("org.freedesktop.UDisks2.Drive");
const QString kBlockInterface = QStringLiteral("org.freedesktop.UDisks2.Block");
const QString kFilesystemInterface = QStringLiteral("org.freedesktop.UDisks2.Filesystem");

QVariantMap driveObject(bool removable)
{
    QVariantMap properties;
    properties.insert(QStringLiteral("Removable"), removable);
    properties.insert(QStringLiteral("MediaRemovable"), removable);
    properties.insert(QStringLiteral("Ejectable"), true);
    properties.insert(QStringLiteral("MediaAvailable"), true);
    properties.insert(QStringLiteral("Vendor"), QStringLiteral("Kingston"));
    properties.insert(QStringLiteral("Model"), QStringLiteral("DataTraveler"));
    return {{kDriveInterface, properties}};
}

QVariantMap blockObject(const QString &drivePath, const QString &label,
    const QStringList &mountPoints, bool ignore = false)
{
    QVariantMap block;
    block.insert(QStringLiteral("Drive"), QVariant::fromValue(QDBusObjectPath(drivePath)));
    block.insert(QStringLiteral("IdUsage"), QStringLiteral("filesystem"));
    block.insert(QStringLiteral("IdLabel"), label);
    block.insert(QStringLiteral("PreferredDevice"),
        QByteArray("/dev/") + label.toUtf8());
    block.insert(QStringLiteral("Size"), qint64(32000000000));
    block.insert(QStringLiteral("HintIgnore"), ignore);
    QVariantMap filesystem;
    QVariantList points;
    for (const QString &point : mountPoints) points.append(point.toUtf8());
    filesystem.insert(QStringLiteral("MountPoints"), points);
    return {{kBlockInterface, block}, {kFilesystemInterface, filesystem}};
}
}

class StorageControlTest : public QObject
{
    Q_OBJECT
private slots:
    void removableDriveListsMountedVolumes();
    void internalDriveIsExcluded();
    void ignoredVolumeIsExcluded();
    void rootMountIsExcluded();
    void hiddenMountedVolumeBlocksWholeDriveRemoval();
    void rootMountedVolumeBlocksWholeDriveRemoval();
    void hiddenUnmountedVolumeDoesNotBlockWholeDriveRemoval();
    void providerConfirmationUsesEveryRelevantMount();
    void unavailableMediaIsExcluded();
    void unknownDriveBlockIsExcluded();
    void drivesKeepAStableOrder();
    void usbConnectionBusAndHintSystemVolumeBehavior();
    void dbusWireManagedObjectsAndNulMountPoints();
    void solidVolumeActionsDiscoversFilesystemActionsAndSkipsDuplicates();
    void buildSolidActionArgumentsSubstitutesSafelyWithoutShell();
    void errorNamesMapToThePresentedCodes();
};

void StorageControlTest::removableDriveListsMountedVolumes()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"),
        {QStringLiteral("/run/media/user/Photos")}));
    objects.insert(kBlockTwo, blockObject(kDrivePath, QStringLiteral("Backup"), {}));

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 1);
    const QVariantMap drive = drives.first().toMap();
    QCOMPARE(drive.value(QStringLiteral("name")).toString(),
        QStringLiteral("Kingston DataTraveler"));
    QCOMPARE(drive.value(QStringLiteral("mountedCount")).toInt(), 1);
    QCOMPARE(drive.value(QStringLiteral("ejectable")).toBool(), true);
    const QVariantList volumes = drive.value(QStringLiteral("volumes")).toList();
    QCOMPARE(volumes.size(), 2);
    // Volume labels keep a stable order inside a drive.
    QCOMPARE(volumes.first().toMap().value(QStringLiteral("label")).toString(),
        QStringLiteral("Backup"));
    QCOMPARE(volumes.last().toMap().value(QStringLiteral("mounted")).toBool(), true);
    QCOMPARE(volumes.last().toMap().value(QStringLiteral("path")).toString(), kBlockOne);
}

void StorageControlTest::internalDriveIsExcluded()
{
    QVariantMap objects;
    objects.insert(kInternalPath, driveObject(false));
    objects.insert(kBlockOne, blockObject(kInternalPath, QStringLiteral("Root"),
        {QStringLiteral("/")}));
    QVERIFY(drivesFromManagedObjects(objects).isEmpty());
}

void StorageControlTest::ignoredVolumeIsExcluded()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Hidden"), {}, true));
    QVERIFY(drivesFromManagedObjects(objects).isEmpty());
}

void StorageControlTest::rootMountIsExcluded()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Root"),
        {QStringLiteral("/")}));
    QVERIFY(drivesFromManagedObjects(objects).isEmpty());
}

void StorageControlTest::hiddenMountedVolumeBlocksWholeDriveRemoval()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"), {}));
    objects.insert(kBlockTwo, blockObject(kDrivePath, QStringLiteral("Hidden"),
        {QStringLiteral("/run/media/user/Hidden")}, true));

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 1);
    const QVariantMap drive = drives.first().toMap();
    QCOMPARE(drive.value(QStringLiteral("volumes")).toList().size(), 1);
    QCOMPARE(drive.value(QStringLiteral("mountedCount")).toInt(), 1);
    QCOMPARE(drive.value(QStringLiteral("protectedMounted")).toBool(), true);
    QCOMPARE(drive.value(QStringLiteral("canRemove")).toBool(), false);
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("protected"));
}

void StorageControlTest::rootMountedVolumeBlocksWholeDriveRemoval()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"), {}));
    objects.insert(kBlockTwo, blockObject(kDrivePath, QStringLiteral("System"),
        {QStringLiteral("/")}));

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 1);
    const QVariantMap drive = drives.first().toMap();
    QCOMPARE(drive.value(QStringLiteral("mountedCount")).toInt(), 1);
    QCOMPARE(drive.value(QStringLiteral("canRemove")).toBool(), false);
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("protected"));
}

void StorageControlTest::hiddenUnmountedVolumeDoesNotBlockWholeDriveRemoval()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"),
        {QStringLiteral("/run/media/user/Photos")}));
    objects.insert(kBlockTwo, blockObject(kDrivePath, QStringLiteral("Hidden"), {}, true));

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 1);
    const QVariantMap drive = drives.first().toMap();
    QCOMPARE(drive.value(QStringLiteral("mountedCount")).toInt(), 1);
    QCOMPARE(drive.value(QStringLiteral("protectedMounted")).toBool(), false);
    QCOMPARE(drive.value(QStringLiteral("canRemove")).toBool(), true);
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("busy"));
}

void StorageControlTest::providerConfirmationUsesEveryRelevantMount()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"), {}));
    objects.insert(kBlockTwo, blockObject(kDrivePath, QStringLiteral("Backup"),
        {QStringLiteral("/run/media/user/Backup")}));
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("busy"));

    objects.remove(kBlockTwo);
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("confirmed"));
    objects.remove(kDrivePath);
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("disconnected"));
}

void StorageControlTest::unavailableMediaIsExcluded()
{
    QVariantMap objects;
    QVariantMap drive = driveObject(true);
    QVariantMap properties = drive.value(kDriveInterface).toMap();
    properties.insert(QStringLiteral("MediaAvailable"), false);
    drive.insert(kDriveInterface, properties);
    objects.insert(kDrivePath, drive);
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Card"), {}));
    QVERIFY(drivesFromManagedObjects(objects).isEmpty());
}

void StorageControlTest::unknownDriveBlockIsExcluded()
{
    QVariantMap objects;
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Orphan"), {}));
    QVERIFY(drivesFromManagedObjects(objects).isEmpty());
}

void StorageControlTest::drivesKeepAStableOrder()
{
    QVariantMap objects;
    objects.insert(kDrivePath, driveObject(true));
    objects.insert(kBlockOne, blockObject(kDrivePath, QStringLiteral("Photos"), {}));
    QVariantMap second = driveObject(true);
    QVariantMap secondProperties = second.value(kDriveInterface).toMap();
    secondProperties.insert(QStringLiteral("Vendor"), QStringLiteral("SanDisk"));
    secondProperties.insert(QStringLiteral("Model"), QStringLiteral("Ultra"));
    second.insert(kDriveInterface, secondProperties);
    objects.insert(QStringLiteral("/org/freedesktop/UDisks2/drives/SanDisk"), second);
    objects.insert(kBlockTwo, blockObject(QStringLiteral("/org/freedesktop/UDisks2/drives/SanDisk"),
        QStringLiteral("Music"), {}));

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 2);
    QCOMPARE(drives.first().toMap().value(QStringLiteral("name")).toString(),
        QStringLiteral("Kingston DataTraveler"));
    QCOMPARE(drives.last().toMap().value(QStringLiteral("name")).toString(),
        QStringLiteral("SanDisk Ultra"));
}

void StorageControlTest::usbConnectionBusAndHintSystemVolumeBehavior()
{
    QVariantMap objects;
    QVariantMap usbDrive = driveObject(false);
    QVariantMap properties = usbDrive.value(kDriveInterface).toMap();
    properties.insert(QStringLiteral("ConnectionBus"), QStringLiteral("usb"));
    usbDrive.insert(kDriveInterface, properties);
    objects.insert(kDrivePath, usbDrive);

    QVariantMap unlabelled = blockObject(kDrivePath, QString(), {});
    QVariantMap unlabelledBlock = unlabelled.value(kBlockInterface).toMap();
    unlabelledBlock.insert(QStringLiteral("PreferredDevice"), QByteArray("/dev/sda3"));
    unlabelledBlock.insert(QStringLiteral("IdType"), QStringLiteral("ext4"));
    unlabelled.insert(kBlockInterface, unlabelledBlock);
    objects.insert(kBlockOne, unlabelled);

    QVariantMap systemPartition = blockObject(kDrivePath, QStringLiteral("Boot"),
        {QStringLiteral("/mnt/boot")});
    QVariantMap systemBlock = systemPartition.value(kBlockInterface).toMap();
    systemBlock.insert(QStringLiteral("HintSystem"), true);
    systemPartition.insert(kBlockInterface, systemBlock);
    objects.insert(kBlockTwo, systemPartition);

    const QVariantList drives = drivesFromManagedObjects(objects);
    QCOMPARE(drives.size(), 1);
    const QVariantMap drive = drives.first().toMap();
    QCOMPARE(drive.value(QStringLiteral("protectedMounted")).toBool(), true);
    QCOMPARE(drive.value(QStringLiteral("canRemove")).toBool(), false);
    const QVariantList volumes = drive.value(QStringLiteral("volumes")).toList();
    QCOMPARE(volumes.size(), 1);
    QCOMPARE(volumes.first().toMap().value(QStringLiteral("hasLabel")).toBool(), false);
    QCOMPARE(volumes.first().toMap().value(QStringLiteral("fsType")).toString(), QStringLiteral("ext4"));
    QCOMPARE(volumes.first().toMap().value(QStringLiteral("bytesTotal")).toLongLong(), qint64(32000000000));
    QCOMPARE(volumes.first().toMap().value(QStringLiteral("bytesAvailable")).toLongLong(), qint64(-1));
    QCOMPARE(confirmDriveRemoval(objects, kDrivePath), QStringLiteral("protected"));
}

void StorageControlTest::dbusWireManagedObjectsAndNulMountPoints()
{
    qDBusRegisterMetaType<InterfacePropertiesMap>();
    qDBusRegisterMetaType<ManagedObjectsWireMap>();

    QDBusConnection bus = QDBusConnection::sessionBus();
    QVERIFY(bus.isConnected());

    class MockUDisksObjectManager : public QDBusVirtualObject
    {
    public:
        using QDBusVirtualObject::QDBusVirtualObject;
        QString introspect(const QString &path) const override
        {
            Q_UNUSED(path)
            return QStringLiteral(
                "<node><interface name=\"org.freedesktop.DBus.ObjectManager\">"
                "<method name=\"GetManagedObjects\">"
                "<arg name=\"objects\" type=\"a{oa{sa{sv}}}\" direction=\"out\"/>"
                "</method></interface></node>");
        }
        bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
        {
            if (message.member() != QStringLiteral("GetManagedObjects"))
                return false;
            ManagedObjectsWireMap payload;
            QVariantMap driveProps;
            driveProps.insert(QStringLiteral("ConnectionBus"), QStringLiteral("usb"));
            driveProps.insert(QStringLiteral("Removable"), false);
            driveProps.insert(QStringLiteral("MediaAvailable"), true);
            driveProps.insert(QStringLiteral("Model"), QStringLiteral("USB Enclosure"));
            payload.insert(QDBusObjectPath(kDrivePath), {{kDriveInterface, driveProps}});

            QVariantMap blockProps;
            blockProps.insert(QStringLiteral("Drive"), QVariant::fromValue(QDBusObjectPath(kDrivePath)));
            blockProps.insert(QStringLiteral("IdUsage"), QStringLiteral("filesystem"));
            blockProps.insert(QStringLiteral("IdLabel"), QStringLiteral("DATOS"));
            blockProps.insert(QStringLiteral("IdType"), QStringLiteral("exfat"));
            blockProps.insert(QStringLiteral("PreferredDevice"), QByteArray("/dev/sda10\0", 11));
            blockProps.insert(QStringLiteral("Size"), quint64(53687091200));
            blockProps.insert(QStringLiteral("HintIgnore"), false);
            blockProps.insert(QStringLiteral("HintSystem"), false);
            QVariantMap fsProps;
            QDBusArgument mountPointsArg;
            mountPointsArg.beginArray(QMetaType::fromType<QByteArray>());
            mountPointsArg << QByteArray("/run/media/user/DATOS\0", 22);
            mountPointsArg.endArray();
            fsProps.insert(QStringLiteral("MountPoints"), QVariant::fromValue(mountPointsArg));
            payload.insert(QDBusObjectPath(kBlockOne),
                {{kBlockInterface, blockProps}, {kFilesystemInterface, fsProps}});

            QVariantMap unlabelledProps = blockProps;
            unlabelledProps.insert(QStringLiteral("IdLabel"), QString());
            unlabelledProps.insert(QStringLiteral("PreferredDevice"), QByteArray("/dev/sda3\0", 9));
            QVariantMap unlabelledFsProps;
            QDBusArgument emptyMountPointsArg;
            emptyMountPointsArg.beginArray(QMetaType::fromType<QByteArray>());
            emptyMountPointsArg.endArray();
            unlabelledFsProps.insert(QStringLiteral("MountPoints"), QVariant::fromValue(emptyMountPointsArg));
            payload.insert(QDBusObjectPath(kBlockTwo),
                {{kBlockInterface, unlabelledProps}, {kFilesystemInterface, unlabelledFsProps}});

            connection.send(message.createReply(QVariant::fromValue(payload)));
            return true;
        }
    };

    const QString path = QStringLiteral("/org/punchi/TestUDisks2");
    MockUDisksObjectManager mock;
    QVERIFY(bus.registerVirtualObject(path, &mock));

    QDBusMessage call = QDBusMessage::createMethodCall(bus.baseService(), path,
        QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("GetManagedObjects"));
    QDBusPendingCallWatcher watcher(bus.asyncCall(call));
    QSignalSpy finished(&watcher, &QDBusPendingCallWatcher::finished);
    QTRY_COMPARE(finished.count(), 1);
    const QDBusMessage reply = watcher.reply();
    bus.unregisterObject(path);

    QCOMPARE(reply.type(), QDBusMessage::ReplyMessage);
    QVERIFY(!reply.arguments().isEmpty());

    const QVariantMap managed = managedObjectsFromVariant(reply.arguments().first());
    const QVariantList drives = drivesFromManagedObjects(managed);
    QCOMPARE(drives.size(), 1);
    const QVariantList volumes = drives.first().toMap().value(QStringLiteral("volumes")).toList();
    QCOMPARE(volumes.size(), 2);

    const QVariantMap mountedVol = volumes.first().toMap();
    QCOMPARE(mountedVol.value(QStringLiteral("label")).toString(), QStringLiteral("DATOS"));
    QCOMPARE(mountedVol.value(QStringLiteral("mounted")).toBool(), true);
    QCOMPARE(mountedVol.value(QStringLiteral("mountPoint")).toString(),
        QStringLiteral("/run/media/user/DATOS"));
    QCOMPARE(mountedVol.value(QStringLiteral("mountPoint")).toString().size(), 21);

    const QVariantMap unlabelledVol = volumes.last().toMap();
    QCOMPARE(unlabelledVol.value(QStringLiteral("label")).toString(), QStringLiteral("sda3"));
    QCOMPARE(unlabelledVol.value(QStringLiteral("label")).toString().size(), 4);
    QCOMPARE(unlabelledVol.value(QStringLiteral("mounted")).toBool(), false);
}

void StorageControlTest::solidVolumeActionsDiscoversFilesystemActionsAndSkipsDuplicates()
{
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());
    QDir root(tempDir.path());
    QVERIFY(root.mkdir(QStringLiteral("actions")));
    QVERIFY(root.mkdir(QStringLiteral("bin")));

    auto writeExecutable = [&](const QString &name) {
        QFile exe(root.filePath(QStringLiteral("bin/") + name));
        QVERIFY(exe.open(QIODevice::WriteOnly));
        exe.write("#!/bin/sh\nexit 0\n");
        exe.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    };
    writeExecutable(QStringLiteral("gwenview_importer"));
    writeExecutable(QStringLiteral("partitionmanager"));
    writeExecutable(QStringLiteral("vlc"));

    auto writeDesktop = [&](const QString &fileName, const QByteArray &content) {
        QFile file(root.filePath(QStringLiteral("actions/") + fileName));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(content);
    };

    writeDesktop(QStringLiteral("gwenview_importer.desktop"),
        "[Desktop Entry]\n"
        "X-KDE-Solid-Predicate=[ StorageVolume.ignored == false AND StorageVolume.usage == 'FileSystem' ]\n"
        "X-KDE-AliasFor=org.kde.gwenview_importer\n"
        "Type=Service\n"
        "Actions=open;\n\n"
        "[Desktop Action open]\n"
        "Exec=gwenview_importer \"%f\" --udi \"%i\"\n"
        "Icon=gwenview\n"
        "Name=Download Photos with Gwenview\n");

    writeDesktop(QStringLiteral("open_in_partitionmanager.desktop"),
        "[Desktop Entry]\n"
        "X-KDE-Solid-Predicate=[ IS_NOT OpticalDisc AND [ StorageVolume.ignored == false AND StorageVolume.usage == 'FileSystem' ] ]\n"
        "X-KDE-AliasFor=org.kde.partitionmanager\n"
        "X-KDE-SkipMount=true\n"
        "Type=Service\n"
        "Actions=open;\n\n"
        "[Desktop Action open]\n"
        "Exec=partitionmanager \"--device=%d\"\n"
        "Icon=partitionmanager\n"
        "Name=Format or Edit with Partition Manager\n");

    // Duplicate file manager action, optical-only action, and missing binary must be excluded.
    writeDesktop(QStringLiteral("openWithFileManager.desktop"),
        "[Desktop Entry]\n"
        "X-KDE-Solid-Predicate=[ StorageVolume.ignored == false AND StorageVolume.usage == 'FileSystem' ]\n"
        "Type=Service\nActions=open;\n\n[Desktop Action open]\nExec=dolphin \"%f\"\nName=Open\n");
    writeDesktop(QStringLiteral("vlc-opendvd.desktop"),
        "[Desktop Entry]\n"
        "X-KDE-Solid-Predicate=[ StorageVolume.ignored == false AND OpticalDisc.availableContent & 'VideoDvd' ]\n"
        "Type=Service\nActions=open;\n\n[Desktop Action open]\nExec=vlc dvd://%d\nName=Play DVD\n");
    writeDesktop(QStringLiteral("missing-app.desktop"),
        "[Desktop Entry]\n"
        "X-KDE-Solid-Predicate=[ StorageVolume.ignored == false AND StorageVolume.usage == 'FileSystem' ]\n"
        "Type=Service\nActions=open;\n\n[Desktop Action open]\nExec=nonexistent-punchi-tool %f\nName=Missing\n");

    const QList<SolidVolumeAction> actions = solidVolumeActions(
        {root.filePath(QStringLiteral("actions"))},
        {root.filePath(QStringLiteral("bin"))});
    QCOMPARE(actions.size(), 2);
    QCOMPARE(actions.at(0).id, QStringLiteral("gwenview_importer:open"));
    QCOMPARE(actions.at(0).requiresMount, true);
    QCOMPARE(actions.at(0).iconName, QStringLiteral("gwenview"));
    QCOMPARE(actions.at(0).aliasFor, QStringLiteral("org.kde.gwenview_importer"));
    QCOMPARE(actions.at(1).id, QStringLiteral("open_in_partitionmanager:open"));
    QCOMPARE(actions.at(1).requiresMount, false);
    QCOMPARE(actions.at(1).skipMount, true);
}

void StorageControlTest::buildSolidActionArgumentsSubstitutesSafelyWithoutShell()
{
    bool ok = false;
    const QStringList pmArgs = buildSolidActionArguments(
        {QStringLiteral("--device=%d")},
        QString(), QStringLiteral("/dev/sda10"),
        QStringLiteral("/org/freedesktop/UDisks2/block_devices/sda10"), &ok);
    QVERIFY(ok);
    QCOMPARE(pmArgs, QStringList({QStringLiteral("--device=/dev/sda10")}));

    const QStringList gvArgs = buildSolidActionArguments(
        {QStringLiteral("%f"), QStringLiteral("--udi"), QStringLiteral("%i")},
        QStringLiteral("/run/media/user/My Drive"), QStringLiteral("/dev/sda10"),
        QStringLiteral("/org/freedesktop/UDisks2/block_devices/sda10"), &ok);
    QVERIFY(ok);
    QCOMPARE(gvArgs, QStringList({
        QStringLiteral("/run/media/user/My Drive"),
        QStringLiteral("--udi"),
        QStringLiteral("/org/freedesktop/UDisks2/block_devices/sda10")
    }));

    // Unmounted %f or malformed device/UDI fails closed.
    buildSolidActionArguments({QStringLiteral("%f")}, QString(), QStringLiteral("/dev/sda10"),
        QStringLiteral("/org/freedesktop/UDisks2/block_devices/sda10"), &ok);
    QVERIFY(!ok);
    buildSolidActionArguments({QStringLiteral("--device=%d")}, QString(), QStringLiteral("/tmp/evil"),
        QStringLiteral("/org/freedesktop/UDisks2/block_devices/sda10"), &ok);
    QVERIFY(!ok);
    buildSolidActionArguments({QStringLiteral("%i")}, QString(), QStringLiteral("/dev/sda10"),
        QStringLiteral("/invalid/udi"), &ok);
    QVERIFY(!ok);
}

void StorageControlTest::errorNamesMapToThePresentedCodes()
{
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.DeviceBusy")),
        QStringLiteral("busy"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.AlreadyMounted")),
        QStringLiteral("already-mounted"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.NotMounted")),
        QStringLiteral("not-mounted"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.NotAuthorized")),
        QStringLiteral("rejected"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.NotAuthorizedCanObtain")),
        QStringLiteral("rejected"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.TimedOut")),
        QStringLiteral("timeout"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.UDisks2.Error.Failed")),
        QStringLiteral("failed"));
    QCOMPARE(classifyError(QStringLiteral("org.freedesktop.DBus.Error.NoReply")),
        QStringLiteral("failed"));
}

QTEST_GUILESS_MAIN(StorageControlTest)
#include "storage_control_test.moc"
