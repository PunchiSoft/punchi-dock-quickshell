// SPDX-License-Identifier: GPL-3.0-or-later
#include "kdeconnectcontrol.h"

#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QRegularExpression>
#include <QVariantMap>
#include <algorithm>
#include <functional>

namespace {
constexpr auto kService = "org.kde.kdeconnect";
constexpr auto kDaemonPath = "/modules/kdeconnect";
constexpr auto kDaemonIface = "org.kde.kdeconnect.daemon";
constexpr auto kDeviceIface = "org.kde.kdeconnect.device";
constexpr auto kBatteryIface = "org.kde.kdeconnect.device.battery";
constexpr auto kPingIface = "org.kde.kdeconnect.device.ping";
constexpr auto kRingIface = "org.kde.kdeconnect.device.findmyphone";
constexpr auto kSftpIface = "org.kde.kdeconnect.device.sftp";
constexpr auto kPropsIface = "org.freedesktop.DBus.Properties";

QString cleanText(const QString &raw, int maxLen)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            continue;
        out.append(ch);
        if (out.size() >= maxLen)
            break;
    }
    return out.trimmed();
}

class BatterySignalRelay : public QObject
{
    Q_OBJECT
public:
    BatterySignalRelay(std::function<void(bool, int)> callback, QObject *parent)
        : QObject(parent)
        , m_callback(std::move(callback))
    {
    }
public slots:
    void onRefreshed(bool isCharging, int charge)
    {
        if (m_callback)
            m_callback(isCharging, charge);
    }
private:
    std::function<void(bool, int)> m_callback;
};
}

bool KdeConnectControl::isValidDeviceId(const QString &id)
{
    static const QRegularExpression pattern(QStringLiteral("^[A-Za-z0-9_]{1,128}$"));
    return pattern.match(id).hasMatch();
}

QString KdeConnectControl::devicePath(const QString &id)
{
    return QStringLiteral("/modules/kdeconnect/devices/") + id;
}

QString KdeConnectControl::iconForType(const QString &type, const QString &statusIcon)
{
    if (!statusIcon.isEmpty())
        return statusIcon;
    const QString lower = type.toLower();
    if (lower == QLatin1String("tablet"))
        return QStringLiteral("tablet");
    if (lower == QLatin1String("laptop"))
        return QStringLiteral("computer-laptop");
    if (lower == QLatin1String("desktop"))
        return QStringLiteral("computer");
    if (lower == QLatin1String("tv"))
        return QStringLiteral("tv");
    return QStringLiteral("smartphone");
}

KdeConnectControl::KdeConnectControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent)
    , m_bus(bus)
{
    m_refreshTimer.setSingleShot(true);
    m_refreshTimer.setInterval(80);
    connect(&m_refreshTimer, &QTimer::timeout, this, &KdeConnectControl::refresh);
}

KdeConnectControl::~KdeConnectControl()
{
    disconnectBatterySignals();
    disconnectDaemon();
}

void KdeConnectControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active) {
        connectDaemon();
        refresh();
    } else {
        m_refreshTimer.stop();
        disconnectBatterySignals();
        disconnectDaemon();
        clearState();
    }
}

void KdeConnectControl::connectDaemon()
{
    if (!m_bus.isConnected())
        return;
    if (!m_watcher) {
        m_watcher = new QDBusServiceWatcher(
            QString::fromLatin1(kService), m_bus, QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
                [this](const QString &, const QString &, const QString &newOwner) {
                    if (!m_active)
                        return;
                    if (newOwner.isEmpty()) {
                        disconnectBatterySignals();
                        clearState();
                    } else {
                        scheduleRefresh();
                    }
                });
    }
    if (!m_daemonConnected) {
        for (const char *sig : {"deviceAdded", "deviceRemoved", "deviceVisibilityChanged", "deviceListChanged"}) {
            m_bus.connect(QString::fromLatin1(kService), QString::fromLatin1(kDaemonPath),
                          QString::fromLatin1(kDaemonIface), QString::fromLatin1(sig),
                          this, SLOT(scheduleRefresh()));
        }
        m_daemonConnected = true;
    }
}

