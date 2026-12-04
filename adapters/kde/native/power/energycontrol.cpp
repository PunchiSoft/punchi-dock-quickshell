// SPDX-License-Identifier: GPL-3.0-or-later
#include "energycontrol.h"
#include "energyparser.h"

#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QStandardPaths>

namespace {
const QString kSolidService = QStringLiteral("org.kde.Solid.PowerManagement");
const QString kSolidPath = QStringLiteral("/org/kde/Solid/PowerManagement");
const QString kSolidInterface = QStringLiteral("org.kde.Solid.PowerManagement");
const QString kPowerProfilePath = QStringLiteral("/org/kde/Solid/PowerManagement/Actions/PowerProfile");
const QString kPowerProfileInterface = QStringLiteral("org.kde.Solid.PowerManagement.Actions.PowerProfile");
const QString kHandleButtonPath = QStringLiteral("/org/kde/Solid/PowerManagement/Actions/HandleButtonEvents");
const QString kHandleButtonInterface = QStringLiteral("org.kde.Solid.PowerManagement.Actions.HandleButtonEvents");
const QString kPolicyAgentPath = QStringLiteral("/org/kde/Solid/PowerManagement/PolicyAgent");
const QString kPolicyAgentInterface = QStringLiteral("org.kde.Solid.PowerManagement.PolicyAgent");
const QString kFdoPowerPath = QStringLiteral("/org/freedesktop/PowerManagement");
const QString kFdoPowerInterface = QStringLiteral("org.freedesktop.PowerManagement");
const QString kFdoInhibitPath = QStringLiteral("/org/freedesktop/PowerManagement/Inhibit");
const QString kFdoInhibitInterface = QStringLiteral("org.freedesktop.PowerManagement.Inhibit");

const QString kUpowerService = QStringLiteral("org.freedesktop.UPower");
const QString kUpowerPath = QStringLiteral("/org/freedesktop/UPower");
const QString kUpowerInterface = QStringLiteral("org.freedesktop.UPower");
const QString kUpowerDeviceInterface = QStringLiteral("org.freedesktop.UPower.Device");
const QString kUpowerPowerProfilesService = QStringLiteral("org.freedesktop.UPower.PowerProfiles");
const QString kPropertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");

constexpr int kDbusTimeoutMs = 3000;
}

EnergyControl::EnergyControl(QObject *parent) : QObject(parent), m_inhibitionLease(this)
{
    qDBusRegisterMetaType<QList<QVariantMap>>();
    m_tlpInstalled = !QStandardPaths::findExecutable(QStringLiteral("tlp")).isEmpty();

    connect(&m_inhibitionLease, &InhibitionLease::stateChanged,
        this, &EnergyControl::stateChanged);
    connect(&m_inhibitionLease, &InhibitionLease::operationFinished,
        this, &EnergyControl::inhibitionOperationFinished);

    m_upowerRefreshTimer.setSingleShot(true);
    m_upowerRefreshTimer.setInterval(50);
    connect(&m_upowerRefreshTimer, &QTimer::timeout,
        this, &EnergyControl::onUpowerRefreshTimeout);

    m_powerDevilRefreshTimer.setSingleShot(true);
    m_powerDevilRefreshTimer.setInterval(50);
    connect(&m_powerDevilRefreshTimer, &QTimer::timeout,
        this, &EnergyControl::onPowerDevilRefreshTimeout);
}

bool EnergyControl::powerProfilesAvailable() const
{
    return m_monitoring && m_powerDevilAvailable
        && m_powerProfilesDaemonAvailable && m_powerProfileValid;
}

bool EnergyControl::inhibitsLidAction() const
{
    return m_monitoring && m_powerDevilAvailable
        && m_lidPresent && m_triggersLidActionKnown && !m_triggersLidAction;
}

void EnergyControl::ensureWatchers()
{
    if (m_powerDevilWatcher == nullptr) {
        m_powerDevilWatcher = new QDBusServiceWatcher(kSolidService, m_sessionBus,
            QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_powerDevilWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &EnergyControl::onSessionOwnerChanged);
    }
    if (m_upowerWatcher == nullptr) {
        m_upowerWatcher = new QDBusServiceWatcher(kUpowerService, m_systemBus,
            QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_upowerWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &EnergyControl::onSystemOwnerChanged);
    }
    if (m_powerProfilesWatcher == nullptr) {
        m_powerProfilesWatcher = new QDBusServiceWatcher(kUpowerPowerProfilesService, m_systemBus,
            QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_powerProfilesWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &EnergyControl::onSystemOwnerChanged);
    }
}

