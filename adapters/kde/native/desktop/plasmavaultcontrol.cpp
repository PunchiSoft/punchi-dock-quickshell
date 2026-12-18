// SPDX-License-Identifier: GPL-3.0-or-later
#include "plasmavaultcontrol.h"

#include <QDBusArgument>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>

namespace {
const QString kService = QStringLiteral("org.kde.kded6");
const QString kPath = QStringLiteral("/modules/plasmavault");
const QString kInterface = QStringLiteral("org.kde.plasmavault");

QString sanitizeText(const QString &raw, int maxLen = 256)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (out.size() >= maxLen)
            break;
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            continue;
        out.append(ch);
    }
    return out.trimmed();
}
}

PlasmaVaultControl::PlasmaVaultControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent)
    , m_bus(bus)
{
    m_refreshTimer.setSingleShot(true);
    m_refreshTimer.setInterval(80);
    connect(&m_refreshTimer, &QTimer::timeout, this, &PlasmaVaultControl::refresh);

    m_watcher = new QDBusServiceWatcher(kService, m_bus,
        QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration, this);
    connect(m_watcher, &QDBusServiceWatcher::serviceRegistered, this, [this](const QString &) {
        if (m_active)
            connectDaemon();
    });
    connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this](const QString &) {
        disconnectDaemon();
        clearState();
    });
}

PlasmaVaultControl::~PlasmaVaultControl()
{
    disconnectDaemon();
}

void PlasmaVaultControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active) {
        connectDaemon();
    } else {
        m_refreshTimer.stop();
        disconnectDaemon();
        clearState();
    }
}

bool PlasmaVaultControl::isValidDevice(const QString &device)
{
    if (device.isEmpty() || device.size() > kMaxDeviceLength)
        return false;
    for (const QChar ch : device) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            return false;
    }
    return true;
}

bool PlasmaVaultControl::parseVaultTuple(const QVariant &variant, VaultRecord &out)
{
    if (!variant.canConvert<QDBusArgument>())
        return false;
    const QDBusArgument arg = variant.value<QDBusArgument>();
    if (arg.currentType() != QDBusArgument::StructureType)
        return false;

    QString name;
    QString device;
    QString mountPoint;
    quint16 status = Closed;
    QString message;
    QStringList activities;
    bool isOfflineOnly = false;

    arg.beginStructure();
    arg >> name >> device >> mountPoint >> status >> message >> activities >> isOfflineOnly;
    arg.endStructure();

    if (!isValidDevice(device))
        return false;

    out.name = sanitizeText(name, 160);
    out.device = device;
    out.mountPoint = sanitizeText(mountPoint, kMaxDeviceLength);
    out.status = status;
    out.message = sanitizeText(message, 256);
    out.activities.clear();
    out.activities.reserve(qMin(activities.size(), 16));
    for (const QString &act : activities) {
        if (out.activities.size() >= 16)
            break;
        const QString clean = sanitizeText(act, 128);
        if (!clean.isEmpty())
            out.activities.append(clean);
    }
    out.isOfflineOnly = isOfflineOnly;
    return true;
}

QString PlasmaVaultControl::statusKeyFor(quint16 status)
{
    switch (status) {
    case Opened: return QStringLiteral("opened");
    case Closed: return QStringLiteral("closed");
    case Creating: return QStringLiteral("creating");
    case Opening: return QStringLiteral("opening");
    case Closing: return QStringLiteral("closing");
    case Dismantling: return QStringLiteral("dismantling");
    case Dismantled: return QStringLiteral("dismantled");
    case DeviceMissing: return QStringLiteral("deviceMissing");
    case Error: return QStringLiteral("error");
    case NotInitialized:
    default: return QStringLiteral("notInitialized");
    }
}

QString PlasmaVaultControl::statusTextFor(quint16 status)
{
    switch (status) {
    case Opened: return tr("Unlocked");
    case Closed: return tr("Locked");
    case Creating: return tr("Creating…");
    case Opening: return tr("Unlocking…");
    case Closing: return tr("Locking…");
    case Dismantling: return tr("Removing…");
    case Dismantled: return tr("Removed");
    case DeviceMissing: return tr("Device missing");
    case Error: return tr("Error");
    case NotInitialized:
    default: return tr("Not initialized");
    }
}

