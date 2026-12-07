// SPDX-License-Identifier: GPL-3.0-or-later
#include "storagecontrol.h"
#include "storageparser.h"

#include <KIO/CommandLauncherJob>
#include <KIO/OpenUrlJob>
#include <KJob>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QFileInfo>
#include <QUrl>
#include <QVariant>

namespace {
const QString kService = QStringLiteral("org.freedesktop.UDisks2");
const QString kManagerPath = QStringLiteral("/org/freedesktop/UDisks2");
const QString kObjectManager = QStringLiteral("org.freedesktop.DBus.ObjectManager");
const QString kProperties = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kFilesystem = QStringLiteral("org.freedesktop.UDisks2.Filesystem");
const QString kBlock = QStringLiteral("org.freedesktop.UDisks2.Block");
const QString kDrive = QStringLiteral("org.freedesktop.UDisks2.Drive");

QVariantMap managedObjectsFromReply(const QDBusMessage &reply)
{
    if (reply.arguments().isEmpty()) return {};
    return PunchiStorage::managedObjectsFromVariant(reply.arguments().first());
}
}

StorageControl::StorageControl(QObject *parent) : QObject(parent)
{
    m_refreshTimer.setSingleShot(true);
    m_refreshTimer.setInterval(0);
    connect(&m_refreshTimer, &QTimer::timeout, this, &StorageControl::refreshNow);
}

void StorageControl::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring) return;
    m_monitoring = monitoring;
    emit monitoringChanged();
    if (monitoring) {
        QDBusConnection bus = QDBusConnection::systemBus();
        if (m_watcher == nullptr) {
            m_watcher = new QDBusServiceWatcher(kService, bus,
                QDBusServiceWatcher::WatchForOwnerChange, this);
            connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged,
                this, &StorageControl::onServiceOwnerChanged);
        }
        setAvailable(bus.isConnected()
            && bus.interface()->isServiceRegistered(kService));
        refreshVolumeActions();
        if (available()) {
            subscribe();
            refreshNow();
        }
    } else {
        resetOperation();
        m_subscribed = false;
        m_hasInitialSnapshot = false;
        m_knownDriveIds.clear();
        m_subscribedPaths.clear();
        clearDevices();
        setAvailable(false);
    }
}

void StorageControl::setAvailable(bool available)
{
    if (m_available == available) return;
    m_available = available;
    emit availableChanged();
}

void StorageControl::subscribe()
{
    if (m_subscribed) return;
    QDBusConnection bus = QDBusConnection::systemBus();
    if (!bus.isConnected()) return;
    m_subscribed = true;
    bus.connect(kService, kManagerPath, kObjectManager, QStringLiteral("InterfacesAdded"),
        this, SLOT(onInterfacesAdded(QDBusObjectPath,QVariantMap)));
    bus.connect(kService, kManagerPath, kObjectManager, QStringLiteral("InterfacesRemoved"),
        this, SLOT(onInterfacesRemoved(QDBusObjectPath,QStringList)));
}

void StorageControl::ensurePropertySubscriptions(const QVariantMap &objects)
{
    QDBusConnection bus = QDBusConnection::systemBus();
    for (auto object = objects.constBegin(); object != objects.constEnd(); ++object) {
        const QVariantMap interfaces = PunchiStorage::objectInterfacesFromVariant(object.value());
        if (!interfaces.contains(kBlock) && !interfaces.contains(kDrive)) continue;
        if (m_subscribedPaths.contains(object.key())) continue;
        if (bus.connect(kService, object.key(), kProperties,
                QStringLiteral("PropertiesChanged"), this,
                SLOT(onPropertiesChanged(QString,QVariantMap,QStringList))))
            m_subscribedPaths.insert(object.key());
    }
}

void StorageControl::onServiceOwnerChanged(const QString &service, const QString &oldOwner,
    const QString &newOwner)
{
    Q_UNUSED(service)
    Q_UNUSED(oldOwner)
    if (!m_monitoring) return;
    if (newOwner.isEmpty()) {
        m_hasInitialSnapshot = false;
        m_knownDriveIds.clear();
        clearDevices();
        setAvailable(false);
        if (m_pending) finishOperation(false, QStringLiteral("disconnected"));
        return;
    }
    setAvailable(true);
    subscribe();
    refreshNow();
}

void StorageControl::onInterfacesAdded(const QDBusObjectPath &path, const QVariantMap &interfaces)
{
    Q_UNUSED(path)
    Q_UNUSED(interfaces)
    if (!m_monitoring) return;
    scheduleRefresh();
}