void EnergyControl::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring) return;
    m_monitoring = monitoring;
    emit monitoringChanged();

    if (monitoring) {
        ensureWatchers();
        m_powerDevilOwner = m_sessionBus.isConnected() && m_sessionBus.interface()
            ? m_sessionBus.interface()->serviceOwner(kSolidService).value() : QString();
        m_powerDevilAvailable = !m_powerDevilOwner.isEmpty();

        m_upowerOwner = m_systemBus.isConnected() && m_systemBus.interface()
            ? m_systemBus.interface()->serviceOwner(kUpowerService).value() : QString();
        m_upowerAvailable = !m_upowerOwner.isEmpty();

        m_powerProfilesOwner = m_systemBus.isConnected() && m_systemBus.interface()
            ? m_systemBus.interface()->serviceOwner(kUpowerPowerProfilesService).value() : QString();
        m_powerProfilesDaemonAvailable = !m_powerProfilesOwner.isEmpty();

        if (m_powerDevilAvailable) {
            subscribePowerDevil();
            readPowerDevilState();
            if (m_powerProfilesDaemonAvailable)
                readPowerProfilesState();
        } else {
            clearPowerDevilState();
        }
        if (m_upowerAvailable) {
            subscribeUpower();
            readUpowerState();
        } else {
            clearUpowerState();
        }
        if (!m_powerDevilAvailable && !m_upowerAvailable)
            setLastError(QStringLiteral("no-service"));
        m_inhibitionLease.setMonitoring(true);
        emit stateChanged();
    } else {
        m_upowerRefreshTimer.stop();
        m_powerDevilRefreshTimer.stop();
        m_inhibitionLease.setMonitoring(false);
        unsubscribePowerDevil();
        unsubscribeUpower();
        m_powerDevilOwner.clear();
        m_powerDevilAvailable = false;
        m_powerProfilesOwner.clear();
        m_powerProfilesDaemonAvailable = false;
        m_upowerOwner.clear();
        m_upowerAvailable = false;
        clearPowerDevilState();
        clearUpowerState();
        setLastError(QStringLiteral("disabled"));
        emit stateChanged();
    }
}

void EnergyControl::refresh()
{
    if (!m_monitoring) return;
    if (m_powerDevilAvailable) m_powerDevilRefreshTimer.start();
    if (m_upowerAvailable) m_upowerRefreshTimer.start();
}

void EnergyControl::setLastError(const QString &error)
{
    m_lastError = error;
}

void EnergyControl::subscribePowerDevil()
{
    if (m_powerDevilSubscribed || !m_monitoring || m_powerDevilOwner.isEmpty()) return;
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("profileChoicesChanged"), this, SLOT(onProfileChoicesChanged(QStringList)));
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("currentProfileChanged"), this, SLOT(onCurrentProfileChanged(QString)));
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("configuredProfileChanged"), this, SLOT(onConfiguredProfileChanged(QString)));
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("performanceInhibitedReasonChanged"), this,
        SLOT(onPerformanceInhibitedReasonChanged(QString)));
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("performanceDegradedReasonChanged"), this,
        SLOT(onPerformanceDegradedReasonChanged(QString)));
    m_sessionBus.connect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("profileHoldsChanged"), this,
        SLOT(onProfileHoldsChanged(QList<QVariantMap>)));

    m_sessionBus.connect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("chargeStartThresholdChanged"), this, SLOT(onChargeStartThresholdChanged(int)));
    m_sessionBus.connect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("chargeStopThresholdChanged"), this, SLOT(onChargeStopThresholdChanged(int)));
    m_sessionBus.connect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("batteryConservationModeChanged"), this,
        SLOT(onBatteryConservationModeChanged(bool)));
    m_sessionBus.connect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("smoothedBatteryRemainingTimeChanged"), this,
        SLOT(onSmoothedBatteryRemainingTimeChanged(qulonglong)));

    m_sessionBus.connect(kSolidService, kHandleButtonPath, kHandleButtonInterface,
        QStringLiteral("triggersLidActionChanged"), this, SLOT(onTriggersLidActionChanged(bool)));
    m_sessionBus.connect(kSolidService, kFdoPowerPath, kFdoPowerInterface,
        QStringLiteral("PowerSaveStatusChanged"), this, SLOT(onPowerSaveStatusChanged(bool)));
    m_sessionBus.connect(kSolidService, kFdoInhibitPath, kFdoInhibitInterface,
        QStringLiteral("HasInhibitChanged"), this, SLOT(onHasInhibitChanged(bool)));
    m_sessionBus.connect(kSolidService, kPolicyAgentPath, kPropertiesInterface,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onPolicyAgentPropertiesChanged(QString,QVariantMap,QStringList)));
    m_powerDevilSubscribed = true;
}

