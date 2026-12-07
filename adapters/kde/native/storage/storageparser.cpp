// SPDX-License-Identifier: GPL-3.0-or-later
#include "storageparser.h"

#include <QDBusArgument>
#include <QDBusObjectPath>
#include <QDir>
#include <QFileInfo>
#include <QHash>
#include <QStorageInfo>
#include <QStringList>

#include <algorithm>

namespace {
const QString kDriveInterface = QStringLiteral("org.freedesktop.UDisks2.Drive");
const QString kBlockInterface = QStringLiteral("org.freedesktop.UDisks2.Block");
const QString kFilesystemInterface = QStringLiteral("org.freedesktop.UDisks2.Filesystem");

QVariantMap objectInterfaces(const QVariant &value)
{
    if (value.metaType().id() == qMetaTypeId<QDBusArgument>()) {
        QDBusArgument argument = value.value<QDBusArgument>();
        QVariantMap map;
        argument >> map;
        return map;
    }
    return value.toMap();
}

QString stringValue(const QVariant &value)
{
    if (value.metaType().id() == qMetaTypeId<QDBusObjectPath>())
        return value.value<QDBusObjectPath>().path();
    if (value.metaType().id() == QMetaType::QByteArray) {
        QByteArray bytes = value.toByteArray();
        const int nul = bytes.indexOf('\0');
        if (nul >= 0) bytes.truncate(nul);
        return QString::fromUtf8(bytes);
    }
    return value.toString();
}

QStringList mountPoints(const QVariant &value)
{
    QStringList points;
    if (value.metaType().id() == qMetaTypeId<QDBusArgument>()) {
        const QDBusArgument argument = value.value<QDBusArgument>();
        if (argument.currentSignature() == QStringLiteral("aay")) {
            QList<QByteArray> rawPoints;
            argument >> rawPoints;
            for (const QByteArray &raw : rawPoints) {
                const QString point = stringValue(raw);
                if (!point.isEmpty()) points.append(point);
            }
            return points;
        }
        QVariantList list;
        argument >> list;
        for (const QVariant &entry : list) {
            const QString point = stringValue(entry);
            if (!point.isEmpty()) points.append(point);
        }
        return points;
    }
    if (value.metaType() == QMetaType::fromType<QList<QByteArray>>()) {
        const auto rawPoints = value.value<QList<QByteArray>>();
        for (const QByteArray &raw : rawPoints) {
            const QString point = stringValue(raw);
            if (!point.isEmpty()) points.append(point);
        }
        return points;
    }
    for (const QVariant &entry : value.toList()) {
        const QString point = stringValue(entry);
        if (!point.isEmpty()) points.append(point);
    }
    return points;
}

QString baseName(const QString &path)
{
    const int slash = path.lastIndexOf(QLatin1Char('/'));
    return slash >= 0 ? path.mid(slash + 1) : path;
}
}