void KdeConnectControl::disconnectDaemon()
{
    if (m_daemonConnected && m_bus.isConnected()) {
        for (const char *sig : {"deviceAdded", "deviceRemoved", "deviceVisibilityChanged", "deviceListChanged"}) {
            m_bus.disconnect(QString::fromLatin1(kService), QString::fromLatin1(kDaemonPath),
                             QString::fromLatin1(kDaemonIface), QString::fromLatin1(sig),
                             this, SLOT(scheduleRefresh()));
        }
    }
    m_daemonConnected = false;
    if (m_watcher) {
        m_watcher->deleteLater();
        m_watcher = nullptr;
    }
}

void KdeConnectControl::disconnectBatterySignals()
{
    for (auto it = m_records.begin(); it != m_records.end(); ++it) {
        if (it->batterySignalConnected && it->batteryRelay && m_bus.isConnected()) {
            m_bus.disconnect(QString::fromLatin1(kService),
                             devicePath(it.key()) + QStringLiteral("/battery"),
                             QString::fromLatin1(kBatteryIface), QStringLiteral("refreshed"),
                             it->batteryRelay, SLOT(onRefreshed(bool,int)));
        }
        if (it->batteryRelay) {
            it->batteryRelay->deleteLater();
            it->batteryRelay = nullptr;
        }
        it->batterySignalConnected = false;
    }
}

void KdeConnectControl::clearState()
{
    ++m_refreshGeneration;
    const bool changed = m_available || !m_devices.isEmpty() || m_reachableCount != 0 || !m_statusText.isEmpty();
    m_available = false;
    m_records.clear();
    m_order.clear();
    m_devices.clear();
    m_reachableCount = 0;
    m_statusText.clear();
    if (changed)
        emit stateChanged();
}

void KdeConnectControl::scheduleRefresh()
{
    if (m_active && !m_refreshTimer.isActive())
        m_refreshTimer.start();
}

void KdeConnectControl::refresh()
{
    if (!m_active || !m_bus.isConnected()) {
        disconnectBatterySignals();
        clearState();
        return;
    }
    if (!m_bus.interface() || !m_bus.interface()->isServiceRegistered(QString::fromLatin1(kService))) {
        disconnectBatterySignals();
        clearState();
        return;
    }

    const quint64 generation = ++m_refreshGeneration;
    QDBusMessage call = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), QString::fromLatin1(kDaemonPath),
        QString::fromLatin1(kDaemonIface), QStringLiteral("devices"));
    call << false << true; // onlyReachable = false, onlyPaired = true
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, generation]() {
        watcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration)
            return;
        QDBusPendingReply<QStringList> reply = *watcher;
        if (reply.isError()) {
            disconnectBatterySignals();
            clearState();
            return;
        }
        m_available = true;
        QStringList validIds;
        const QStringList rawIds = reply.value();
        for (const QString &id : rawIds) {
            if (validIds.size() >= kMaxDevices)
                break;
            if (isValidDeviceId(id) && !validIds.contains(id))
                validIds.append(id);
        }

        // Prune removed devices cleanly.
        const QSet<QString> currentSet(validIds.begin(), validIds.end());
        for (auto it = m_records.begin(); it != m_records.end();) {
            if (!currentSet.contains(it.key())) {
                if (it->batterySignalConnected && it->batteryRelay && m_bus.isConnected()) {
                    m_bus.disconnect(QString::fromLatin1(kService),
                                     devicePath(it.key()) + QStringLiteral("/battery"),
                                     QString::fromLatin1(kBatteryIface), QStringLiteral("refreshed"),
                                     it->batteryRelay, SLOT(onRefreshed(bool,int)));
                }
                if (it->batteryRelay)
                    it->batteryRelay->deleteLater();
                it = m_records.erase(it);
            } else {
                ++it;
            }
        }
        m_order = validIds;
        if (validIds.isEmpty()) {
            rebuildView();
            return;
        }
        for (const QString &id : validIds) {
            if (!m_records.contains(id)) {
                DeviceRecord rec;
                rec.id = id;
                rec.paired = true;
                m_records.insert(id, rec);
            }
            fetchDevice(id, generation);
        }
    });
}