void EnergyControl::unsubscribePowerDevil()
{
    if (!m_powerDevilSubscribed) return;
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("profileChoicesChanged"), this, SLOT(onProfileChoicesChanged(QStringList)));
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("currentProfileChanged"), this, SLOT(onCurrentProfileChanged(QString)));
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("configuredProfileChanged"), this, SLOT(onConfiguredProfileChanged(QString)));
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("performanceInhibitedReasonChanged"), this,
        SLOT(onPerformanceInhibitedReasonChanged(QString)));
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("performanceDegradedReasonChanged"), this,
        SLOT(onPerformanceDegradedReasonChanged(QString)));
    m_sessionBus.disconnect(kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("profileHoldsChanged"), this,
        SLOT(onProfileHoldsChanged(QList<QVariantMap>)));

    m_sessionBus.disconnect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("chargeStartThresholdChanged"), this, SLOT(onChargeStartThresholdChanged(int)));
    m_sessionBus.disconnect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("chargeStopThresholdChanged"), this, SLOT(onChargeStopThresholdChanged(int)));
    m_sessionBus.disconnect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("batteryConservationModeChanged"), this,
        SLOT(onBatteryConservationModeChanged(bool)));
    m_sessionBus.disconnect(kSolidService, kSolidPath, kSolidInterface,
        QStringLiteral("smoothedBatteryRemainingTimeChanged"), this,
        SLOT(onSmoothedBatteryRemainingTimeChanged(qulonglong)));

    m_sessionBus.disconnect(kSolidService, kHandleButtonPath, kHandleButtonInterface,
        QStringLiteral("triggersLidActionChanged"), this, SLOT(onTriggersLidActionChanged(bool)));
    m_sessionBus.disconnect(kSolidService, kFdoPowerPath, kFdoPowerInterface,
        QStringLiteral("PowerSaveStatusChanged"), this, SLOT(onPowerSaveStatusChanged(bool)));
    m_sessionBus.disconnect(kSolidService, kFdoInhibitPath, kFdoInhibitInterface,
        QStringLiteral("HasInhibitChanged"), this, SLOT(onHasInhibitChanged(bool)));
    m_sessionBus.disconnect(kSolidService, kPolicyAgentPath, kPropertiesInterface,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onPolicyAgentPropertiesChanged(QString,QVariantMap,QStringList)));
    m_powerDevilSubscribed = false;
}

void EnergyControl::clearPowerProfilesState()
{
    ++m_powerProfilesGeneration;
    ++m_profileOpGeneration;
    m_powerProfileValid = false;
    m_profileChoicesValid = false;
    m_currentProfileValid = false;
    m_profileChoices.clear();
    m_currentProfile.clear();
    m_configuredProfile.clear();
    m_performanceInhibitedReason.clear();
    m_performanceDegradedReason.clear();
    m_profileHolds.clear();
    if (m_profilePending) {
        const QString requested = m_requestedProfile;
        m_profilePending = false;
        m_requestedProfile.clear();
        m_profileError = QStringLiteral("unavailable");
        emit profileOperationFinished(requested, false, m_profileError);
    } else {
        m_profileError.clear();
    }
}

void EnergyControl::clearPowerDevilState()
{
    ++m_powerDevilGeneration;
    clearPowerProfilesState();
    m_powerDevilRemainingMsec = -1;
    m_chargeStartThreshold = -1;
    m_chargeStopThreshold = -1;
    m_conservationModeEnabled = false;
    m_powerSaveKnown = false;
    m_powerSaveActive = false;
    m_powerDevilLidPresentKnown = false;
    m_powerDevilLidPresent = false;
    m_triggersLidActionKnown = false;
    m_triggersLidAction = true;
    m_hasAnyInhibition = false;
    m_requestedInhibitions.clear();
    recomputeBatterySummary();
}

void EnergyControl::readPowerProfilesState()
{
    if (!m_monitoring || !m_powerDevilAvailable || !m_powerProfilesDaemonAvailable)
        return;
    const quint64 pdGen = m_powerDevilGeneration;
    const quint64 ppGen = ++m_powerProfilesGeneration;
    const QString pdOwner = m_powerDevilOwner;
    const QString ppOwner = m_powerProfilesOwner;
    m_profileChoicesValid = false;
    m_currentProfileValid = false;
    m_powerProfileValid = false;

    auto validContext = [this, pdGen, ppGen, pdOwner, ppOwner]() {
        return m_monitoring && m_powerDevilAvailable && m_powerProfilesDaemonAvailable
            && pdGen == m_powerDevilGeneration && ppGen == m_powerProfilesGeneration
            && pdOwner == m_powerDevilOwner && ppOwner == m_powerProfilesOwner;
    };

    auto updateValidity = [this]() {
        m_powerProfileValid = m_profileChoicesValid && m_currentProfileValid;
        if (m_powerProfileValid) setLastError(QString());
    };

    auto *choicesCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("profileChoices")), kDbusTimeoutMs), this);
    connect(choicesCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext, updateValidity](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<QStringList> reply = *call;
            if (!reply.isValid()) {
                m_profileChoicesValid = false;
                m_powerProfileValid = false;
                m_profileChoices.clear();
                setLastError(QStringLiteral("profile-read-failed"));
                emit stateChanged();
                return;
            }
            m_profileChoices = reply.value();
            m_profileChoicesValid = true;
            updateValidity();
            emit stateChanged();
        });

    auto *currentCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("currentProfile")), kDbusTimeoutMs), this);
    connect(currentCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext, updateValidity](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<QString> reply = *call;
            if (!reply.isValid()) {
                m_currentProfileValid = false;
                m_powerProfileValid = false;
                m_currentProfile.clear();
                setLastError(QStringLiteral("profile-read-failed"));
                emit stateChanged();
                return;
            }
            m_currentProfile = reply.value();
            m_currentProfileValid = true;
            updateValidity();
            emit stateChanged();
        });

    auto *configuredCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("configuredProfile")), kDbusTimeoutMs), this);
    connect(configuredCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<QString> reply = *call;
            if (reply.isValid()) {
                m_configuredProfile = reply.value();
                emit stateChanged();
            }
        });

    auto *inhibitedCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("performanceInhibitedReason")), kDbusTimeoutMs), this);
    connect(inhibitedCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<QString> reply = *call;
            if (reply.isValid()) {
                m_performanceInhibitedReason = reply.value();
                emit stateChanged();
            }
        });

    auto *degradedCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("performanceDegradedReason")), kDbusTimeoutMs), this);
    connect(degradedCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<QString> reply = *call;
            if (reply.isValid()) {
                m_performanceDegradedReason = reply.value();
                emit stateChanged();
            }
        });

    auto *holdsCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kPowerProfilePath,
            kPowerProfileInterface, QStringLiteral("profileHolds")), kDbusTimeoutMs), this);
    connect(holdsCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            if (call->isError() || call->reply().arguments().isEmpty()) return;
            m_profileHolds = PunchiEnergy::parseProfileHolds(call->reply().arguments().first());
            emit stateChanged();
        });
}

