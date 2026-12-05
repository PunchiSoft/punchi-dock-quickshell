// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include "inhibitionlease.h"

#include <QDBusConnection>
#include <QDBusObjectPath>
#include <QMap>
#include <QObject>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// Read-only PowerDevil, UPower and PowerProfiles boundary. Never auto-starts
// desktop services, discards late replies from earlier owners or read
// generations, and surfaces missing data explicitly as unavailable.
class EnergyControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool powerDevilAvailable READ powerDevilAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool upowerAvailable READ upowerAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool powerProfilesDaemonAvailable READ powerProfilesDaemonAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool powerProfilesAvailable READ powerProfilesAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool batteriesValid READ batteriesValid NOTIFY stateChanged)
    Q_PROPERTY(bool powerProfileValid READ powerProfileValid NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)

    Q_PROPERTY(QStringList profileChoices READ profileChoices NOTIFY stateChanged)
    Q_PROPERTY(QString currentProfile READ currentProfile NOTIFY stateChanged)
    Q_PROPERTY(QString configuredProfile READ configuredProfile NOTIFY stateChanged)
    Q_PROPERTY(QString performanceInhibitedReason READ performanceInhibitedReason NOTIFY stateChanged)
    Q_PROPERTY(QString performanceDegradedReason READ performanceDegradedReason NOTIFY stateChanged)
    Q_PROPERTY(QVariantList profileHolds READ profileHolds NOTIFY stateChanged)
    Q_PROPERTY(bool tlpInstalled READ tlpInstalled CONSTANT)
    Q_PROPERTY(bool profilePending READ profilePending NOTIFY stateChanged)
    Q_PROPERTY(QString profileError READ profileError NOTIFY stateChanged)

    Q_PROPERTY(QVariantList batteries READ batteries NOTIFY stateChanged)
    Q_PROPERTY(bool hasBatteries READ hasBatteries NOTIFY stateChanged)
    Q_PROPERTY(bool hasInternalBatteries READ hasInternalBatteries NOTIFY stateChanged)
    Q_PROPERTY(bool hasCumulative READ hasCumulative NOTIFY stateChanged)
    Q_PROPERTY(int percent READ percent NOTIFY stateChanged)
    Q_PROPERTY(bool percentKnown READ percentKnown NOTIFY stateChanged)
    Q_PROPERTY(bool pluggedIn READ pluggedIn NOTIFY stateChanged)
    Q_PROPERTY(QString chargeState READ chargeState NOTIFY stateChanged)
    Q_PROPERTY(int healthPercent READ healthPercent NOTIFY stateChanged)
    Q_PROPERTY(bool healthKnown READ healthKnown NOTIFY stateChanged)
    Q_PROPERTY(qint64 remainingMsec READ remainingMsec NOTIFY stateChanged)
    Q_PROPERTY(int chargeStartThreshold READ chargeStartThreshold NOTIFY stateChanged)
    Q_PROPERTY(int chargeStopThreshold READ chargeStopThreshold NOTIFY stateChanged)
    Q_PROPERTY(bool conservationModeEnabled READ conservationModeEnabled NOTIFY stateChanged)

    Q_PROPERTY(bool lidPresent READ lidPresent NOTIFY stateChanged)
    Q_PROPERTY(bool triggersLidAction READ triggersLidAction NOTIFY stateChanged)
    Q_PROPERTY(bool inhibitsLidAction READ inhibitsLidAction NOTIFY stateChanged)
    Q_PROPERTY(bool hasAnyInhibition READ hasAnyInhibition NOTIFY stateChanged)
    Q_PROPERTY(QVariantList requestedInhibitions READ requestedInhibitions NOTIFY stateChanged)
    Q_PROPERTY(bool manualInhibitionAvailable READ manualInhibitionAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool manuallyInhibited READ manuallyInhibited NOTIFY stateChanged)
    Q_PROPERTY(QString manualInhibitionApplicationId READ manualInhibitionApplicationId NOTIFY stateChanged)
    Q_PROPERTY(bool inhibitionPending READ inhibitionPending NOTIFY stateChanged)
    Q_PROPERTY(QString inhibitionError READ inhibitionError NOTIFY stateChanged)

