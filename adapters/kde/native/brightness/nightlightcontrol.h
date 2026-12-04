// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// Read-only and pause/resume boundary for KWin Night Light via D-Bus.
class NightLightControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool enabled READ enabled NOTIFY stateChanged)
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    Q_PROPERTY(bool inhibited READ inhibited NOTIFY stateChanged)
    Q_PROPERTY(int currentTemperature READ currentTemperature NOTIFY stateChanged)
    Q_PROPERTY(int targetTemperature READ targetTemperature NOTIFY stateChanged)

public:
    explicit NightLightControl(QObject *parent = nullptr);
    ~NightLightControl() override;

    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool monitoring);
    bool available() const { return m_available; }
    bool enabled() const { return m_enabled; }
    bool running() const { return m_running; }
    bool inhibited() const { return m_inhibited; }
    int currentTemperature() const { return m_currentTemperature; }
    int targetTemperature() const { return m_targetTemperature; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setInhibited(bool inhibit);

signals:
    void monitoringChanged();
    void stateChanged();

private slots:
    void onPropertiesChanged(const QString &interfaceName,
        const QVariantMap &changed, const QStringList &invalidated);

private:
    void releaseOwnedCookie();

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    bool m_monitoring = false;
    bool m_available = false;
    bool m_enabled = false;
    bool m_running = false;
    bool m_inhibited = false;
    int m_currentTemperature = 6500;
    int m_targetTemperature = 6500;
    bool m_hasOwnedCookie = false;
    quint32 m_ownedCookie = 0;
};