void EnergyControl::readPolicyAgentInhibitions()
{
    if (!m_monitoring || !m_powerDevilAvailable || m_powerDevilOwner.isEmpty()) return;
    const quint64 gen = m_powerDevilGeneration;
    const QString owner = m_powerDevilOwner;

    QDBusMessage reqMsg = QDBusMessage::createMethodCall(kSolidService, kPolicyAgentPath,
        kPropertiesInterface, QStringLiteral("Get"));
    reqMsg << kPolicyAgentInterface << QStringLiteral("RequestedInhibitions");
    auto *reqCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(reqMsg, kDbusTimeoutMs), this);
    connect(reqCall, &QDBusPendingCallWatcher::finished, this,
        [this, gen, owner](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || gen != m_powerDevilGeneration || owner != m_powerDevilOwner) return;
            if (call->isError() || call->reply().arguments().isEmpty()) return;
            m_requestedInhibitions = PunchiEnergy::parseRequestedInhibitions(
                call->reply().arguments().first());
            emit stateChanged();
        });
}

void EnergyControl::readPowerDevilState()
{
    if (!m_monitoring || !m_powerDevilAvailable || m_powerDevilOwner.isEmpty()) return;
    const quint64 gen = ++m_powerDevilGeneration;
    const QString owner = m_powerDevilOwner;
    auto validContext = [this, gen, owner]() {
        return m_monitoring && m_powerDevilAvailable
            && gen == m_powerDevilGeneration && owner == m_powerDevilOwner;
    };

    auto *startCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kSolidPath,
            kSolidInterface, QStringLiteral("chargeStartThreshold")), kDbusTimeoutMs), this);
    connect(startCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<int> reply = *call;
            if (reply.isValid()) {
                m_chargeStartThreshold = reply.value();
                emit stateChanged();
            }
        });

    auto *stopCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kSolidPath,
            kSolidInterface, QStringLiteral("chargeStopThreshold")), kDbusTimeoutMs), this);
    connect(stopCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<int> reply = *call;
            if (reply.isValid()) {
                m_chargeStopThreshold = reply.value();
                recomputeBatterySummary();
                emit stateChanged();
            }
        });

    auto *consCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kSolidPath,
            kSolidInterface, QStringLiteral("isBatteryConservationModeEnabled")), kDbusTimeoutMs), this);
    connect(consCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<bool> reply = *call;
            if (reply.isValid()) {
                m_conservationModeEnabled = reply.value();
                emit stateChanged();
            }
        });

    auto *remCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kSolidPath,
            kSolidInterface, QStringLiteral("smoothedBatteryRemainingTime")), kDbusTimeoutMs), this);
    connect(remCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<qulonglong> reply = *call;
            if (reply.isValid()) {
                m_powerDevilRemainingMsec = static_cast<qint64>(reply.value());
                recomputeBatterySummary();
                emit stateChanged();
            }
        });

    auto *lidCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kSolidPath,
            kSolidInterface, QStringLiteral("isLidPresent")), kDbusTimeoutMs), this);
    connect(lidCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<bool> reply = *call;
            if (reply.isValid()) {
                m_powerDevilLidPresentKnown = true;
                m_powerDevilLidPresent = reply.value();
                m_lidPresent = m_powerDevilLidPresent;
                emit stateChanged();
            }
        });

    auto *triggersCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kHandleButtonPath,
            kHandleButtonInterface, QStringLiteral("triggersLidAction")), kDbusTimeoutMs), this);
    connect(triggersCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<bool> reply = *call;
            if (reply.isValid()) {
                m_triggersLidActionKnown = true;
                m_triggersLidAction = reply.value();
                emit stateChanged();
            }
        });

    auto *psCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kFdoPowerPath,
            kFdoPowerInterface, QStringLiteral("GetPowerSaveStatus")), kDbusTimeoutMs), this);
    connect(psCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<bool> reply = *call;
            if (reply.isValid()) {
                m_powerSaveKnown = true;
                m_powerSaveActive = reply.value();
                recomputeBatterySummary();
                emit stateChanged();
            }
        });

    auto *inhCall = new QDBusPendingCallWatcher(m_sessionBus.asyncCall(
        QDBusMessage::createMethodCall(kSolidService, kFdoInhibitPath,
            kFdoInhibitInterface, QStringLiteral("HasInhibit")), kDbusTimeoutMs), this);
    connect(inhCall, &QDBusPendingCallWatcher::finished, this,
        [this, validContext](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!validContext()) return;
            const QDBusReply<bool> reply = *call;
            if (reply.isValid()) {
                m_hasAnyInhibition = reply.value();
                emit stateChanged();
            }
        });

    readPolicyAgentInhibitions();
}

