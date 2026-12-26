// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;

// PowerDevil keyboard backlight boundary via org.kde.Solid.PowerManagement.
class KeyboardBrightnessControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(int brightness READ brightness NOTIFY stateChanged)
    Q_PROPERTY(int maxBrightness READ maxBrightness NOTIFY stateChanged)
    Q_PROPERTY(int percent READ percent NOTIFY stateChanged)

public:
    explicit KeyboardBrightnessControl(QObject *parent = nullptr);

    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool monitoring);
    bool available() const { return m_available; }
    int brightness() const { return m_brightness; }
    int maxBrightness() const { return m_maxBrightness; }
    int percent() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setPercent(int percent);

signals:
    void monitoringChanged();
    void stateChanged();

private slots:
    void onBrightnessChanged(int value);
    void onMaxBrightnessChanged(int value);

private:
    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    quint64 m_refreshGeneration = 0;
    bool m_monitoring = false;
    bool m_available = false;
    int m_brightness = 0;
    int m_maxBrightness = 0;
};
