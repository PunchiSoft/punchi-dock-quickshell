// SPDX-License-Identifier: GPL-3.0-or-later
#include "storageparser.h"

#include <KConfigGroup>
#include <KDesktopFile>
#include <KShell>
#include <QDBusArgument>
#include <QDBusObjectPath>
#include <QDir>
#include <QFileInfo>
#include <QHash>
#include <QSet>
#include <QStandardPaths>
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
        QString deviceNode = stringValue(block.value(QStringLiteral("PreferredDevice")));
        if (deviceNode.isEmpty()) deviceNode = stringValue(block.value(QStringLiteral("Device")));
        if (label.isEmpty()) label = baseName(deviceNode);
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
        volume.insert(QStringLiteral("deviceNode"), deviceNode);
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

namespace {
bool predicateMatchesFilesystemVolume(const QString &predicate)
{
    if (!predicate.contains(QStringLiteral("StorageVolume.usage == 'FileSystem'")))
        return false;
    if (predicate.contains(QStringLiteral("OpticalDisc.availableContent")))
        return false;
    return true;
}

QString resolveExecutable(const QString &program, const QStringList &searchPaths)
{
    if (program.isEmpty()) return {};
    if (QDir::isAbsolutePath(program)) {
        const QFileInfo info(program);
        return info.exists() && info.isFile() && info.isExecutable() ? info.canonicalFilePath() : QString();
    }
    return QStandardPaths::findExecutable(program, searchPaths);
}

bool tokensContainPlaceholder(const QStringList &tokens, const QString &placeholder)
{
    for (const QString &token : tokens) {
        if (token.contains(placeholder)) return true;
    }
    return false;
}
}

QList<SolidVolumeAction> solidVolumeActions(const QStringList &actionDirectories,
    const QStringList &searchPaths)
{
    QList<SolidVolumeAction> actions;
    QSet<QString> seenFiles;
    for (const QString &dirPath : actionDirectories) {
        const QDir dir(dirPath);
        if (!dir.exists()) continue;
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")},
            QDir::Files | QDir::Readable, QDir::Name);
        for (const QString &fileName : files) {
            if (seenFiles.contains(fileName)) continue;
            seenFiles.insert(fileName);
            // Primary Open / Mount and open controls already open in KDE's file manager.
            if (fileName == QStringLiteral("openWithFileManager.desktop")) continue;

            const QString fullPath = dir.filePath(fileName);
            KDesktopFile desktop(fullPath);
            const KConfigGroup top = desktop.desktopGroup();
            if (top.readEntry(QStringLiteral("Type")) != QStringLiteral("Service"))
                continue;
            const QString predicate = top.readEntry(QStringLiteral("X-KDE-Solid-Predicate"));
            if (!predicateMatchesFilesystemVolume(predicate))
                continue;
            const QStringList actionIds = desktop.readActions();
            if (actionIds.isEmpty()) continue;

            const bool skipMount = top.readEntry(QStringLiteral("X-KDE-SkipMount"), false);
            const QString aliasFor = top.readEntry(QStringLiteral("X-KDE-AliasFor")).trimmed();
            for (const QString &actionKey : actionIds) {
                const KConfigGroup actionGroup = desktop.actionGroup(actionKey);
                const QString label = actionGroup.readEntry(QStringLiteral("Name")).trimmed();
                const QString execLine = actionGroup.readEntry(QStringLiteral("Exec")).trimmed();
                if (label.isEmpty() || execLine.isEmpty()) continue;

                KShell::Errors splitError = KShell::NoError;
                QStringList tokens = KShell::splitArgs(execLine, KShell::NoOptions, &splitError);
                if (splitError != KShell::NoError || tokens.isEmpty()) continue;

                const QString resolved = resolveExecutable(tokens.first(), searchPaths);
                if (resolved.isEmpty()) continue;

                SolidVolumeAction entry;
                entry.id = fileName.chopped(8) + QLatin1Char(':') + actionKey;
                entry.label = label;
                entry.iconName = actionGroup.readEntry(QStringLiteral("Icon")).trimmed();
                if (entry.iconName.isEmpty()) entry.iconName = QStringLiteral("system-run");
                entry.aliasFor = aliasFor;
                entry.executable = resolved;
                tokens.removeFirst();
                entry.execTokens = tokens;
                entry.skipMount = skipMount;
                entry.requiresMount = !skipMount && tokensContainPlaceholder(tokens, QStringLiteral("%f"));
                actions.append(entry);
                break;
            }
        }
    }
    std::sort(actions.begin(), actions.end(), [](const SolidVolumeAction &a, const SolidVolumeAction &b) {
        if (a.label == b.label) return a.id < b.id;
        return QString::localeAwareCompare(a.label, b.label) < 0;
    });
    return actions;
}

QList<SolidVolumeAction> solidVolumeActions()
{
    const QStringList dirs = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation,
        QStringLiteral("solid/actions"), QStandardPaths::LocateDirectory);
    return solidVolumeActions(dirs);
}

QStringList buildSolidActionArguments(const QStringList &execTokens,
    const QString &mountPoint, const QString &deviceNode, const QString &udi, bool *ok)
{
    if (ok) *ok = false;
    if (!udi.startsWith(QStringLiteral("/org/freedesktop/UDisks2/")))
        return {};

    QStringList args;
    for (const QString &token : execTokens) {
        if (token == QStringLiteral("%u") || token == QStringLiteral("%U")
                || token == QStringLiteral("%F") || token == QStringLiteral("%c")
                || token == QStringLiteral("%k") || token == QStringLiteral("%m")) {
            continue;
        }
        if (token.contains(QStringLiteral("%f")) && mountPoint.isEmpty())
            return {};
        if (token.contains(QStringLiteral("%d")) && !deviceNode.startsWith(QStringLiteral("/dev/")))
            return {};

        QString out;
        out.reserve(token.size() + 32);
        for (int i = 0; i < token.size(); ++i) {
            if (token.at(i) == QLatin1Char('%') && i + 1 < token.size()) {
                const QChar code = token.at(i + 1);
                if (code == QLatin1Char('f')) {
                    out.append(mountPoint);
                    ++i;
                    continue;
                }
                if (code == QLatin1Char('d')) {
                    out.append(deviceNode);
                    ++i;
                    continue;
                }
                if (code == QLatin1Char('i')) {
                    out.append(udi);
                    ++i;
                    continue;
                }
                if (code == QLatin1Char('%')) {
                    out.append(QLatin1Char('%'));
                    ++i;
                    continue;
                }
            }
            out.append(token.at(i));
        }
        if (!out.isEmpty()) args.append(out);
    }
    if (ok) *ok = true;
    return args;
}
}
