// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KConfigWatcher>
#include <KSharedConfig>
#include <QDBusConnection>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// KWin Night Light boundary over D-Bus and kwinrc [NightColor].
class NightLightControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool enabled READ enabled NOTIFY stateChanged)
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    Q_PROPERTY(bool inhibited READ inhibited NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
    Q_PROPERTY(int currentTemperature READ currentTemperature NOTIFY stateChanged)
    Q_PROPERTY(int targetTemperature READ targetTemperature NOTIFY stateChanged)
    Q_PROPERTY(int strength READ strength NOTIFY stateChanged)
    Q_PROPERTY(int mode READ mode NOTIFY stateChanged)

public:
    explicit NightLightControl(QObject *parent = nullptr);
    ~NightLightControl() override;

    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool monitoring);
    bool available() const { return m_available; }
    bool enabled() const { return m_enabled; }
    bool running() const { return m_running; }
    bool inhibited() const { return m_inhibited; }
    bool busy() const { return m_busy; }
    int currentTemperature() const { return m_currentTemperature; }
    int targetTemperature() const { return m_targetTemperature; }
    int strength() const { return m_strength; }
    int mode() const { return m_mode; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setEnabled(bool enabled);
    Q_INVOKABLE bool setMode(int mode);
    Q_INVOKABLE bool setInhibited(bool inhibit);
    Q_INVOKABLE bool previewStrength(int strength);
    Q_INVOKABLE bool setStrength(int strength);
    Q_INVOKABLE void stopPreview();

    static int strengthForTemperature(int temperature);
    static int temperatureForStrength(int strength);

signals:
    void monitoringChanged();
    void stateChanged();

private slots:
    void onPropertiesChanged(const QString &interfaceName,
        const QVariantMap &changed, const QStringList &invalidated);

private:
    void readConfiguration();
    void requestKWinReconfigure();
    void releaseOwnedCookie();
    void setBusy(bool busy);

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_configWatcher;
    quint64 m_refreshGeneration = 0;
    bool m_inhibitPending = false;
    bool m_monitoring = false;
    bool m_available = false;
    bool m_enabled = false;
    bool m_running = false;
    bool m_inhibited = false;
    bool m_busy = false;
    bool m_previewActive = false;
    int m_currentTemperature = 6500;
    int m_targetTemperature = 6500;
    int m_strength = 36;
    int m_mode = 0;
    bool m_hasOwnedCookie = false;
    quint32 m_ownedCookie = 0;
};
