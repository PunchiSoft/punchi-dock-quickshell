// SPDX-License-Identifier: GPL-3.0-or-later
#include "keyboardbrightnesscontrol.h"
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QtGlobal>

namespace {
const QString kService = QStringLiteral("org.kde.Solid.PowerManagement");
const QString kPath = QStringLiteral("/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl");
const QString kInterface = QStringLiteral("org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl");
}

KeyboardBrightnessControl::KeyboardBrightnessControl(QObject *parent)
    : QObject(parent)
    , m_bus(QDBusConnection::sessionBus())
{
}

int KeyboardBrightnessControl::percent() const
{
    if (!m_available || m_maxBrightness <= 0)
        return 0;
    return qBound(0, qRound(static_cast<double>(m_brightness) * 100.0 / m_maxBrightness), 100);
}

void KeyboardBrightnessControl::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring)
        return;
    m_monitoring = monitoring;
    emit monitoringChanged();
    if (m_monitoring) {
        if (!m_watcher) {
            m_watcher = new QDBusServiceWatcher(kService, m_bus,
                QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
                this);
            connect(m_watcher, &QDBusServiceWatcher::serviceRegistered, this, &KeyboardBrightnessControl::refresh);
            connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this]() {
                m_available = false;
                m_brightness = 0;
                m_maxBrightness = 0;
                emit stateChanged();
            });
        }
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessChanged"),
            this, SLOT(onBrightnessChanged(int)));
        m_bus.connect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessMaxChanged"),
            this, SLOT(onMaxBrightnessChanged(int)));
        refresh();
    } else {
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessChanged"),
            this, SLOT(onBrightnessChanged(int)));
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessMaxChanged"),
            this, SLOT(onMaxBrightnessChanged(int)));
    }
}

void KeyboardBrightnessControl::refresh()
{
    if (!m_monitoring)
        return;
    QDBusReply<int> maxReply = m_bus.call(
        QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessMax")));
    if (!maxReply.isValid() || maxReply.value() <= 0) {
        m_available = false;
        m_maxBrightness = 0;
        m_brightness = 0;
        emit stateChanged();
        return;
    }
    QDBusReply<int> curReply = m_bus.call(
        QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("keyboardBrightness")));
    m_maxBrightness = maxReply.value();
    m_brightness = curReply.isValid() ? qBound(0, curReply.value(), m_maxBrightness) : 0;
    m_available = true;
    emit stateChanged();
}

void KeyboardBrightnessControl::onBrightnessChanged(int value)
{
    m_brightness = qBound(0, value, m_maxBrightness);
    emit stateChanged();
}

void KeyboardBrightnessControl::onMaxBrightnessChanged(int value)
{
    m_maxBrightness = qMax(0, value);
    m_available = m_maxBrightness > 0;
    m_brightness = qBound(0, m_brightness, m_maxBrightness);
    emit stateChanged();
}

bool KeyboardBrightnessControl::setPercent(int percent)
{
    if (!m_available || m_maxBrightness <= 0)
        return false;
    const int clamped = qBound(0, percent, 100);
    const int target = qRound(static_cast<double>(clamped) * m_maxBrightness / 100.0);
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("setKeyboardBrightness"));
    call << target;
    QDBusMessage reply = m_bus.call(call);
    if (reply.type() == QDBusMessage::ErrorMessage)
        return false;
    m_brightness = target;
    emit stateChanged();
    return true;
}
