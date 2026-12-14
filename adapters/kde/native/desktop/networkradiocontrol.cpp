// SPDX-License-Identifier: GPL-3.0-or-later
#include "networkradiocontrol.h"
#include "wificonnector.h"

#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QVariantList>
#include <QVariantMap>
#include <memory>
#include <utility>

namespace {
const QString nmPath = QStringLiteral("/org/freedesktop/NetworkManager");
const QString nmInterface = QStringLiteral("org.freedesktop.NetworkManager");
const QString nmSettingsPath = QStringLiteral("/org/freedesktop/NetworkManager/Settings");
const QString nmSettingsInterface = QStringLiteral("org.freedesktop.NetworkManager.Settings");
const QString nmConnectionInterface = QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection");
const QString nmActiveInterface = QStringLiteral("org.freedesktop.NetworkManager.Connection.Active");
const QString nmWirelessDeviceInterface = QStringLiteral("org.freedesktop.NetworkManager.Device.Wireless");
const QString dbusPropertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");
constexpr quint32 kNmWifiCapAp = 0x40u;
constexpr int kDbusTimeoutMs = 4000;
constexpr int kMaxInspectedObjects = 64;

QString extractSsidFromSettings(const NMConnectionSettingsMap &settings)
{
    const QVariantMap wireless = settings.value(QStringLiteral("802-11-wireless"));
    const QByteArray rawSsid = wireless.value(QStringLiteral("ssid")).toByteArray();
    if (!rawSsid.isEmpty())
        return QString::fromUtf8(rawSsid).trimmed().left(64);
    const QVariantMap connection = settings.value(QStringLiteral("connection"));
    return connection.value(QStringLiteral("id")).toString().trimmed().left(64);
}

bool isApConnectionSettings(const NMConnectionSettingsMap &settings)
{
    const QVariantMap connection = settings.value(QStringLiteral("connection"));
    const QVariantMap wireless = settings.value(QStringLiteral("802-11-wireless"));
    return connection.value(QStringLiteral("type")).toString() == QLatin1String("802-11-wireless")
        && wireless.value(QStringLiteral("mode")).toString() == QLatin1String("ap");
}

QList<QDBusObjectPath> extractObjectPathList(const QVariant &value)
{
    if (value.canConvert<QList<QDBusObjectPath>>())
        return value.value<QList<QDBusObjectPath>>();
    QList<QDBusObjectPath> paths;
    if (value.canConvert<QDBusArgument>()) {
        const auto arg = value.value<QDBusArgument>();
        arg.beginArray();
        while (!arg.atEnd()) {
            QDBusObjectPath path;
            arg >> path;
            if (!path.path().isEmpty()) paths.append(path);
        }
        arg.endArray();
    }
    return paths;
}
} // namespace

NetworkRadioControl::NetworkRadioControl(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
}

NetworkRadioControl::NetworkRadioControl(const QDBusConnection &bus, QString serviceName, QObject *parent)
    : QObject(parent)
    , m_bus(bus)
    , m_service(std::move(serviceName))
{
    qDBusRegisterMetaType<NMConnectionSettingsMap>();
}

void NetworkRadioControl::setActive(bool active)
{
    if (m_active == active) return;
    m_active = active;
    emit activeChanged();
    if (m_active) {
        connectSignals();
        refresh();
    } else {
        disconnectSignals();
        resetState();
    }
}

void NetworkRadioControl::setDeviceName(const QString &deviceName)
{
    const QString cleaned = deviceName.trimmed();
    if (m_deviceName == cleaned) return;
    m_deviceName = cleaned;
    m_devicePath.clear();
    emit deviceNameChanged();
    if (m_active)
        refresh();
}

void NetworkRadioControl::connectSignals()
{
    if (m_signalsConnected || !m_bus.isConnected()) return;
    m_bus.connect(m_service, nmPath, dbusPropertiesInterface, QStringLiteral("PropertiesChanged"),
        this, SLOT(handleNmPropertiesChanged(QString,QVariantMap,QStringList)));
    m_bus.connect(m_service, nmSettingsPath, nmSettingsInterface, QStringLiteral("NewConnection"),
        this, SLOT(handleSettingsChanged()));
    m_bus.connect(m_service, nmSettingsPath, nmSettingsInterface, QStringLiteral("ConnectionRemoved"),
        this, SLOT(handleSettingsChanged()));
    m_signalsConnected = true;
}