void StorageControl::onInterfacesRemoved(const QDBusObjectPath &path,
    const QStringList &interfaces)
{
    Q_UNUSED(interfaces)
    if (!m_monitoring || !m_pending) {
        scheduleRefresh();
        return;
    }
    const QString removed = path.path();
    if (removed == m_pendingTarget || removed == m_currentBlock
            || (m_pendingKind == QStringLiteral("remove") && removed == m_pendingDrive))
        finishOperation(false, QStringLiteral("disconnected"));
    scheduleRefresh();
}

void StorageControl::onPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    Q_UNUSED(interfaceName)
    Q_UNUSED(changed)
    Q_UNUSED(invalidated)
    if (!m_monitoring) return;
    scheduleRefresh();
}

void StorageControl::refresh()
{
    if (available()) scheduleRefresh();
}

void StorageControl::scheduleRefresh()
{
    if (available()) m_refreshTimer.start();
}

void StorageControl::refreshNow()
{
    if (!available()) return;
    QDBusMessage message = QDBusMessage::createMethodCall(kService, kManagerPath,
        kObjectManager, QStringLiteral("GetManagedObjects"));
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::systemBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || call->isError()) return;
            const QVariantMap objects = managedObjectsFromReply(call->reply());
            ensurePropertySubscriptions(objects);
            applyDevices(PunchiStorage::drivesFromManagedObjects(objects));
        });
}

void StorageControl::applyDevices(const QVariantList &devices)
{
    QSet<QString> nextIds;
    QList<QPair<QString, QString>> addedDrives;
    for (const QVariant &device : devices) {
        const QVariantMap drive = device.toMap();
        const QString id = drive.value(QStringLiteral("id")).toString();
        if (id.isEmpty()) continue;
        nextIds.insert(id);
        if (m_hasInitialSnapshot && !m_knownDriveIds.contains(id))
            addedDrives.append({id, drive.value(QStringLiteral("name")).toString()});
    }
    const bool suppressHotplug = !m_hasInitialSnapshot;
    m_knownDriveIds = nextIds;
    m_hasInitialSnapshot = true;

    if (m_devices != devices) {
        m_devices = devices;
        emit devicesChanged();
    }
    if (!suppressHotplug) {
        for (const auto &added : addedDrives)
            emit driveConnected(added.first, added.second);
    }
}

void StorageControl::clearDevices()
{
    if (m_devices.isEmpty()) return;
    m_devices.clear();
    emit devicesChanged();
}

bool StorageControl::findVolume(const QString &blockPath, bool *mounted,
    QString *driveId, QString *mountPoint, QString *deviceNode) const
{
    for (const QVariant &device : m_devices) {
        const QVariantMap drive = device.toMap();
        const QVariantList volumes = drive.value(QStringLiteral("volumes")).toList();
        for (const QVariant &volumeValue : volumes) {
            const QVariantMap volume = volumeValue.toMap();
            if (volume.value(QStringLiteral("path")).toString() != blockPath) continue;
            if (mounted) *mounted = volume.value(QStringLiteral("mounted")).toBool();
            if (driveId) *driveId = drive.value(QStringLiteral("id")).toString();
            if (mountPoint) *mountPoint = volume.value(QStringLiteral("mountPoint")).toString();
            if (deviceNode) *deviceNode = volume.value(QStringLiteral("deviceNode")).toString();
            return true;
        }
    }
    return false;
}

void StorageControl::refreshVolumeActions()
{
    const QList<PunchiStorage::SolidVolumeAction> discovered = PunchiStorage::solidVolumeActions();
    QVariantList nextPublic;
    nextPublic.reserve(discovered.size());
    for (const auto &action : discovered) {
        QVariantMap item;
        item.insert(QStringLiteral("id"), action.id);
        item.insert(QStringLiteral("label"), action.label);
        item.insert(QStringLiteral("iconName"), action.iconName);
        item.insert(QStringLiteral("requiresMount"), action.requiresMount);
        nextPublic.append(item);
    }
    m_solidActions = discovered;
    if (m_publicVolumeActions != nextPublic) {
        m_publicVolumeActions = nextPublic;
        emit volumeActionsChanged();
    }
}

const PunchiStorage::SolidVolumeAction *StorageControl::findSolidAction(const QString &actionId) const
{
    for (const auto &action : m_solidActions) {
        if (action.id == actionId) return &action;
    }
    return nullptr;
}