void KdeConnectControl::fetchDevice(const QString &id, quint64 generation)
{
    QDBusMessage propsCall = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(id),
        QString::fromLatin1(kPropsIface), QStringLiteral("GetAll"));
    propsCall << QString::fromLatin1(kDeviceIface);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(propsCall, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id, generation]() {
        watcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration || !m_records.contains(id))
            return;
        QDBusPendingReply<QVariantMap> reply = *watcher;
        if (reply.isError())
            return;
        const QVariantMap props = reply.value();
        DeviceRecord &rec = m_records[id];
        rec.name = cleanText(props.value(QStringLiteral("name")).toString(), 96);
        rec.type = cleanText(props.value(QStringLiteral("type")).toString(), 32);
        const QString statusIcon = cleanText(props.value(QStringLiteral("statusIconName")).toString(), 64);
        rec.iconName = iconForType(rec.type, statusIcon);
        rec.paired = props.value(QStringLiteral("isPaired"), true).toBool();
        rec.reachable = props.value(QStringLiteral("isReachable"), false).toBool();
        if (!rec.reachable) {
            rec.batteryCharge = -1;
            rec.batteryCharging = false;
            rec.canPing = false;
            rec.canRing = false;
            rec.canBrowse = false;
            rec.hasBatteryPlugin = false;
            rebuildView();
            return;
        }
        rebuildView();
        fetchDevicePlugins(id, generation);
    });
}

void KdeConnectControl::fetchDevicePlugins(const QString &id, quint64 generation)
{
    QDBusMessage call = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(id),
        QString::fromLatin1(kDeviceIface), QStringLiteral("loadedPlugins"));
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id, generation]() {
        watcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration || !m_records.contains(id))
            return;
        QDBusPendingReply<QStringList> reply = *watcher;
        if (reply.isError())
            return;
        const QStringList plugins = reply.value();
        DeviceRecord &rec = m_records[id];
        rec.canPing = plugins.contains(QStringLiteral("kdeconnect_ping"));
        rec.canRing = plugins.contains(QStringLiteral("kdeconnect_findmyphone"));
        rec.canBrowse = plugins.contains(QStringLiteral("kdeconnect_sftp"));
        rec.hasBatteryPlugin = plugins.contains(QStringLiteral("kdeconnect_battery"));
        rebuildView();
        if (rec.hasBatteryPlugin) {
            connectBatterySignal(rec);
            fetchDeviceBattery(id, generation);
        }
    });
}

void KdeConnectControl::connectBatterySignal(DeviceRecord &record)
{
    if (record.batterySignalConnected || !m_bus.isConnected())
        return;
    const QString id = record.id;
    auto *relay = new BatterySignalRelay([this, id](bool charging, int charge) {
        if (!m_active || !m_records.contains(id))
            return;
        DeviceRecord &rec = m_records[id];
        const int boundedCharge = (charge >= 0 && charge <= 100) ? charge : -1;
        if (rec.batteryCharge == boundedCharge && rec.batteryCharging == charging)
            return;
        rec.batteryCharge = boundedCharge;
        rec.batteryCharging = charging;
        rebuildView();
    }, this);
    m_bus.connect(QString::fromLatin1(kService),
                  devicePath(id) + QStringLiteral("/battery"),
                  QString::fromLatin1(kBatteryIface), QStringLiteral("refreshed"),
                  relay, SLOT(onRefreshed(bool,int)));
    record.batteryRelay = relay;
    record.batterySignalConnected = true;
}

void KdeConnectControl::fetchDeviceBattery(const QString &id, quint64 generation)
{
    QDBusMessage call = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(id) + QStringLiteral("/battery"),
        QString::fromLatin1(kPropsIface), QStringLiteral("GetAll"));
    call << QString::fromLatin1(kBatteryIface);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id, generation]() {
        watcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration || !m_records.contains(id))
            return;
        QDBusPendingReply<QVariantMap> reply = *watcher;
        if (reply.isError())
            return;
        const QVariantMap props = reply.value();
        DeviceRecord &rec = m_records[id];
        const int charge = props.value(QStringLiteral("charge"), -1).toInt();
        rec.batteryCharge = (charge >= 0 && charge <= 100) ? charge : -1;
        rec.batteryCharging = props.value(QStringLiteral("isCharging"), false).toBool();
        rebuildView();
    });
}