void NetworkRadioControl::disconnectSignals()
{
    if (!m_signalsConnected || !m_bus.isConnected()) {
        m_signalsConnected = false;
        return;
    }
    m_bus.disconnect(m_service, nmPath, dbusPropertiesInterface, QStringLiteral("PropertiesChanged"),
        this, SLOT(handleNmPropertiesChanged(QString,QVariantMap,QStringList)));
    m_bus.disconnect(m_service, nmSettingsPath, nmSettingsInterface, QStringLiteral("NewConnection"),
        this, SLOT(handleSettingsChanged()));
    m_bus.disconnect(m_service, nmSettingsPath, nmSettingsInterface, QStringLiteral("ConnectionRemoved"),
        this, SLOT(handleSettingsChanged()));
    m_signalsConnected = false;
}

void NetworkRadioControl::resetState()
{
    ++m_refreshGeneration;
    ++m_actionGeneration;
    m_devicePath.clear();
    m_savedHotspotConnectionPath.clear();
    m_activeHotspotPath.clear();
    setHotspotBusy(false);
    setHotspotError(QString());

    if (m_wwanHardwareEnabled || m_wwanEnabled) {
        m_wwanHardwareEnabled = false;
        m_wwanEnabled = false;
        emit wwanChanged();
    }
    if (m_hotspotSupported || m_hotspotActive || m_hotspotHasSavedConnection || !m_hotspotSsid.isEmpty()) {
        m_hotspotSupported = false;
        m_hotspotActive = false;
        m_hotspotHasSavedConnection = false;
        m_hotspotSsid.clear();
        emit hotspotChanged();
    }
}

void NetworkRadioControl::handleNmPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changedProps, const QStringList &)
{
    if (!m_active || interfaceName != nmInterface) return;
    if (changedProps.contains(QStringLiteral("WwanHardwareEnabled"))
            || changedProps.contains(QStringLiteral("WwanEnabled"))
            || changedProps.contains(QStringLiteral("ActiveConnections"))
            || changedProps.contains(QStringLiteral("WirelessEnabled"))
            || changedProps.contains(QStringLiteral("WirelessHardwareEnabled"))) {
        refresh();
    }
}

void NetworkRadioControl::handleSettingsChanged()
{
    if (m_active) refresh();
}

void NetworkRadioControl::setHotspotBusy(bool busy)
{
    if (m_hotspotBusy == busy) return;
    m_hotspotBusy = busy;
    emit hotspotBusyChanged();
}

void NetworkRadioControl::setHotspotError(const QString &errorCode)
{
    if (m_hotspotError == errorCode) return;
    m_hotspotError = errorCode;
    emit hotspotErrorChanged();
}

void NetworkRadioControl::clearHotspotError()
{
    setHotspotError(QString());
}

void NetworkRadioControl::finishAction(quint64 generation, bool accepted, const QString &errorCode)
{
    if (generation != m_actionGeneration) return;
    setHotspotBusy(false);
    setHotspotError(accepted ? QString() : errorCode);
    emit requestFinished(accepted, accepted ? QString() : errorCode);
    if (m_active) refresh();
}

void NetworkRadioControl::refresh()
{
    if (!m_active || !m_bus.isConnected()) return;
    const quint64 generation = ++m_refreshGeneration;

    QDBusMessage propsMsg = QDBusMessage::createMethodCall(
        m_service, nmPath, dbusPropertiesInterface, QStringLiteral("GetAll"));
    propsMsg.setAutoStartService(false);
    propsMsg << nmInterface;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(propsMsg, kDbusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<QVariantMap> propsReply = *reply;
            reply->deleteLater();
            if (!m_active || generation != m_refreshGeneration) return;
            if (propsReply.isError()) return;

            const QVariantMap props = propsReply.value();
            const bool nextWwanHw = props.value(QStringLiteral("WwanHardwareEnabled")).toBool();
            const bool nextWwanOn = props.value(QStringLiteral("WwanEnabled")).toBool();
            if (m_wwanHardwareEnabled != nextWwanHw || m_wwanEnabled != nextWwanOn) {
                m_wwanHardwareEnabled = nextWwanHw;
                m_wwanEnabled = nextWwanOn;
                emit wwanChanged();
            }

            QStringList activePaths;
            const auto paths = extractObjectPathList(props.value(QStringLiteral("ActiveConnections")));
            for (const QDBusObjectPath &p : paths) {
                if (!p.path().isEmpty() && activePaths.size() < kMaxInspectedObjects)
                    activePaths.append(p.path());
            }

            queryDeviceCapabilities(generation);
            querySavedAndActiveHotspots(generation, activePaths);
        });
}

