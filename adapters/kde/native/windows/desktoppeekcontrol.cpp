// SPDX-License-Identifier: GPL-3.0-or-later
#include "desktoppeekcontrol.h"

#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QTimer>

namespace {
const QString service = QStringLiteral("org.kde.KWin");
const QString path = QStringLiteral("/KWin");
constexpr int timeoutMs = 1500;
}

DesktopPeekControl::DesktopPeekControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent), m_bus(bus)
{
    m_bus.connect(service, path, service, QStringLiteral("showingDesktopChanged"),
                  this, SLOT(observe(bool)));
    auto *watcher = new QDBusServiceWatcher(service, m_bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
            [this](const QString &, const QString &, const QString &owner) {
        ++m_revision;
        update(false, false, false);
        if (!owner.isEmpty())
            readState();
    });
    readState();
}

void DesktopPeekControl::update(bool available, bool showing, bool pending)
{
    if (available == m_available && showing == m_showingDesktop && pending == m_pending)
        return;
    m_available = available;
    m_showingDesktop = showing;
    m_pending = pending;
    emit stateChanged();
}

void DesktopPeekControl::observe(bool showing)
{
    ++m_revision;
    update(true, showing, false);
}

void DesktopPeekControl::readState()
{
    const quint64 revision = ++m_revision;
    auto message = QDBusMessage::createMethodCall(service, path,
        QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    message << service << QStringLiteral("showingDesktop");
    auto *call = new QDBusPendingCallWatcher(m_bus.asyncCall(message, timeoutMs), this);
    connect(call, &QDBusPendingCallWatcher::finished, this, [this, call, revision]() {
        call->deleteLater();
        if (revision != m_revision)
            return;
        const QDBusPendingReply<QDBusVariant> reply = *call;
        const QVariant state = reply.isError() ? QVariant() : reply.value().variant();
        update(state.typeId() == QMetaType::Bool, state.toBool(), false);
    });
}

bool DesktopPeekControl::toggle()
{
    if (!m_available || m_pending)
        return false;
    auto message = QDBusMessage::createMethodCall(service, path, service, QStringLiteral("showDesktop"));
    message << !m_showingDesktop;
    if (!m_bus.send(message))
        return false;
    const quint64 revision = ++m_revision;
    update(true, m_showingDesktop, true);
    QTimer::singleShot(timeoutMs, this, [this, revision]() {
        if (m_revision == revision)
            readState();
    });
    return true;
}
