// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QVariantList>
#include <QVariantMap>
#include <QString>
#include <QStringList>

// Pure parsing of the UDisks2 ObjectManager snapshot and KDE Solid device
// actions. The panel only lists removable drives with a filesystem volume, and
// it never derives an unmount or ejection from an internal or system device.
namespace PunchiStorage {
struct SolidVolumeAction {
    QString id;
    QString label;
    QString iconName;
    QString aliasFor;
    QString executable;
    QStringList execTokens;
    bool requiresMount = false;
    bool skipMount = false;
};

// Normalizes a UDisks2 ObjectManager GetManagedObjects argument (a{oa{sa{sv}}})
// or in-memory test map into QString object paths mapped to interface maps.
QVariantMap managedObjectsFromVariant(const QVariant &argument);
QVariantMap objectInterfacesFromVariant(const QVariant &value);
QVariantList drivesFromManagedObjects(const QVariantMap &managedObjects);
// Discovers KDE Solid filesystem volume actions (e.g. Gwenview, digiKam,
// Partition Manager) from installed solid/actions/*.desktop files whose
// binaries resolve on disk, omitting duplicate file-manager entries.
QList<SolidVolumeAction> solidVolumeActions(const QStringList &actionDirectories,
    const QStringList &searchPaths = {});
QList<SolidVolumeAction> solidVolumeActions();
// Substitutes %f, %d, and %i safely inside split argv tokens without invoking a shell.
QStringList buildSolidActionArguments(const QStringList &execTokens,
    const QString &mountPoint, const QString &deviceNode, const QString &udi, bool *ok = nullptr);
// Inspects every filesystem of a drive, including the volumes the panel hides.
// Returns "confirmed" only when no relevant mount remains, "protected" when a
// hidden or system volume is still mounted, "busy" when a visible volume is
// still mounted, and "disconnected" when the drive is no longer present.
QString confirmDriveRemoval(const QVariantMap &managedObjects, const QString &drivePath);
// Maps a UDisks2 error name to the small code set the panel presents.
QString classifyError(const QString &errorName);
bool isRemovable(const QVariantMap &driveProperties);
}
