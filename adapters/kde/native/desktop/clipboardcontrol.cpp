// SPDX-License-Identifier: GPL-3.0-or-later
#include "clipboardcontrol.h"
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>

namespace {
const QString service = QStringLiteral("org.kde.klipper");
const QString path = QStringLiteral("/klipper");
const QString interface = QStringLiteral("org.kde.klipper.klipper");
}

ClipboardControl::ClipboardControl(QObject *parent) : QObject(parent)
{
    auto *watcher = new QDBusServiceWatcher(service, m_bus,
        QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
        [this](const QString &, const QString &, const QString &) { refresh(); });
}

void ClipboardControl::setActive(bool active)
{
    if (m_active == active) return;
    m_active = active;
    refresh();
}

void ClipboardControl::refresh()
{
    const auto generation = ++m_generation;
    m_available = false;
    m_lastError.clear();
    emit stateChanged();
    if (!m_active) return;
    auto message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"),
        QStringLiteral("/org/freedesktop/DBus"), QStringLiteral("org.freedesktop.DBus"),
        QStringLiteral("NameHasOwner"));
    message << service;
    auto *call = new QDBusPendingCallWatcher(m_bus.asyncCall(message, 2000), this);
    connect(call, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<bool> result = *reply;
            reply->deleteLater();
            if (generation != m_generation || !m_active) return;
            m_available = !result.isError() && result.value();
            m_lastError = result.isError() ? result.error().name() : QString();
            emit stateChanged();
        });
}

bool ClipboardControl::open()
{
    if (!m_active || !m_available || m_pending) return false;
    auto message = QDBusMessage::createMethodCall(service, path, interface,
        QStringLiteral("showKlipperPopupMenu"));
    message.setAutoStartService(false);
    m_pending = true;
    const auto generation = m_generation;
    auto *call = new QDBusPendingCallWatcher(m_bus.asyncCall(message, 2000), this);
    connect(call, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *reply) {
            const QDBusPendingReply<> result = *reply;
            reply->deleteLater();
            m_pending = false;
            if (generation != m_generation || !m_active) return;
            m_lastError = result.isError() ? result.error().name() : QString();
            if (result.isError()) m_available = false;
            emit stateChanged();
        });
    return true;
}