void NetworkRadioControl::queryDeviceCapabilities(quint64 generation)
{
    if (!WifiConnector::isValidDeviceName(m_deviceName)) {
        m_devicePath.clear();
        if (m_hotspotSupported) {
            m_hotspotSupported = false;
            emit hotspotChanged();
        }
        return;
    }
    QDBusMessage lookup = QDBusMessage::createMethodCall(
        m_service, nmPath, nmInterface, QStringLiteral("GetDeviceByIpIface"));
    lookup.setAutoStartService(false);
    lookup << m_deviceName;
    auto *lookupWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(lookup, kDbusTimeoutMs), this);
    connect(lookupWatcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<QDBusObjectPath> devReply = *reply;
            reply->deleteLater();
            if (!m_active || generation != m_refreshGeneration) return;
            if (devReply.isError() || devReply.value().path().isEmpty()) {
                m_devicePath.clear();
                if (m_hotspotSupported) {
                    m_hotspotSupported = false;
                    emit hotspotChanged();
                }
                return;
            }
            m_devicePath = devReply.value().path();

            QDBusMessage capsMsg = QDBusMessage::createMethodCall(
                m_service, m_devicePath, dbusPropertiesInterface, QStringLiteral("Get"));
            capsMsg.setAutoStartService(false);
            capsMsg << nmWirelessDeviceInterface << QStringLiteral("WirelessCapabilities");
            auto *capsWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(capsMsg, kDbusTimeoutMs), this);
            connect(capsWatcher, &QDBusPendingCallWatcher::finished, this,
                [this, generation](QDBusPendingCallWatcher *capsReplyMsg) {
                    const QDBusPendingReply<QVariant> capsReply = *capsReplyMsg;
                    capsReplyMsg->deleteLater();
                    if (!m_active || generation != m_refreshGeneration) return;
                    const bool supported = !capsReply.isError()
                        && (capsReply.value().toUInt() & kNmWifiCapAp) != 0;
                    if (m_hotspotSupported != supported) {
                        m_hotspotSupported = supported;
                        emit hotspotChanged();
                    }
                });
        });
}

void NetworkRadioControl::querySavedAndActiveHotspots(quint64 generation, const QStringList &activePaths)
{
    struct ScanState {
        int remaining = 0;
        QString savedPath;
        QString savedSsid;
        QString activePath;
        QString activeSsid;
        QMap<QString, QString> apConnSsids;
        QList<QPair<QString, QString>> activeCandidates;
    };
    auto state = std::make_shared<ScanState>();

    const auto finalize = [this, generation, state]() {
        if (!m_active || generation != m_refreshGeneration) return;
        for (const auto &pair : state->activeCandidates) {
            if (state->apConnSsids.contains(pair.second)) {
                state->activePath = pair.first;
                state->activeSsid = state->apConnSsids.value(pair.second);
                break;
            }
        }
        const bool nextHasSaved = !state->savedPath.isEmpty();
        const bool nextActive = !state->activePath.isEmpty();
        const QString nextSsid = !state->activeSsid.isEmpty() ? state->activeSsid : state->savedSsid;
        const bool changed = m_hotspotHasSavedConnection != nextHasSaved
            || m_hotspotActive != nextActive
            || m_hotspotSsid != nextSsid
            || m_savedHotspotConnectionPath != state->savedPath
            || m_activeHotspotPath != state->activePath;
        m_savedHotspotConnectionPath = state->savedPath;
        m_activeHotspotPath = state->activePath;
        m_hotspotHasSavedConnection = nextHasSaved;
        m_hotspotActive = nextActive;
        m_hotspotSsid = nextSsid;
        if (changed) emit hotspotChanged();
    };

    state->remaining = 1 + activePaths.size();

    QDBusMessage listMsg = QDBusMessage::createMethodCall(
        m_service, nmSettingsPath, nmSettingsInterface, QStringLiteral("ListConnections"));
    listMsg.setAutoStartService(false);
    auto *listWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(listMsg, kDbusTimeoutMs), this);
    connect(listWatcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation, state, finalize](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<QList<QDBusObjectPath>> listReply = *reply;
            reply->deleteLater();
            if (!m_active || generation != m_refreshGeneration) return;
            if (!listReply.isError()) {
                const auto conns = listReply.value();
                const int count = qMin(conns.size(), kMaxInspectedObjects);
                state->remaining += count;
                for (int i = 0; i < count; ++i) {
                    const QString connPath = conns.at(i).path();
                    QDBusMessage getMsg = QDBusMessage::createMethodCall(
                        m_service, connPath, nmConnectionInterface, QStringLiteral("GetSettings"));
                    getMsg.setAutoStartService(false);
                    auto *getWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(getMsg, kDbusTimeoutMs), this);
                    connect(getWatcher, &QDBusPendingCallWatcher::finished, this,
                        [this, generation, state, connPath, finalize](QDBusPendingCallWatcher *setReply) {
                            const QDBusPendingReply<NMConnectionSettingsMap> settingsReply = *setReply;
                            setReply->deleteLater();
                            if (!m_active || generation != m_refreshGeneration) return;
                            if (!settingsReply.isError() && isApConnectionSettings(settingsReply.value())) {
                                const QString ssid = extractSsidFromSettings(settingsReply.value());
                                state->apConnSsids.insert(connPath, ssid);
                                if (state->savedPath.isEmpty()) {
                                    state->savedPath = connPath;
                                    state->savedSsid = ssid;
                                }
                            }
                            if (--state->remaining == 0) finalize();
                        });
                }
            }
            if (--state->remaining == 0) finalize();
        });

    for (const QString &actPath : activePaths) {
        QDBusMessage actMsg = QDBusMessage::createMethodCall(
            m_service, actPath, dbusPropertiesInterface, QStringLiteral("GetAll"));
        actMsg.setAutoStartService(false);
        actMsg << nmActiveInterface;
        auto *actWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(actMsg, kDbusTimeoutMs), this);
        connect(actWatcher, &QDBusPendingCallWatcher::finished, this,
            [this, generation, state, actPath, finalize](QDBusPendingCallWatcher *actReply) {
                const QDBusPendingReply<QVariantMap> propsReply = *actReply;
                actReply->deleteLater();
                if (!m_active || generation != m_refreshGeneration) return;
                if (!propsReply.isError()) {
                    const QVariantMap props = propsReply.value();
                    if (props.value(QStringLiteral("Type")).toString() == QLatin1String("802-11-wireless")) {
                        const QString connPath = props.value(QStringLiteral("Connection")).value<QDBusObjectPath>().path();
                        if (!connPath.isEmpty())
                            state->activeCandidates.append({actPath, connPath});
                    }
                }
                if (--state->remaining == 0) finalize();
            });
    }
}