void KdeConnectControl::rebuildView()
{
    QList<DeviceRecord> sorted;
    sorted.reserve(m_order.size());
    for (const QString &id : m_order) {
        const auto it = m_records.constFind(id);
        if (it != m_records.cend() && it->paired)
            sorted.append(*it);
    }
    std::stable_sort(sorted.begin(), sorted.end(), [](const DeviceRecord &a, const DeviceRecord &b) {
        return a.reachable && !b.reachable;
    });

    QVariantList next;
    next.reserve(sorted.size());
    int reachable = 0;
    QString firstReachableSummary;
    for (const DeviceRecord &rec : sorted) {
        const QString label = rec.name.isEmpty() ? rec.id : rec.name;
        if (rec.reachable) {
            ++reachable;
            if (firstReachableSummary.isEmpty()) {
                firstReachableSummary = rec.batteryCharge >= 0
                    ? QStringLiteral("%1 · %2%").arg(label).arg(rec.batteryCharge)
                    : label;
            }
        }
        QVariantMap row;
        row.insert(QStringLiteral("id"), rec.id);
        row.insert(QStringLiteral("name"), label);
        row.insert(QStringLiteral("type"), rec.type);
        row.insert(QStringLiteral("iconName"), rec.iconName.isEmpty() ? QStringLiteral("smartphone") : rec.iconName);
        row.insert(QStringLiteral("paired"), rec.paired);
        row.insert(QStringLiteral("reachable"), rec.reachable);
        row.insert(QStringLiteral("batteryCharge"), rec.batteryCharge);
        row.insert(QStringLiteral("batteryCharging"), rec.batteryCharging);
        row.insert(QStringLiteral("canPing"), rec.reachable && rec.canPing);
        row.insert(QStringLiteral("canRing"), rec.reachable && rec.canRing);
        row.insert(QStringLiteral("canBrowse"), rec.reachable && rec.canBrowse);
        next.append(row);
    }

    m_devices = std::move(next);
    m_reachableCount = reachable;
    if (reachable == 1)
        m_statusText = firstReachableSummary;
    else if (reachable > 1)
        m_statusText = QStringLiteral("%1 connected").arg(reachable);
    else if (!m_devices.isEmpty())
        m_statusText = QStringLiteral("No connected devices");
    else
        m_statusText.clear();
    emit stateChanged();
}

bool KdeConnectControl::pingDevice(const QString &deviceId)
{
    if (!m_active || !m_available || !isValidDeviceId(deviceId))
        return false;
    const auto it = m_records.constFind(deviceId);
    if (it == m_records.cend() || !it->reachable || !it->canPing)
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(deviceId) + QStringLiteral("/ping"),
        QString::fromLatin1(kPingIface), QStringLiteral("sendPing"));
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

bool KdeConnectControl::ringDevice(const QString &deviceId)
{
    if (!m_active || !m_available || !isValidDeviceId(deviceId))
        return false;
    const auto it = m_records.constFind(deviceId);
    if (it == m_records.cend() || !it->reachable || !it->canRing)
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(deviceId) + QStringLiteral("/findmyphone"),
        QString::fromLatin1(kRingIface), QStringLiteral("ring"));
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

bool KdeConnectControl::browseDevice(const QString &deviceId)
{
    if (!m_active || !m_available || !isValidDeviceId(deviceId))
        return false;
    const auto it = m_records.constFind(deviceId);
    if (it == m_records.cend() || !it->reachable || !it->canBrowse)
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), devicePath(deviceId) + QStringLiteral("/sftp"),
        QString::fromLatin1(kSftpIface), QStringLiteral("startBrowsing"));
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

#include "kdeconnectcontrol.moc"