void EnergyControl::subscribeUpower()
{
    if (m_upowerSubscribed || !m_monitoring || m_upowerOwner.isEmpty()) return;
    m_systemBus.connect(kUpowerService, kUpowerPath, kUpowerInterface,
        QStringLiteral("DeviceAdded"), this, SLOT(onUpowerDeviceAdded(QDBusObjectPath)));
    m_systemBus.connect(kUpowerService, kUpowerPath, kUpowerInterface,
        QStringLiteral("DeviceRemoved"), this, SLOT(onUpowerDeviceRemoved(QDBusObjectPath)));
    m_systemBus.connect(kUpowerService, kUpowerPath, kPropertiesInterface,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onUpowerPropertiesChanged(QString,QVariantMap,QStringList)));
    m_upowerSubscribed = true;
}

void EnergyControl::subscribeUpowerDevice(const QString &path)
{
    if (m_subscribedDevicePaths.contains(path) || !m_monitoring || m_upowerOwner.isEmpty())
        return;
    if (m_systemBus.connect(kUpowerService, path, kPropertiesInterface,
            QStringLiteral("PropertiesChanged"), this,
            SLOT(onUpowerPropertiesChanged(QString,QVariantMap,QStringList)))) {
        m_subscribedDevicePaths.insert(path);
    }
}

void EnergyControl::unsubscribeUpowerDevices()
{
    for (const QString &path : std::as_const(m_subscribedDevicePaths)) {
        m_systemBus.disconnect(kUpowerService, path, kPropertiesInterface,
            QStringLiteral("PropertiesChanged"), this,
            SLOT(onUpowerPropertiesChanged(QString,QVariantMap,QStringList)));
    }
    m_subscribedDevicePaths.clear();
}

void EnergyControl::unsubscribeUpower()
{
    unsubscribeUpowerDevices();
    if (!m_upowerSubscribed) return;
    m_systemBus.disconnect(kUpowerService, kUpowerPath, kUpowerInterface,
        QStringLiteral("DeviceAdded"), this, SLOT(onUpowerDeviceAdded(QDBusObjectPath)));
    m_systemBus.disconnect(kUpowerService, kUpowerPath, kUpowerInterface,
        QStringLiteral("DeviceRemoved"), this, SLOT(onUpowerDeviceRemoved(QDBusObjectPath)));
    m_systemBus.disconnect(kUpowerService, kUpowerPath, kPropertiesInterface,
        QStringLiteral("PropertiesChanged"), this,
        SLOT(onUpowerPropertiesChanged(QString,QVariantMap,QStringList)));
    m_upowerSubscribed = false;
}

void EnergyControl::clearUpowerState()
{
    ++m_upowerGeneration;
    ++m_upowerReadToken;
    m_upowerPendingCount = 0;
    m_upowerEnumOk = false;
    m_batteriesValid = false;
    m_rawDevices.clear();
    m_upowerOnBatteryKnown = false;
    m_upowerOnBattery = false;
    m_upowerLidPresentKnown = false;
    m_upowerLidPresent = false;
    if (!m_powerDevilLidPresentKnown)
        m_lidPresent = false;
    recomputeBatterySummary();
}

void EnergyControl::readUpowerState()
{
    if (!m_monitoring || !m_upowerAvailable || m_upowerOwner.isEmpty()) return;
    const quint64 gen = ++m_upowerGeneration;
    const QString owner = m_upowerOwner;
    const int token = ++m_upowerReadToken;
    m_upowerPendingCount = 2;
    m_upowerEnumOk = false;

    QDBusMessage propsMsg = QDBusMessage::createMethodCall(kUpowerService, kUpowerPath,
        kPropertiesInterface, QStringLiteral("GetAll"));
    propsMsg << kUpowerInterface;
    auto *propsCall = new QDBusPendingCallWatcher(m_systemBus.asyncCall(propsMsg, kDbusTimeoutMs), this);
    connect(propsCall, &QDBusPendingCallWatcher::finished, this,
        [this, gen, owner, token](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || gen != m_upowerGeneration || owner != m_upowerOwner
                || token != m_upowerReadToken) {
                return;
            }
            if (!call->isError() && !call->reply().arguments().isEmpty()) {
                const QVariantMap map = PunchiEnergy::unwrapDbusMap(call->reply().arguments().first());
                if (map.contains(QStringLiteral("OnBattery"))) {
                    m_upowerOnBatteryKnown = true;
                    m_upowerOnBattery = map.value(QStringLiteral("OnBattery")).toBool();
                }
                if (map.contains(QStringLiteral("LidIsPresent"))) {
                    m_upowerLidPresentKnown = true;
                    m_upowerLidPresent = map.value(QStringLiteral("LidIsPresent")).toBool();
                    if (!m_powerDevilLidPresentKnown)
                        m_lidPresent = m_upowerLidPresent;
                }
            }
            if (--m_upowerPendingCount <= 0) {
                m_batteriesValid = m_upowerEnumOk;
                recomputeBatterySummary();
                emit stateChanged();
            }
        });

    auto *enumCall = new QDBusPendingCallWatcher(m_systemBus.asyncCall(
        QDBusMessage::createMethodCall(kUpowerService, kUpowerPath,
            kUpowerInterface, QStringLiteral("EnumerateDevices")), kDbusTimeoutMs), this);
    connect(enumCall, &QDBusPendingCallWatcher::finished, this,
        [this, gen, owner, token](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || gen != m_upowerGeneration || owner != m_upowerOwner
                || token != m_upowerReadToken) {
                return;
            }
            const QDBusReply<QList<QDBusObjectPath>> reply = *call;
            if (!reply.isValid()) {
                m_upowerPendingCount = 0;
                m_upowerEnumOk = false;
                m_batteriesValid = false;
                m_rawDevices.clear();
                setLastError(QStringLiteral("upower-read-failed"));
                recomputeBatterySummary();
                emit stateChanged();
                return;
            }
            m_upowerEnumOk = true;
            QSet<QString> currentPaths;
            const QList<QDBusObjectPath> paths = reply.value();
            for (const QDBusObjectPath &objPath : paths) {
                const QString path = objPath.path();
                if (!path.isEmpty() && !path.endsWith(QStringLiteral("/DisplayDevice")))
                    currentPaths.insert(path);
            }
            for (auto it = m_rawDevices.begin(); it != m_rawDevices.end();) {
                if (!currentPaths.contains(it.key()))
                    it = m_rawDevices.erase(it);
                else
                    ++it;
            }
            --m_upowerPendingCount;
            if (currentPaths.isEmpty()) {
                if (m_upowerPendingCount <= 0) {
                    m_batteriesValid = m_upowerEnumOk;
                    recomputeBatterySummary();
                    emit stateChanged();
                }
                return;
            }
            m_upowerPendingCount += currentPaths.size();
            for (const QString &path : currentPaths) {
                subscribeUpowerDevice(path);
                readUpowerDevice(path, gen, owner, token);
            }
        });
}