void PlasmaVaultControl::connectDaemon()
{
    if (!m_active || !m_bus.isConnected()) {
        clearState();
        return;
    }
    auto *iface = m_bus.interface();
    if (!iface || !iface->isServiceRegistered(kService).value()) {
        clearState();
        return;
    }
    if (!m_daemonConnected) {
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("vaultAdded"),
            this, SLOT(handleVaultAdded(QDBusMessage)));
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("vaultChanged"),
            this, SLOT(handleVaultChanged(QDBusMessage)));
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("vaultRemoved"),
            this, SLOT(handleVaultRemoved(QString)));
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("hasOpenVaultsChanged"),
            this, SLOT(handleHasOpenVaultsChanged(bool)));
        m_daemonConnected = true;
    }
    refresh();
}

void PlasmaVaultControl::disconnectDaemon()
{
    if (m_daemonConnected && m_bus.isConnected()) {
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("vaultAdded"),
            this, SLOT(handleVaultAdded(QDBusMessage)));
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("vaultChanged"),
            this, SLOT(handleVaultChanged(QDBusMessage)));
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("vaultRemoved"),
            this, SLOT(handleVaultRemoved(QString)));
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("hasOpenVaultsChanged"),
            this, SLOT(handleHasOpenVaultsChanged(bool)));
    }
    m_daemonConnected = false;
}

void PlasmaVaultControl::clearState()
{
    ++m_refreshGeneration;
    const bool changed = m_available || !m_vaults.isEmpty() || m_openCount != 0
        || !m_statusText.isEmpty();
    m_available = false;
    m_records.clear();
    m_order.clear();
    m_vaults.clear();
    m_openCount = 0;
    m_statusText.clear();
    if (changed)
        emit stateChanged();
}

void PlasmaVaultControl::scheduleRefresh()
{
    if (m_active && !m_refreshTimer.isActive())
        m_refreshTimer.start();
}

void PlasmaVaultControl::refresh()
{
    if (!m_active || !m_bus.isConnected()) {
        clearState();
        return;
    }
    auto *iface = m_bus.interface();
    if (!iface || !iface->isServiceRegistered(kService).value()) {
        clearState();
        return;
    }

    const quint64 generation = ++m_refreshGeneration;
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, kPath, kInterface,
        QStringLiteral("availableDevices"));
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, generation]() {
        watcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration)
            return;
        const QDBusMessage reply = watcher->reply();
        if (reply.type() == QDBusMessage::ErrorMessage) {
            clearState();
            return;
        }
        m_available = true;
        m_records.clear();
        m_order.clear();

        if (!reply.arguments().isEmpty() && reply.arguments().first().canConvert<QDBusArgument>()) {
            const QDBusArgument listArg = reply.arguments().first().value<QDBusArgument>();
            if (listArg.currentType() == QDBusArgument::ArrayType) {
                listArg.beginArray();
                while (!listArg.atEnd() && m_order.size() < kMaxVaults) {
                    const QDBusArgument itemArg = listArg.asVariant().value<QDBusArgument>();
                    VaultRecord rec;
                    if (parseVaultTuple(QVariant::fromValue(itemArg), rec))
                        upsertRecord(rec);
                }
                listArg.endArray();
            }
        }
        rebuildView();
    });
}

void PlasmaVaultControl::handleVaultAdded(const QDBusMessage &message)
{
    if (!m_active || message.arguments().isEmpty())
        return;
    VaultRecord rec;
    if (!parseVaultTuple(message.arguments().first(), rec)) {
        scheduleRefresh();
        return;
    }
    m_available = true;
    upsertRecord(rec);
    rebuildView();
}

void PlasmaVaultControl::handleVaultChanged(const QDBusMessage &message)
{
    if (!m_active || message.arguments().isEmpty())
        return;
    VaultRecord rec;
    if (!parseVaultTuple(message.arguments().first(), rec)) {
        scheduleRefresh();
        return;
    }
    m_available = true;
    upsertRecord(rec);
    rebuildView();
}

void PlasmaVaultControl::handleVaultRemoved(const QString &device)
{
    if (!m_active || !isValidDevice(device))
        return;
    if (m_records.remove(device) > 0) {
        m_order.removeAll(device);
        rebuildView();
    }
}

void PlasmaVaultControl::handleHasOpenVaultsChanged(bool)
{
    scheduleRefresh();
}