public:
    explicit EnergyControl(QObject *parent = nullptr);

    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool monitoring);

    bool available() const { return m_monitoring && (m_powerDevilAvailable || m_upowerAvailable); }
    bool powerDevilAvailable() const { return m_monitoring && m_powerDevilAvailable; }
    bool upowerAvailable() const { return m_monitoring && m_upowerAvailable; }
    bool powerProfilesDaemonAvailable() const { return m_monitoring && m_powerProfilesDaemonAvailable; }
    bool powerProfilesAvailable() const;
    bool batteriesValid() const { return m_monitoring && m_upowerAvailable && m_batteriesValid; }
    bool powerProfileValid() const { return m_monitoring && m_powerProfileValid; }
    QString lastError() const { return m_lastError; }

    QStringList profileChoices() const { return m_profileChoices; }
    QString currentProfile() const { return m_currentProfile; }
    QString configuredProfile() const { return m_configuredProfile; }
    QString performanceInhibitedReason() const { return m_performanceInhibitedReason; }
    QString performanceDegradedReason() const { return m_performanceDegradedReason; }
    QVariantList profileHolds() const { return m_profileHolds; }
    bool tlpInstalled() const { return m_tlpInstalled; }
    bool profilePending() const { return m_profilePending; }
    QString profileError() const { return m_profileError; }

    QVariantList batteries() const { return m_batteries; }
    bool hasBatteries() const { return m_hasBatteries; }
    bool hasInternalBatteries() const { return m_hasInternalBatteries; }
    bool hasCumulative() const { return m_hasCumulative; }
    int percent() const { return m_percent; }
    bool percentKnown() const { return m_percentKnown; }
    bool pluggedIn() const { return m_pluggedIn; }
    QString chargeState() const { return m_chargeState; }
    int healthPercent() const { return m_healthPercent; }
    bool healthKnown() const { return m_healthKnown; }
    qint64 remainingMsec() const { return m_remainingMsec; }
    int chargeStartThreshold() const { return m_chargeStartThreshold; }
    int chargeStopThreshold() const { return m_chargeStopThreshold; }
    bool conservationModeEnabled() const { return m_conservationModeEnabled; }

    bool lidPresent() const { return m_lidPresent; }
    bool triggersLidAction() const { return m_triggersLidAction; }
    bool inhibitsLidAction() const;
    bool hasAnyInhibition() const { return m_hasAnyInhibition; }
    QVariantList requestedInhibitions() const { return m_requestedInhibitions; }
    bool manualInhibitionAvailable() const { return m_inhibitionLease.available(); }
    bool manuallyInhibited() const { return m_inhibitionLease.active(); }
    QString manualInhibitionApplicationId() const { return m_inhibitionLease.applicationId(); }
    bool inhibitionPending() const { return m_inhibitionLease.pending(); }
    QString inhibitionError() const { return m_inhibitionLease.lastError(); }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setProfile(const QString &profile);
    Q_INVOKABLE bool setManualInhibition(bool inhibited, const QString &reason = QString());

signals:
    void monitoringChanged();
    void stateChanged();
    void profileOperationFinished(const QString &profile, bool success, const QString &error);
    void inhibitionOperationFinished(bool inhibited, bool success, const QString &error);

private slots:
    void onSessionOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);
    void onSystemOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);

    void onProfileChoicesChanged(const QStringList &choices);
    void onCurrentProfileChanged(const QString &profile);
    void onConfiguredProfileChanged(const QString &profile);
    void onPerformanceInhibitedReasonChanged(const QString &reason);
    void onPerformanceDegradedReasonChanged(const QString &reason);
    void onProfileHoldsChanged(const QList<QVariantMap> &holds);

    void onChargeStartThresholdChanged(int threshold);
    void onChargeStopThresholdChanged(int threshold);
    void onBatteryConservationModeChanged(bool enabled);
    void onSmoothedBatteryRemainingTimeChanged(qulonglong msec);
    void onTriggersLidActionChanged(bool triggers);
    void onPowerSaveStatusChanged(bool onBattery);
    void onHasInhibitChanged(bool hasInhibit);
    void onPolicyAgentPropertiesChanged(const QString &interfaceName,
        const QVariantMap &changed, const QStringList &invalidated);

    void onUpowerDeviceAdded(const QDBusObjectPath &path);
    void onUpowerDeviceRemoved(const QDBusObjectPath &path);
    void onUpowerPropertiesChanged(const QString &interfaceName,
        const QVariantMap &changed, const QStringList &invalidated);
    void onUpowerRefreshTimeout();
    void onPowerDevilRefreshTimeout();