void EnergyControl::readUpowerDevice(const QString &path, quint64 generation,
    const QString &owner, int pendingToken)
{
    QDBusMessage devMsg = QDBusMessage::createMethodCall(kUpowerService, path,
        kPropertiesInterface, QStringLiteral("GetAll"));
    devMsg << kUpowerDeviceInterface;
    auto *call = new QDBusPendingCallWatcher(m_systemBus.asyncCall(devMsg, kDbusTimeoutMs), this);
    connect(call, &QDBusPendingCallWatcher::finished, this,
        [this, path, generation, owner, pendingToken](QDBusPendingCallWatcher *watcher) {
            watcher->deleteLater();
            if (!m_monitoring || generation != m_upowerGeneration || owner != m_upowerOwner
                || pendingToken != m_upowerReadToken) {
                return;
            }
            if (!watcher->isError() && !watcher->reply().arguments().isEmpty()) {
                m_rawDevices.insert(path,
                    PunchiEnergy::unwrapDbusMap(watcher->reply().arguments().first()));
            }
            if (--m_upowerPendingCount <= 0) {
                m_batteriesValid = m_upowerEnumOk;
                recomputeBatterySummary();
                emit stateChanged();
            }
        });
}

void EnergyControl::recomputeBatterySummary()
{
    const QVariantMap summary = PunchiEnergy::summarizeDevices(
        m_rawDevices, m_upowerOnBatteryKnown, m_upowerOnBattery,
        m_powerSaveKnown, m_powerSaveActive,
        m_chargeStopThreshold, m_powerDevilRemainingMsec);
    m_batteries = summary.value(QStringLiteral("batteries")).toList();
    m_hasBatteries = summary.value(QStringLiteral("hasBatteries")).toBool();
    m_hasInternalBatteries = summary.value(QStringLiteral("hasInternalBatteries")).toBool();
    m_hasCumulative = summary.value(QStringLiteral("hasCumulative")).toBool();
    m_percent = summary.value(QStringLiteral("percent")).toInt();
    m_percentKnown = summary.value(QStringLiteral("percentKnown")).toBool();
    m_pluggedIn = summary.value(QStringLiteral("pluggedIn")).toBool();
    m_chargeState = summary.value(QStringLiteral("chargeState")).toString();
    m_healthPercent = summary.value(QStringLiteral("healthPercent")).toInt();
    m_healthKnown = summary.value(QStringLiteral("healthKnown")).toBool();
    m_remainingMsec = summary.value(QStringLiteral("remainingMsec")).toLongLong();
    if (m_chargeStopThreshold < 0)
        m_chargeStopThreshold = summary.value(QStringLiteral("chargeStopThreshold")).toInt();
}

void EnergyControl::onSessionOwnerChanged(const QString &service, const QString &oldOwner,
    const QString &newOwner)
{
    Q_UNUSED(oldOwner)
    if (!m_monitoring || service != kSolidService) return;
    unsubscribePowerDevil();
    if (newOwner.isEmpty()) {
        m_powerDevilOwner.clear();
        m_powerDevilAvailable = false;
        clearPowerDevilState();
        if (!m_upowerAvailable) setLastError(QStringLiteral("no-service"));
        emit stateChanged();
        return;
    }
    m_powerDevilOwner = newOwner;
    m_powerDevilAvailable = true;
    clearPowerDevilState();
    subscribePowerDevil();
    readPowerDevilState();
    if (m_powerProfilesDaemonAvailable) readPowerProfilesState();
    emit stateChanged();
}