bool StorageControl::launchSolidAction(const PunchiStorage::SolidVolumeAction &action,
    const QString &mountPoint, const QString &deviceNode, const QString &udi)
{
    bool ok = false;
    const QStringList args = PunchiStorage::buildSolidActionArguments(
        action.execTokens, mountPoint, deviceNode, udi, &ok);
    if (!ok || action.executable.isEmpty()) return false;
    auto *job = new KIO::CommandLauncherJob(action.executable, args, this);
    if (!action.aliasFor.isEmpty())
        job->setDesktopName(action.aliasFor);
    job->setUiDelegate(nullptr);
    job->start();
    return true;
}

quint64 StorageControl::beginPendingOperation(const QString &kind, const QString &target)
{
    const quint64 generation = ++m_generation;
    m_pendingKind = kind;
    m_pendingTarget = target;
    m_pendingDrive.clear();
    m_pendingActionId.clear();
    m_remainingBlocks.clear();
    m_lastOperation = m_pendingKind;
    m_lastTarget = m_pendingTarget;
    m_lastSuccess = false;
    m_lastError.clear();
    m_pending = true;
    emit pendingChanged();
    emit pendingTargetChanged();
    emit lastResultChanged();
    return generation;
}

bool StorageControl::launchFolder(const QString &mountPoint)
{
    if (mountPoint.isEmpty() || !mountPoint.startsWith(QLatin1Char('/')))
        return false;
    const QFileInfo info(mountPoint);
    if (!info.exists() || !info.isDir()) return false;
    auto *job = new KIO::OpenUrlJob(QUrl::fromLocalFile(info.canonicalFilePath()),
        QStringLiteral("inode/directory"), this);
    job->setUiDelegate(nullptr);
    job->start();
    return true;
}

bool StorageControl::mountVolume(const QString &blockPath)
{
    return beginMount(blockPath, false);
}

bool StorageControl::mountAndOpenVolume(const QString &blockPath)
{
    return beginMount(blockPath, true);
}

bool StorageControl::openVolume(const QString &blockPath)
{
    if (!available() || m_pending) return false;
    bool mounted = false;
    QString driveId;
    QString mountPoint;
    if (!findVolume(blockPath, &mounted, &driveId, &mountPoint) || !mounted)
        return false;
    const bool opened = launchFolder(mountPoint);
    if (!opened) {
        m_lastOperation = QStringLiteral("open");
        m_lastTarget = blockPath;
        m_lastSuccess = false;
        m_lastError = QStringLiteral("open-failed");
        emit lastResultChanged();
        emit operationFinished(m_lastOperation, m_lastTarget, false, m_lastError);
    }
    return opened;
}

bool StorageControl::beginMount(const QString &blockPath, bool openAfterMount,
    const QString &pendingActionId)
{
    if (!available() || m_pending) return false;
    bool mounted = false;
    QString driveId;
    QString mountPoint;
    if (!findVolume(blockPath, &mounted, &driveId, &mountPoint)) return false;
    if (mounted) {
        if (!openAfterMount) return false;
        return openVolume(blockPath);
    }
    const QString kind = !pendingActionId.isEmpty() ? QStringLiteral("action")
        : (openAfterMount ? QStringLiteral("mount-open") : QStringLiteral("mount"));
    const quint64 generation = beginPendingOperation(kind, blockPath);
    m_pendingActionId = pendingActionId;
    startMount(blockPath, generation, openAfterMount, pendingActionId);
    return true;
}

void StorageControl::startMount(const QString &blockPath, quint64 generation, bool openAfterMount,
    const QString &pendingActionId)
{
    if (generation != m_generation) return;
    m_currentBlock = blockPath;
    QDBusMessage message = QDBusMessage::createMethodCall(kService, blockPath,
        kFilesystem, QStringLiteral("Mount"));
    message << QVariantMap{};
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::systemBus().asyncCall(message, 30000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation, blockPath, openAfterMount, pendingActionId](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_pending || !m_monitoring || generation != m_generation
                    || m_currentBlock != blockPath) return;
            if (call->isError()) {
                finishOperation(false, PunchiStorage::classifyError(call->error().name()));
                return;
            }
            const QDBusPendingReply<QString> reply = *call;
            const QString mountPath = reply.isValid() ? reply.value() : QString();
            if (!pendingActionId.isEmpty()) {
                const auto *action = findSolidAction(pendingActionId);
                QString deviceNode;
                bool mounted = false;
                QString driveId;
                findVolume(blockPath, &mounted, &driveId, nullptr, &deviceNode);
                if (!action || !launchSolidAction(*action, mountPath, deviceNode, blockPath)) {
                    finishOperation(false, QStringLiteral("action-failed"));
                    return;
                }
                finishOperation(true, QString());
                return;
            }
            if (openAfterMount && !launchFolder(mountPath)) {
                finishOperation(false, QStringLiteral("open-failed"));
                return;
            }
            finishOperation(true, QString());
        });
}