namespace PunchiStorage {

QVariantMap objectInterfacesFromVariant(const QVariant &value)
{
    return objectInterfaces(value);
}

QVariantMap managedObjectsFromVariant(const QVariant &argument)
{
    if (argument.metaType().id() != qMetaTypeId<QDBusArgument>())
        return argument.toMap();
    const QDBusArgument objects = argument.value<QDBusArgument>();
    if (objects.currentType() != QDBusArgument::MapType)
        return {};
    QVariantMap result;
    objects.beginMap();
    while (!objects.atEnd()) {
        QDBusObjectPath path;
        objects.beginMapEntry();
        objects >> path;
        QVariantMap interfaces;
        if (objects.currentType() == QDBusArgument::MapType) {
            objects.beginMap();
            while (!objects.atEnd()) {
                QString interfaceName;
                QVariantMap properties;
                objects.beginMapEntry();
                objects >> interfaceName >> properties;
                objects.endMapEntry();
                interfaces.insert(interfaceName, properties);
            }
            objects.endMap();
        }
        objects.endMapEntry();
        result.insert(path.path(), interfaces);
    }
    objects.endMap();
    return result;
}

bool isRemovable(const QVariantMap &driveProperties)
{
    // UDisks2 exposes removable hints for flash media and ConnectionBus "usb" for
    // USB enclosures/docks whose underlying disk reports Removable = false.
    return driveProperties.value(QStringLiteral("Removable")).toBool()
        || driveProperties.value(QStringLiteral("MediaRemovable")).toBool()
        || driveProperties.value(QStringLiteral("ConnectionBus")).toString() == QStringLiteral("usb");
}

QVariantList drivesFromManagedObjects(const QVariantMap &managedObjects)
{
    struct DriveEntry {
        QString id;
        QVariantMap properties;
        QVariantList volumes;
        int mountedCount = 0;
        int protectedMountedCount = 0;
    };
    QHash<QString, DriveEntry> drives;

    for (auto object = managedObjects.constBegin(); object != managedObjects.constEnd(); ++object) {
        const QVariantMap interfaces = objectInterfaces(object.value());
        if (interfaces.contains(kDriveInterface)) {
            const QVariantMap properties = objectInterfaces(interfaces.value(kDriveInterface));
            DriveEntry entry;
            entry.id = object.key();
            entry.properties = properties;
            drives.insert(entry.id, entry);
        }
    }

    for (auto object = managedObjects.constBegin(); object != managedObjects.constEnd(); ++object) {
        const QVariantMap interfaces = objectInterfaces(object.value());
        const QVariantMap block = objectInterfaces(interfaces.value(kBlockInterface));
        if (block.isEmpty()) continue;
        const QString driveId = stringValue(block.value(QStringLiteral("Drive")));
        if (driveId.isEmpty() || !drives.contains(driveId)) continue;
        if (stringValue(block.value(QStringLiteral("IdUsage"))) != QStringLiteral("filesystem"))
            continue;
        const QVariantMap filesystem = objectInterfaces(interfaces.value(kFilesystemInterface));
        const QStringList points = mountPoints(filesystem.value(QStringLiteral("MountPoints")));
        // Hidden and system volumes are not rows, but their mounts still decide
        // whether the whole drive may be announced as safe to remove.
        const bool protectedVolume = block.value(QStringLiteral("HintIgnore")).toBool()
            || block.value(QStringLiteral("HintSystem")).toBool()
            || points.contains(QStringLiteral("/"));
        if (!points.isEmpty()) {
            ++drives[driveId].mountedCount;
            if (protectedVolume) ++drives[driveId].protectedMountedCount;
        }
        if (protectedVolume) continue;
        const QString rawLabel = stringValue(block.value(QStringLiteral("IdLabel")));
        QString label = rawLabel;
        const QString device = stringValue(block.value(QStringLiteral("PreferredDevice")));
        if (label.isEmpty()) label = baseName(device);
        if (label.isEmpty()) label = baseName(object.key());
        QString mountPoint = points.isEmpty() ? QString() : points.first();
        qint64 volumeSize = block.value(QStringLiteral("Size")).toLongLong();
        qint64 bytesTotal = volumeSize;
        qint64 bytesAvailable = -1;
        if (!mountPoint.isEmpty() && QDir(mountPoint).exists()) {
            const QStorageInfo storageInfo(mountPoint);
            const QString canonicalMount = QFileInfo(mountPoint).canonicalFilePath();
            if (storageInfo.isValid() && storageInfo.isReady()
                    && (storageInfo.rootPath() == mountPoint || storageInfo.rootPath() == canonicalMount)) {
                if (storageInfo.bytesTotal() > 0)
                    bytesTotal = storageInfo.bytesTotal();
                bytesAvailable = storageInfo.bytesAvailable();
            }
        }
        QVariantMap volume;
        volume.insert(QStringLiteral("path"), object.key());
        volume.insert(QStringLiteral("label"), label);
        volume.insert(QStringLiteral("hasLabel"), !rawLabel.isEmpty());
        volume.insert(QStringLiteral("fsType"), stringValue(block.value(QStringLiteral("IdType"))));
        volume.insert(QStringLiteral("mountPoint"), mountPoint);
        volume.insert(QStringLiteral("mounted"), !points.isEmpty());
        volume.insert(QStringLiteral("size"), volumeSize);
        volume.insert(QStringLiteral("bytesTotal"), bytesTotal);
        volume.insert(QStringLiteral("bytesAvailable"), bytesAvailable);
        drives[driveId].volumes.append(volume);
    }

    QVariantList result;
    for (auto drive = drives.begin(); drive != drives.end(); ++drive) {
        std::sort(drive->volumes.begin(), drive->volumes.end(),
            [](const QVariant &first, const QVariant &second) {
                const QVariantMap firstMap = first.toMap();
                const QVariantMap secondMap = second.toMap();
                const QString firstName = firstMap.value(QStringLiteral("label")).toString();
                const QString secondName = secondMap.value(QStringLiteral("label")).toString();
                if (firstName == secondName)
                    return firstMap.value(QStringLiteral("path")).toString()
                        < secondMap.value(QStringLiteral("path")).toString();
                return firstName < secondName;
            });
    }
    for (auto drive = drives.constBegin(); drive != drives.constEnd(); ++drive) {
        if (drive->volumes.isEmpty()) continue;
        if (!isRemovable(drive->properties)) continue;
        if (drive->properties.contains(QStringLiteral("MediaAvailable"))
                && !drive->properties.value(QStringLiteral("MediaAvailable")).toBool())
            continue;
        QString name = drive->properties.value(QStringLiteral("Vendor")).toString().trimmed();
        const QString model = drive->properties.value(QStringLiteral("Model")).toString().trimmed();
        if (!model.isEmpty()) name = name.isEmpty() ? model : name + QLatin1Char(' ') + model;
        if (name.isEmpty()) name = drive->properties.value(QStringLiteral("Id")).toString();
        if (name.isEmpty() && !drive->volumes.isEmpty())
            name = drive->volumes.first().toMap().value(QStringLiteral("label")).toString();
        QVariantMap entry;
        entry.insert(QStringLiteral("id"), drive->id);
        entry.insert(QStringLiteral("name"), name);
        entry.insert(QStringLiteral("volumes"), drive->volumes);
        entry.insert(QStringLiteral("mountedCount"), drive->mountedCount);
        entry.insert(QStringLiteral("protectedMounted"), drive->protectedMountedCount > 0);
        entry.insert(QStringLiteral("canRemove"), drive->protectedMountedCount == 0);
        entry.insert(QStringLiteral("ejectable"),
            drive->properties.value(QStringLiteral("Ejectable")).toBool());
        result.append(entry);
    }

    std::sort(result.begin(), result.end(), [](const QVariant &first, const QVariant &second) {
        const QString firstName = first.toMap().value(QStringLiteral("name")).toString();
        const QString secondName = second.toMap().value(QStringLiteral("name")).toString();
        if (firstName == secondName)
            return first.toMap().value(QStringLiteral("id")).toString()
                < second.toMap().value(QStringLiteral("id")).toString();
        return firstName < secondName;
    });
    return result;
}

QString confirmDriveRemoval(const QVariantMap &managedObjects, const QString &drivePath)
{
    bool driveFound = false;
    bool protectedMounted = false;
    bool visibleMounted = false;
    for (auto object = managedObjects.constBegin(); object != managedObjects.constEnd(); ++object) {
        const QVariantMap interfaces = objectInterfaces(object.value());
        if (object.key() == drivePath && interfaces.contains(kDriveInterface)) {
            driveFound = true;
            continue;
        }
        const QVariantMap block = objectInterfaces(interfaces.value(kBlockInterface));
        if (block.isEmpty()
                || stringValue(block.value(QStringLiteral("Drive"))) != drivePath)
            continue;
        if (stringValue(block.value(QStringLiteral("IdUsage"))) != QStringLiteral("filesystem"))
            continue;
        const QVariantMap filesystem = objectInterfaces(interfaces.value(kFilesystemInterface));
        const QStringList points = mountPoints(filesystem.value(QStringLiteral("MountPoints")));
        if (points.isEmpty()) continue;
        if (block.value(QStringLiteral("HintIgnore")).toBool()
                || block.value(QStringLiteral("HintSystem")).toBool()
                || points.contains(QStringLiteral("/")))
            protectedMounted = true;
        else
            visibleMounted = true;
    }
    if (!driveFound) return QStringLiteral("disconnected");
    if (protectedMounted) return QStringLiteral("protected");
    if (visibleMounted) return QStringLiteral("busy");
    return QStringLiteral("confirmed");
}

QString classifyError(const QString &errorName)
{
    if (errorName.endsWith(QStringLiteral("DeviceBusy"))
            || errorName.endsWith(QStringLiteral("AlreadyUnmounting")))
        return QStringLiteral("busy");
    if (errorName.endsWith(QStringLiteral("AlreadyMounted")))
        return QStringLiteral("already-mounted");
    if (errorName.endsWith(QStringLiteral("NotMounted")))
        return QStringLiteral("not-mounted");
    if (errorName.endsWith(QStringLiteral("TimedOut")))
        return QStringLiteral("timeout");
    if (errorName.contains(QStringLiteral("NotAuthorized")))
        return QStringLiteral("rejected");
    return QStringLiteral("failed");
}
}