void EnergyControl::onSystemOwnerChanged(const QString &service, const QString &oldOwner,
    const QString &newOwner)
{
    Q_UNUSED(oldOwner)
    if (!m_monitoring) return;
    if (service == kUpowerService) {
        unsubscribeUpower();
        if (newOwner.isEmpty()) {
            m_upowerOwner.clear();
            m_upowerAvailable = false;
            clearUpowerState();
            if (!m_powerDevilAvailable) setLastError(QStringLiteral("no-service"));
            emit stateChanged();
            return;
        }
        m_upowerOwner = newOwner;
        m_upowerAvailable = true;
        clearUpowerState();
        subscribeUpower();
        readUpowerState();
        emit stateChanged();
    } else if (service == kUpowerPowerProfilesService) {
        if (newOwner.isEmpty()) {
            m_powerProfilesOwner.clear();
            m_powerProfilesDaemonAvailable = false;
            clearPowerProfilesState();
            emit stateChanged();
            return;
        }
        m_powerProfilesOwner = newOwner;
        m_powerProfilesDaemonAvailable = true;
        clearPowerProfilesState();
        if (m_powerDevilAvailable) readPowerProfilesState();
        emit stateChanged();
    }
}

void EnergyControl::onProfileChoicesChanged(const QStringList &choices)
{
    m_profileChoices = choices;
    m_profileChoicesValid = true;
    m_powerProfileValid = m_profileChoicesValid && m_currentProfileValid;
    emit stateChanged();
}

void EnergyControl::onCurrentProfileChanged(const QString &profile)
{
    m_currentProfile = profile;
    m_currentProfileValid = true;
    m_powerProfileValid = m_profileChoicesValid && m_currentProfileValid;
    emit stateChanged();
}

void EnergyControl::onConfiguredProfileChanged(const QString &profile)
{
    m_configuredProfile = profile;
    emit stateChanged();
}

void EnergyControl::onPerformanceInhibitedReasonChanged(const QString &reason)
{
    m_performanceInhibitedReason = reason;
    emit stateChanged();
}

void EnergyControl::onPerformanceDegradedReasonChanged(const QString &reason)
{
    m_performanceDegradedReason = reason;
    emit stateChanged();
}

void EnergyControl::onProfileHoldsChanged(const QList<QVariantMap> &holds)
{
    QVariantList list;
    for (const QVariantMap &raw : holds) {
        QVariantMap item;
        item.insert(QStringLiteral("applicationId"), raw.value(QStringLiteral("ApplicationId")).toString());
        item.insert(QStringLiteral("profile"), raw.value(QStringLiteral("Profile")).toString());
        item.insert(QStringLiteral("reason"), raw.value(QStringLiteral("Reason")).toString());
        list.append(item);
    }
    m_profileHolds = list;
    emit stateChanged();
}

bool EnergyControl::setProfile(const QString &profile)
{
    if (!m_monitoring || !powerProfilesAvailable()) {
        m_profileError = QStringLiteral("unavailable");
        emit stateChanged();
        emit profileOperationFinished(profile, false, m_profileError);
        return false;
    }
    if (m_profilePending) return false;
    if (!m_profileChoices.contains(profile)) {
        m_profileError = QStringLiteral("unsupported");
        emit stateChanged();
        emit profileOperationFinished(profile, false, m_profileError);
        return false;
    }
    if (profile == m_currentProfile) {
        m_profileError.clear();
        emit stateChanged();
        emit profileOperationFinished(profile, true, QString());
        return true;
    }

    const quint64 opGen = ++m_profileOpGeneration;
    const quint64 pdGen = m_powerDevilGeneration;
    const quint64 ppGen = m_powerProfilesGeneration;
    const QString pdOwner = m_powerDevilOwner;
    const QString ppOwner = m_powerProfilesOwner;

    m_profilePending = true;
    m_requestedProfile = profile;
    m_profileError.clear();
    emit stateChanged();

    QDBusMessage writeMsg = QDBusMessage::createMethodCall(
        kSolidService, kPowerProfilePath, kPowerProfileInterface,
        QStringLiteral("setProfile"));
    writeMsg << profile;
    auto *writeCall = new QDBusPendingCallWatcher(
        m_sessionBus.asyncCall(writeMsg, kDbusTimeoutMs), this);
    connect(writeCall, &QDBusPendingCallWatcher::finished, this,
        [this, profile, opGen, pdGen, ppGen, pdOwner, ppOwner](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (!m_monitoring || opGen != m_profileOpGeneration
                || pdGen != m_powerDevilGeneration || ppGen != m_powerProfilesGeneration
                || pdOwner != m_powerDevilOwner || ppOwner != m_powerProfilesOwner) {
                return;
            }
            if (call->isError()) {
                m_profilePending = false;
                m_requestedProfile.clear();
                m_profileError = PunchiEnergy::classifyDbusError(call->error().name());
                emit stateChanged();
                emit profileOperationFinished(profile, false, m_profileError);
                return;
            }
            // Confirm via native read-back before reporting the profile change.
            QDBusMessage readMsg = QDBusMessage::createMethodCall(
                kSolidService, kPowerProfilePath, kPowerProfileInterface,
                QStringLiteral("currentProfile"));
            auto *readCall = new QDBusPendingCallWatcher(
                m_sessionBus.asyncCall(readMsg, kDbusTimeoutMs), this);
            connect(readCall, &QDBusPendingCallWatcher::finished, this,
                [this, profile, opGen, pdGen, ppGen, pdOwner, ppOwner](
                    QDBusPendingCallWatcher *readWatcher) {
                    readWatcher->deleteLater();
                    if (!m_monitoring || opGen != m_profileOpGeneration
                        || pdGen != m_powerDevilGeneration
                        || ppGen != m_powerProfilesGeneration
                        || pdOwner != m_powerDevilOwner
                        || ppOwner != m_powerProfilesOwner) {
                        return;
                    }
                    m_profilePending = false;
                    m_requestedProfile.clear();
                    const QDBusReply<QString> reply = *readWatcher;
                    if (!reply.isValid()) {
                        m_profileError = PunchiEnergy::classifyDbusError(
                            readWatcher->error().name());
                        emit stateChanged();
                        emit profileOperationFinished(profile, false, m_profileError);
                        return;
                    }
                    m_currentProfile = reply.value();
                    m_currentProfileValid = true;
                    m_powerProfileValid = m_profileChoicesValid && m_currentProfileValid;
                    const bool confirmed = (m_currentProfile == profile);
                    m_profileError = confirmed ? QString() : QStringLiteral("unconfirmed");
                    emit stateChanged();
                    emit profileOperationFinished(profile, confirmed, m_profileError);
                });
        });
    return true;
}

