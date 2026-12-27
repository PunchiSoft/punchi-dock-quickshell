// SPDX-License-Identifier: GPL-3.0-or-later
#include "keyboardbrightnesscontrol.h"
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QtGlobal>

namespace {
const QString kService = QStringLiteral("org.kde.Solid.PowerManagement");
const QString kPath = QStringLiteral("/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl");
const QString kInterface = QStringLiteral("org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl");
constexpr int kDbusTimeoutMs = 1500;

QDBusMessage makeCall(const QString &method)
{
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, method);
    call.setAutoStartService(false);
    return call;
}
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
                ++m_refreshGeneration;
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
        // Never auto-activate PowerDevil when it is not running.
        if (m_bus.isConnected() && m_bus.interface()
                && m_bus.interface()->isServiceRegistered(kService)) {
            refresh();
        }
    } else {
        ++m_refreshGeneration;
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessChanged"),
            this, SLOT(onBrightnessChanged(int)));
        m_bus.disconnect(kService, kPath, kInterface, QStringLiteral("keyboardBrightnessMaxChanged"),
            this, SLOT(onMaxBrightnessChanged(int)));
    }
}

void KeyboardBrightnessControl::refresh()
{
    if (!m_monitoring || !m_bus.isConnected())
        return;
    const quint64 generation = ++m_refreshGeneration;
    QDBusMessage maxCall = makeCall(QStringLiteral("keyboardBrightnessMax"));
    auto *maxWatcher = new QDBusPendingCallWatcher(
        m_bus.asyncCall(maxCall, kDbusTimeoutMs), this);
    connect(maxWatcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *finished) {
            finished->deleteLater();
            if (generation != m_refreshGeneration || !m_monitoring)
                return;
            QDBusPendingReply<int> maxReply = *finished;
            if (!maxReply.isValid() || maxReply.value() <= 0) {
                m_available = false;
                m_maxBrightness = 0;
                m_brightness = 0;
                emit stateChanged();
                return;
            }
            const int maxValue = maxReply.value();
            QDBusMessage curCall = makeCall(QStringLiteral("keyboardBrightness"));
            auto *curWatcher = new QDBusPendingCallWatcher(
                m_bus.asyncCall(curCall, kDbusTimeoutMs), this);
            connect(curWatcher, &QDBusPendingCallWatcher::finished, this,
                [this, generation, maxValue](QDBusPendingCallWatcher *curFinished) {
                    curFinished->deleteLater();
                    if (generation != m_refreshGeneration || !m_monitoring)
                        return;
                    QDBusPendingReply<int> curReply = *curFinished;
                    m_maxBrightness = maxValue;
                    m_brightness = curReply.isValid()
                        ? qBound(0, curReply.value(), m_maxBrightness) : 0;
                    m_available = true;
                    emit stateChanged();
                });
        });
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
    if (!m_available || m_maxBrightness <= 0 || !m_bus.isConnected())
        return false;
    const int clamped = qBound(0, percent, 100);
    const int target = qRound(static_cast<double>(clamped) * m_maxBrightness / 100.0);
    QDBusMessage call = makeCall(QStringLiteral("setKeyboardBrightness"));
    call << target;
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(call, kDbusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, target](QDBusPendingCallWatcher *finished) {
            finished->deleteLater();
            if (!m_monitoring || !m_available)
                return;
            if (finished->reply().type() == QDBusMessage::ErrorMessage)
                return;
            m_brightness = qBound(0, target, m_maxBrightness);
            emit stateChanged();
        });
    return true;
}