bool StorageControl::checkVolume(const QString &blockPath)
{
    if (!available() || m_pending) return false;
    bool mounted = false;
    QString driveId;
    if (!findVolume(blockPath, &mounted, &driveId) || mounted) return false;
    const quint64 generation = beginPendingOperation(QStringLiteral("check"), blockPath);
    startCheck(blockPath, generation);
    return true;
}

void StorageControl::startCheck(const QString &blockPath, quint64 generation)
{
    if (generation != m_generation) return;
    m_currentBlock = blockPath;
    QDBusMessage message = QDBusMessage::createMethodCall(kService, blockPath,
        kFilesystem, QStringLiteral("Check"));
    message << QVariantMap{};
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::systemBus().asyncCall(message, 60000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation, blockPath](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_pending || !m_monitoring || generation != m_generation
                    || m_currentBlock != blockPath) return;
            if (call->isError()) {
                finishOperation(false, PunchiStorage::classifyError(call->error().name()));
                return;
            }
            const QDBusPendingReply<bool> reply = *call;
            if (!reply.isValid()) {
                finishOperation(false, QStringLiteral("failed"));
                return;
            }
            if (!reply.value()) {
                finishOperation(false, QStringLiteral("check-errors"));
                return;
            }
            finishOperation(true, QString());
        });
}

bool StorageControl::triggerVolumeAction(const QString &blockPath, const QString &actionId)
{
    if (!available() || m_pending) return false;
    const auto *action = findSolidAction(actionId);
    if (!action) return false;
    bool mounted = false;
    QString driveId;
    QString mountPoint;
    QString deviceNode;
    if (!findVolume(blockPath, &mounted, &driveId, &mountPoint, &deviceNode)) return false;
    if (action->requiresMount && !mounted)
        return beginMount(blockPath, false, actionId);
    const bool launched = launchSolidAction(*action, mountPoint, deviceNode, blockPath);
    if (!launched) {
        m_lastOperation = QStringLiteral("action");
        m_lastTarget = blockPath;
        m_lastSuccess = false;
        m_lastError = QStringLiteral("action-failed");
        emit lastResultChanged();
        emit operationFinished(m_lastOperation, m_lastTarget, false, m_lastError);
    }
    return launched;
}

bool StorageControl::unmountVolume(const QString &blockPath)
{
    if (!available() || m_pending) return false;
    bool mounted = false;
    QString driveId;
    if (!findVolume(blockPath, &mounted, &driveId) || !mounted) return false;
    const quint64 generation = beginPendingOperation(QStringLiteral("unmount"), blockPath);
    startUnmount(blockPath, generation);
    return true;
}

bool StorageControl::removeDrive(const QString &drivePath)
{
    if (!available() || m_pending) return false;
    QVariantMap drive;
    bool found = false;
    for (const QVariant &device : m_devices) {
        if (device.toMap().value(QStringLiteral("id")).toString() != drivePath) continue;
        drive = device.toMap();
        found = true;
        break;
    }
    if (!found) return false;
    if (drive.value(QStringLiteral("canRemove"), true).toBool() == false) return false;
    const quint64 generation = ++m_generation;
    m_pendingKind = QStringLiteral("remove");
    m_pendingTarget = drivePath;
    m_pendingDrive = drivePath;
    m_remainingBlocks.clear();
    const QVariantList volumes = drive.value(QStringLiteral("volumes")).toList();
    for (const QVariant &volumeValue : volumes) {
        const QVariantMap volume = volumeValue.toMap();
        if (volume.value(QStringLiteral("mounted")).toBool())
            m_remainingBlocks.append(volume.value(QStringLiteral("path")).toString());
    }
    m_lastOperation = m_pendingKind;
    m_lastTarget = m_pendingTarget;
    m_lastSuccess = false;
    m_lastError.clear();
    m_pending = true;
    emit pendingChanged();
    emit pendingTargetChanged();
    emit lastResultChanged();
    if (m_remainingBlocks.isEmpty()) {
        // Every visible filesystem is already unmounted, but hidden mounts and
        // concurrent changes still need a provider snapshot before success.
        confirmDriveRemoval(generation);
        return true;
    }
    advance();
    return true;
}