bool EnergyControl::setManualInhibition(bool inhibited, const QString &reason)
{
    if (!m_monitoring) {
        emit inhibitionOperationFinished(inhibited, false, QStringLiteral("unavailable"));
        return false;
    }
    return m_inhibitionLease.setInhibited(inhibited, reason);
}

void EnergyControl::onChargeStartThresholdChanged(int threshold)
{
    m_chargeStartThreshold = threshold;
    emit stateChanged();
}

void EnergyControl::onChargeStopThresholdChanged(int threshold)
{
    m_chargeStopThreshold = threshold;
    recomputeBatterySummary();
    emit stateChanged();
}

void EnergyControl::onBatteryConservationModeChanged(bool enabled)
{
    m_conservationModeEnabled = enabled;
    emit stateChanged();
}

void EnergyControl::onSmoothedBatteryRemainingTimeChanged(qulonglong msec)
{
    m_powerDevilRemainingMsec = static_cast<qint64>(msec);
    recomputeBatterySummary();
    emit stateChanged();
}

void EnergyControl::onTriggersLidActionChanged(bool triggers)
{
    m_triggersLidActionKnown = true;
    m_triggersLidAction = triggers;
    emit stateChanged();
}

void EnergyControl::onPowerSaveStatusChanged(bool onBattery)
{
    m_powerSaveKnown = true;
    m_powerSaveActive = onBattery;
    recomputeBatterySummary();
    emit stateChanged();
}

void EnergyControl::onHasInhibitChanged(bool hasInhibit)
{
    m_hasAnyInhibition = hasInhibit;
    emit stateChanged();
}

void EnergyControl::onPolicyAgentPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    Q_UNUSED(interfaceName)
    if (!m_monitoring || !m_powerDevilAvailable) return;
    if (changed.contains(QStringLiteral("RequestedInhibitions"))
        || invalidated.contains(QStringLiteral("RequestedInhibitions"))
        || changed.contains(QStringLiteral("ActiveInhibitions"))
        || invalidated.contains(QStringLiteral("ActiveInhibitions"))) {
        readPolicyAgentInhibitions();
    }
}

void EnergyControl::onUpowerDeviceAdded(const QDBusObjectPath &path)
{
    Q_UNUSED(path)
    if (m_monitoring && m_upowerAvailable) m_upowerRefreshTimer.start();
}

void EnergyControl::onUpowerDeviceRemoved(const QDBusObjectPath &path)
{
    const QString pathStr = path.path();
    if (m_subscribedDevicePaths.remove(pathStr)) {
        m_systemBus.disconnect(kUpowerService, pathStr, kPropertiesInterface,
            QStringLiteral("PropertiesChanged"), this,
            SLOT(onUpowerPropertiesChanged(QString,QVariantMap,QStringList)));
    }
    m_rawDevices.remove(pathStr);
    if (m_monitoring && m_upowerAvailable) m_upowerRefreshTimer.start();
}

void EnergyControl::onUpowerPropertiesChanged(const QString &interfaceName,
    const QVariantMap &changed, const QStringList &invalidated)
{
    Q_UNUSED(interfaceName)
    Q_UNUSED(changed)
    Q_UNUSED(invalidated)
    if (m_monitoring && m_upowerAvailable) m_upowerRefreshTimer.start();
}

void EnergyControl::onUpowerRefreshTimeout()
{
    if (m_monitoring && m_upowerAvailable) readUpowerState();
}

void EnergyControl::onPowerDevilRefreshTimeout()
{
    if (m_monitoring && m_powerDevilAvailable) {
        readPowerDevilState();
        if (m_powerProfilesDaemonAvailable) readPowerProfilesState();
    }
}