void PlasmaVaultControl::upsertRecord(const VaultRecord &record)
{
    if (!m_records.contains(record.device)) {
        if (m_order.size() >= kMaxVaults)
            return;
        m_order.append(record.device);
    }
    m_records.insert(record.device, record);
}

void PlasmaVaultControl::rebuildView()
{
    QVariantList list;
    list.reserve(m_order.size());
    int openCount = 0;

    for (const QString &device : std::as_const(m_order)) {
        const auto it = m_records.constFind(device);
        if (it == m_records.constEnd())
            continue;
        const VaultRecord &rec = it.value();
        const bool isOpened = rec.status == Opened;
        const bool isClosed = rec.status == Closed;
        const bool isBusy = rec.status == Creating || rec.status == Opening
            || rec.status == Closing || rec.status == Dismantling;
        const bool isDeviceMissing = rec.status == DeviceMissing;
        const bool isError = rec.status == Error;
        if (isOpened)
            ++openCount;

        QVariantMap map;
        map.insert(QStringLiteral("device"), rec.device);
        map.insert(QStringLiteral("name"), rec.name.isEmpty() ? rec.device : rec.name);
        map.insert(QStringLiteral("mountPoint"), rec.mountPoint);
        map.insert(QStringLiteral("status"), static_cast<int>(rec.status));
        map.insert(QStringLiteral("statusKey"), statusKeyFor(rec.status));
        map.insert(QStringLiteral("statusText"), statusTextFor(rec.status));
        map.insert(QStringLiteral("message"), rec.message);
        map.insert(QStringLiteral("isOpened"), isOpened);
        map.insert(QStringLiteral("isClosed"), isClosed);
        map.insert(QStringLiteral("isBusy"), isBusy);
        map.insert(QStringLiteral("isDeviceMissing"), isDeviceMissing);
        map.insert(QStringLiteral("isError"), isError);
        map.insert(QStringLiteral("isOfflineOnly"), rec.isOfflineOnly);
        list.append(map);
    }

    QString status;
    if (!m_available) {
        status = tr("Plasma Vault unavailable");
    } else if (list.isEmpty()) {
        status = tr("No vaults configured");
    } else if (openCount > 0) {
        status = openCount == 1
            ? tr("1 vault unlocked")
            : tr("%1 vaults unlocked").arg(openCount);
    } else {
        status = list.size() == 1
            ? tr("1 vault (locked)")
            : tr("%1 vaults (all locked)").arg(list.size());
    }

    if (m_vaults == list && m_openCount == openCount && m_statusText == status)
        return;

    m_vaults = std::move(list);
    m_openCount = openCount;
    m_statusText = std::move(status);
    emit stateChanged();
}

bool PlasmaVaultControl::callDeviceMethod(const QString &method, const QString &device)
{
    if (!m_active || !m_available || !m_bus.isConnected())
        return false;
    if (!isValidDevice(device) || !m_records.contains(device))
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, kPath, kInterface, method);
    msg << device;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, watcher, &QObject::deleteLater);
    return true;
}

bool PlasmaVaultControl::callSimpleMethod(const QString &method)
{
    if (!m_active || !m_available || !m_bus.isConnected())
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, kPath, kInterface, method);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, watcher, &QObject::deleteLater);
    return true;
}

bool PlasmaVaultControl::openVault(const QString &device)
{
    return callDeviceMethod(QStringLiteral("openVault"), device);
}

bool PlasmaVaultControl::closeVault(const QString &device)
{
    return callDeviceMethod(QStringLiteral("closeVault"), device);
}

bool PlasmaVaultControl::forceCloseVault(const QString &device)
{
    return callDeviceMethod(QStringLiteral("forceCloseVault"), device);
}

bool PlasmaVaultControl::openVaultInFileManager(const QString &device)
{
    return callDeviceMethod(QStringLiteral("openVaultInFileManager"), device);
}

bool PlasmaVaultControl::configureVault(const QString &device)
{
    return callDeviceMethod(QStringLiteral("configureVault"), device);
}

bool PlasmaVaultControl::requestNewVault()
{
    return callSimpleMethod(QStringLiteral("requestNewVault"));
}

bool PlasmaVaultControl::requestImportVault()
{
    return callSimpleMethod(QStringLiteral("requestImportVault"));
}

bool PlasmaVaultControl::closeAllVaults()
{
    if (m_openCount <= 0)
        return false;
    return callSimpleMethod(QStringLiteral("closeAllVaults"));
}