bool NetworkRadioControl::setWwanEnabled(bool enabled)
{
    if (!m_active || !m_wwanHardwareEnabled || !m_bus.isConnected()) return false;
    QDBusMessage setMsg = QDBusMessage::createMethodCall(
        m_service, nmPath, dbusPropertiesInterface, QStringLiteral("Set"));
    setMsg.setAutoStartService(false);
    setMsg << nmInterface << QStringLiteral("WwanEnabled") << QVariant::fromValue(QDBusVariant(enabled));
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(setMsg, kDbusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this](QDBusPendingCallWatcher *reply) {
            reply->deleteLater();
            if (m_active) refresh();
        });
    return true;
}

bool NetworkRadioControl::startSavedHotspot()
{
    if (!m_active || m_hotspotBusy || !m_hotspotSupported
            || m_savedHotspotConnectionPath.isEmpty() || m_devicePath.isEmpty()
            || !m_bus.isConnected()) {
        return false;
    }
    const quint64 generation = ++m_actionGeneration;
    setHotspotError(QString());
    setHotspotBusy(true);

    QDBusMessage activate = QDBusMessage::createMethodCall(
        m_service, nmPath, nmInterface, QStringLiteral("ActivateConnection"));
    activate.setAutoStartService(false);
    activate << QVariant::fromValue(QDBusObjectPath(m_savedHotspotConnectionPath))
             << QVariant::fromValue(QDBusObjectPath(m_devicePath))
             << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")));
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(activate, kDbusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<QDBusObjectPath> actReply = *reply;
            reply->deleteLater();
            if (generation != m_actionGeneration) return;
            if (actReply.isError()) {
                finishAction(generation, false, WifiConnector::classifyDbusError(actReply.error().name()));
                return;
            }
            finishAction(generation, true, QString());
        });
    return true;
}