private:
    void ensureWatchers();
    void subscribePowerDevil();
    void unsubscribePowerDevil();
    void clearPowerDevilState();
    void readPowerDevilState();
    void readPowerProfilesState();
    void clearPowerProfilesState();
    void readPolicyAgentInhibitions();

    void subscribeUpower();
    void unsubscribeUpower();
    void clearUpowerState();
    void readUpowerState();
    void subscribeUpowerDevice(const QString &path);
    void unsubscribeUpowerDevices();
    void readUpowerDevice(const QString &path, quint64 generation, const QString &owner,
        int pendingToken);

    void recomputeBatterySummary();
    void setLastError(const QString &error);

    QDBusConnection m_sessionBus = QDBusConnection::sessionBus();
    QDBusConnection m_systemBus = QDBusConnection::systemBus();
    QDBusServiceWatcher *m_powerDevilWatcher = nullptr;
    QDBusServiceWatcher *m_upowerWatcher = nullptr;
    QDBusServiceWatcher *m_powerProfilesWatcher = nullptr;

    QTimer m_upowerRefreshTimer;
    QTimer m_powerDevilRefreshTimer;

    bool m_monitoring = false;
    bool m_tlpInstalled = false;

    QString m_powerDevilOwner;
    bool m_powerDevilAvailable = false;
    bool m_powerDevilSubscribed = false;
    quint64 m_powerDevilGeneration = 0;

    QString m_powerProfilesOwner;
    bool m_powerProfilesDaemonAvailable = false;
    quint64 m_powerProfilesGeneration = 0;
    bool m_powerProfileValid = false;
    bool m_profileChoicesValid = false;
    bool m_currentProfileValid = false;

    QString m_upowerOwner;
    bool m_upowerAvailable = false;
    bool m_upowerSubscribed = false;
    bool m_batteriesValid = false;
    quint64 m_upowerGeneration = 0;
    int m_upowerPendingCount = 0;
    int m_upowerReadToken = 0;
    bool m_upowerEnumOk = false;
    QSet<QString> m_subscribedDevicePaths;
    QMap<QString, QVariantMap> m_rawDevices;
    bool m_upowerOnBatteryKnown = false;
    bool m_upowerOnBattery = false;
    bool m_upowerLidPresentKnown = false;
    bool m_upowerLidPresent = false;

    QString m_lastError;

    QStringList m_profileChoices;
    QString m_currentProfile;
    QString m_configuredProfile;
    QString m_performanceInhibitedReason;
    QString m_performanceDegradedReason;
    QVariantList m_profileHolds;
    bool m_profilePending = false;
    QString m_requestedProfile;
    QString m_profileError;
    quint64 m_profileOpGeneration = 0;
    InhibitionLease m_inhibitionLease;

    QVariantList m_batteries;
    bool m_hasBatteries = false;
    bool m_hasInternalBatteries = false;
    bool m_hasCumulative = false;
    int m_percent = -1;
    bool m_percentKnown = false;
    bool m_pluggedIn = true;
    QString m_chargeState = QStringLiteral("unknown");
    int m_healthPercent = -1;
    bool m_healthKnown = false;
    qint64 m_remainingMsec = -1;
    qint64 m_powerDevilRemainingMsec = -1;

    int m_chargeStartThreshold = -1;
    int m_chargeStopThreshold = -1;
    bool m_conservationModeEnabled = false;
    bool m_powerSaveKnown = false;
    bool m_powerSaveActive = false;

    bool m_powerDevilLidPresentKnown = false;
    bool m_powerDevilLidPresent = false;
    bool m_lidPresent = false;
    bool m_triggersLidActionKnown = false;
    bool m_triggersLidAction = true;
    bool m_hasAnyInhibition = false;
    QVariantList m_requestedInhibitions;
};