void StorageControl::advance()
{
    if (!m_pending) return;
    if (m_pendingKind == QStringLiteral("unmount")) {
        finishOperation(true, QString());
        return;
    }
    while (!m_remainingBlocks.isEmpty()) {
        const QString blockPath = m_remainingBlocks.takeFirst();
        bool mounted = false;
        QString driveId;
        if (!findVolume(blockPath, &mounted, &driveId)) {
            finishOperation(false, QStringLiteral("disconnected"));
            return;
        }
        // The drive may have been unmounted externally in the meantime; that is
        // already the requested end state, so it is not an error.
        if (!mounted) continue;
        if (driveId != m_pendingDrive) {
            finishOperation(false, QStringLiteral("disconnected"));
            return;
        }
        startUnmount(blockPath, m_generation);
        return;
    }
    confirmDriveRemoval(m_generation);
}

void StorageControl::confirmDriveRemoval(quint64 generation)
{
    if (!m_pending || !m_monitoring || m_pendingKind != QStringLiteral("remove")
            || generation != m_generation) return;
    QDBusMessage message = QDBusMessage::createMethodCall(kService, kManagerPath,
        kObjectManager, QStringLiteral("GetManagedObjects"));
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::systemBus().asyncCall(message, 30000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_pending || !m_monitoring || generation != m_generation) return;
            if (call->isError()) {
                finishOperation(false, call->error().name().endsWith(
                    QStringLiteral("TimedOut")) ? QStringLiteral("timeout")
                    : QStringLiteral("not-confirmed"));
                return;
            }
            const QString state = PunchiStorage::confirmDriveRemoval(
                managedObjectsFromReply(call->reply()), m_pendingDrive);
            if (state == QStringLiteral("confirmed")) {
                finishOperation(true, QString());
            } else if (state == QStringLiteral("protected")) {
                finishOperation(false, QStringLiteral("protected"));
            } else if (state == QStringLiteral("busy")) {
                finishOperation(false, QStringLiteral("busy"));
            } else if (state == QStringLiteral("disconnected")) {
                finishOperation(false, QStringLiteral("disconnected"));
            } else {
                finishOperation(false, QStringLiteral("not-confirmed"));
            }
        });
}

void StorageControl::startUnmount(const QString &blockPath, quint64 generation)
{
    if (generation != m_generation) return;
    m_currentBlock = blockPath;
    QDBusMessage message = QDBusMessage::createMethodCall(kService, blockPath,
        kFilesystem, QStringLiteral("Unmount"));
    // Empty options: no force, no lazy unmount, no power management.
    message << QVariantMap{};
    auto *watcher = new QDBusPendingCallWatcher(
        QDBusConnection::systemBus().asyncCall(message, 30000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation, blockPath](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_pending || !m_monitoring || generation != m_generation
                    || m_currentBlock != blockPath) return;
            if (call->isError()) {
                const QString error = PunchiStorage::classifyError(call->error().name());
                if (error == QStringLiteral("not-mounted")) {
                    advance();
                    return;
                }
                finishOperation(false, error);
                return;
            }
            // The provider only answers after the filesystem left its mount
            // points, so a successful reply is the confirmation to report.
            advance();
        });
}

void StorageControl::finishOperation(bool success, const QString &error)
{
    const QString operation = m_pendingKind;
    const QString target = m_pendingTarget;
    resetOperation();
    m_lastOperation = operation;
    m_lastTarget = target;
    m_lastSuccess = success;
    m_lastError = error;
    emit lastResultChanged();
    emit operationFinished(operation, target, success, error);
    // Re-read the provider after every outcome so eligibility reflects mounts
    // that appeared or disappeared during the request.
    scheduleRefresh();
}

void StorageControl::clearResult()
{
    if (m_pending || (m_lastOperation.isEmpty() && m_lastTarget.isEmpty()
            && !m_lastSuccess && m_lastError.isEmpty()))
        return;
    m_lastOperation.clear();
    m_lastTarget.clear();
    m_lastSuccess = false;
    m_lastError.clear();
    emit lastResultChanged();
}

void StorageControl::resetOperation()
{
    const bool wasPending = m_pending;
    const bool hadTarget = !m_pendingTarget.isEmpty();
    m_pending = false;
    m_pendingTarget.clear();
    m_pendingKind.clear();
    m_pendingDrive.clear();
    m_pendingActionId.clear();
    m_currentBlock.clear();
    m_remainingBlocks.clear();
    if (wasPending) emit pendingChanged();
    if (hadTarget) emit pendingTargetChanged();
}