bool NetworkRadioControl::startHotspot(const QString &ssid, const QString &passphrase)
{
    if (!m_active || m_hotspotBusy || !m_hotspotSupported) return false;
    const QString trimmedSsid = ssid.trimmed();
    const QByteArray ssidBytes = trimmedSsid.toUtf8();
    if (!WifiConnector::isValidDeviceName(m_deviceName) || !WifiConnector::isValidSsid(ssidBytes)) {
        setHotspotError(QStringLiteral("rejected"));
        emit requestFinished(false, QStringLiteral("rejected"));
        return false;
    }
    if (!WifiConnector::isValidPassphrase(passphrase)) {
        setHotspotError(QStringLiteral("auth"));
        emit requestFinished(false, QStringLiteral("auth"));
        return false;
    }
    if (!m_bus.isConnected()) {
        setHotspotError(QStringLiteral("unavailable"));
        emit requestFinished(false, QStringLiteral("unavailable"));
        return false;
    }

    const quint64 generation = ++m_actionGeneration;
    setHotspotError(QString());
    setHotspotBusy(true);
    QString secretCopy(passphrase);

    QDBusMessage lookup = QDBusMessage::createMethodCall(
        m_service, nmPath, nmInterface, QStringLiteral("GetDeviceByIpIface"));
    lookup.setAutoStartService(false);
    lookup << m_deviceName;
    auto *lookupWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(lookup, kDbusTimeoutMs), this);
    connect(lookupWatcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation, trimmedSsid, ssidBytes, secretCopy = std::move(secretCopy)](
            QDBusPendingCallWatcher *reply) mutable {
            auto scrubSecret = [&secretCopy]() {
                secretCopy.fill(u'\0');
                secretCopy.clear();
            };
            const QDBusPendingReply<QDBusObjectPath> deviceReply = *reply;
            reply->deleteLater();
            if (generation != m_actionGeneration) {
                scrubSecret();
                return;
            }
            if (deviceReply.isError() || deviceReply.value().path().isEmpty()) {
                scrubSecret();
                const QString code = deviceReply.isError()
                    ? WifiConnector::classifyDbusError(deviceReply.error().name())
                    : QStringLiteral("unavailable");
                finishAction(generation, false, code);
                return;
            }

            NMConnectionSettingsMap settings;
            QVariantMap connection;
            connection.insert(QStringLiteral("type"), QStringLiteral("802-11-wireless"));
            connection.insert(QStringLiteral("id"), trimmedSsid);
            connection.insert(QStringLiteral("autoconnect"), false);
            QVariantMap wireless;
            wireless.insert(QStringLiteral("ssid"), ssidBytes);
            wireless.insert(QStringLiteral("mode"), QStringLiteral("ap"));
            wireless.insert(QStringLiteral("band"), QStringLiteral("bg"));
            QVariantMap security;
            security.insert(QStringLiteral("key-mgmt"), QStringLiteral("wpa-psk"));
            security.insert(QStringLiteral("psk"), secretCopy);
            QVariantMap ipv4;
            ipv4.insert(QStringLiteral("method"), QStringLiteral("shared"));
            QVariantMap ipv6;
            ipv6.insert(QStringLiteral("method"), QStringLiteral("ignore"));
            settings.insert(QStringLiteral("connection"), connection);
            settings.insert(QStringLiteral("802-11-wireless"), wireless);
            settings.insert(QStringLiteral("802-11-wireless-security"), security);
            settings.insert(QStringLiteral("ipv4"), ipv4);
            settings.insert(QStringLiteral("ipv6"), ipv6);
            scrubSecret();

            QDBusMessage activate = QDBusMessage::createMethodCall(
                m_service, nmPath, nmInterface, QStringLiteral("AddAndActivateConnection"));
            activate.setAutoStartService(false);
            activate << QVariant::fromValue(settings)
                     << QVariant::fromValue(deviceReply.value())
                     << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")));
            auto *activateWatcher = new QDBusPendingCallWatcher(
                m_bus.asyncCall(activate, kDbusTimeoutMs), this);
            connect(activateWatcher, &QDBusPendingCallWatcher::finished, this,
                [this, generation](QDBusPendingCallWatcher *actReply) {
                    const QDBusPendingReply<QDBusObjectPath, QDBusObjectPath> result = *actReply;
                    actReply->deleteLater();
                    if (generation != m_actionGeneration) return;
                    if (result.isError()) {
                        finishAction(generation, false, WifiConnector::classifyDbusError(result.error().name()));
                        return;
                    }
                    finishAction(generation, true, QString());
                });
        });
    return true;
}

bool NetworkRadioControl::stopHotspot()
{
    if (!m_active || m_hotspotBusy || m_activeHotspotPath.isEmpty() || !m_bus.isConnected())
        return false;
    const quint64 generation = ++m_actionGeneration;
    setHotspotError(QString());
    setHotspotBusy(true);

    QDBusMessage deactivate = QDBusMessage::createMethodCall(
        m_service, nmPath, nmInterface, QStringLiteral("DeactivateConnection"));
    deactivate.setAutoStartService(false);
    deactivate << QVariant::fromValue(QDBusObjectPath(m_activeHotspotPath));
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(deactivate, kDbusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<> actReply = *reply;
            reply->deleteLater();
            if (generation != m_actionGeneration) return;
            if (actReply.isError()) {
                finishAction(generation, false, WifiConnector::classifyDbusError(actReply.error().name()));
                return;
            }
            finishAction(generation, true, QString());
        });
    return true;
}
