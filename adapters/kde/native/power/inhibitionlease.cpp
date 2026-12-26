// SPDX-License-Identifier: GPL-3.0-or-later
#include "inhibitionlease.h"
#include "energyparser.h"

#include <QCoreApplication>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QGuiApplication>

#include <memory>

namespace {
const QString kFdoInhibitService = QStringLiteral("org.freedesktop.PowerManagement.Inhibit");
const QString kFdoInhibitPath = QStringLiteral("/org/freedesktop/PowerManagement/Inhibit");
const QString kFdoInhibitInterface = QStringLiteral("org.freedesktop.PowerManagement.Inhibit");

const QString kScreenSaverService = QStringLiteral("org.freedesktop.ScreenSaver");
const QString kScreenSaverPath = QStringLiteral("/ScreenSaver");
const QString kScreenSaverInterface = QStringLiteral("org.freedesktop.ScreenSaver");

constexpr int kInhibitTimeoutMs = 3000;
constexpr int kTeardownTimeoutMs = 500;
constexpr int kMaxReasonLength = 240;

QString callerApplicationId()
{
    const QString desktop = QGuiApplication::desktopFileName().trimmed();
    if (!desktop.isEmpty()) return desktop;
    const QString appName = QCoreApplication::applicationName().trimmed();
    if (!appName.isEmpty()) return appName;
    return QStringLiteral("org.kde.punchi-dock-quickshell");
}

QString boundedReason(const QString &reason)
{
    const QString trimmed = reason.trimmed();
    if (trimmed.isEmpty())
        return InhibitionLease::tr("Manual sleep and screen lock inhibition");
    return trimmed.left(kMaxReasonLength);
}
}

InhibitionLease::InhibitionLease(QObject *parent) : QObject(parent) {}

InhibitionLease::~InhibitionLease()
{
    releaseHeldSync();
}

bool InhibitionLease::available() const
{
    return m_monitoring && !m_powerOwner.isEmpty() && !m_screenOwner.isEmpty();
}

bool InhibitionLease::active() const
{
    return m_sleepCookie.has_value() && m_screenCookie.has_value();
}

void InhibitionLease::setMonitoring(bool monitoring)
{
    if (m_monitoring == monitoring) return;
    m_monitoring = monitoring;
    if (monitoring) {
        if (m_powerWatcher == nullptr) {
            m_powerWatcher = new QDBusServiceWatcher(kFdoInhibitService, m_bus,
                QDBusServiceWatcher::WatchForOwnerChange, this);
            connect(m_powerWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
                this, &InhibitionLease::onServiceOwnerChanged);
        }
        if (m_screenWatcher == nullptr) {
            m_screenWatcher = new QDBusServiceWatcher(kScreenSaverService, m_bus,
                QDBusServiceWatcher::WatchForOwnerChange, this);
            connect(m_screenWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
                this, &InhibitionLease::onServiceOwnerChanged);
        }
        m_powerOwner = m_bus.isConnected() && m_bus.interface()
            ? m_bus.interface()->serviceOwner(kFdoInhibitService).value() : QString();
        m_screenOwner = m_bus.isConnected() && m_bus.interface()
            ? m_bus.interface()->serviceOwner(kScreenSaverService).value() : QString();
        emit stateChanged();
    } else {
        ++m_opGeneration;
        m_pending = false;
        releaseHeldSync();
        m_powerOwner.clear();
        m_screenOwner.clear();
        m_lastError = QStringLiteral("disabled");
        emit stateChanged();
    }
}

void InhibitionLease::sendUnInhibit(const QString &service, const QString &path,
    const QString &interface, uint cookie, bool synchronous)
{
    if (!m_bus.isConnected()) return;
    QDBusMessage msg = QDBusMessage::createMethodCall(service, path, interface,
        QStringLiteral("UnInhibit"));
    msg << cookie;
    if (synchronous) {
        m_bus.call(msg, QDBus::Block, kTeardownTimeoutMs);
    } else {
        m_bus.asyncCall(msg, kInhibitTimeoutMs);
    }
}

void InhibitionLease::releaseHeldSync()
{
    if (m_sleepCookie.has_value() && !m_powerOwner.isEmpty()
        && m_powerOwner == m_sleepCookieOwner) {
        sendUnInhibit(kFdoInhibitService, kFdoInhibitPath, kFdoInhibitInterface,
            m_sleepCookie.value(), true);
    }
    if (m_screenCookie.has_value() && !m_screenOwner.isEmpty()
        && m_screenOwner == m_screenCookieOwner) {
        sendUnInhibit(kScreenSaverService, kScreenSaverPath, kScreenSaverInterface,
            m_screenCookie.value(), true);
    }
    m_sleepCookie.reset();
    m_screenCookie.reset();
    m_sleepCookieOwner.clear();
    m_screenCookieOwner.clear();
    m_activeApplicationId.clear();
}

void InhibitionLease::cancelInFlightAndRollback(const QString &error)
{
    ++m_opGeneration;
    m_pending = false;
    m_lastError = error;
    const bool target = m_pendingTarget;
    emit stateChanged();
    emit operationFinished(target, false, error);
}

bool InhibitionLease::setInhibited(bool inhibit, const QString &reason)
{
    if (inhibit) {
        if (active() && !m_pending) {
            m_lastError.clear();
            emit stateChanged();
            emit operationFinished(true, true, QString());
            return true;
        }
        if (m_pending) return false;
        if (!available()) {
            m_lastError = QStringLiteral("unavailable");
            emit stateChanged();
            emit operationFinished(true, false, m_lastError);
            return false;
        }
        const quint64 gen = ++m_opGeneration;
        m_pending = true;
        m_pendingTarget = true;
        m_lastError.clear();
        emit stateChanged();

        struct AcquireState {
            bool sleepDone = false;
            bool screenDone = false;
            bool sleepOk = false;
            bool screenOk = false;
            uint sleepCookie = 0;
            uint screenCookie = 0;
            QString sleepOwner;
            QString screenOwner;
            QString errorName;
        };
        auto st = std::make_shared<AcquireState>();
        st->sleepOwner = m_powerOwner;
        st->screenOwner = m_screenOwner;

        const QString appId = callerApplicationId();
        const QString safeReason = boundedReason(reason);

        auto finalizeAcquire = [this, gen, st, appId]() {
            if (!st->sleepDone || !st->screenDone) return;
            if (!m_monitoring || gen != m_opGeneration) {
                if (st->sleepOk && m_powerOwner == st->sleepOwner) {
                    sendUnInhibit(kFdoInhibitService, kFdoInhibitPath,
                        kFdoInhibitInterface, st->sleepCookie, false);
                }
                if (st->screenOk && m_screenOwner == st->screenOwner) {
                    sendUnInhibit(kScreenSaverService, kScreenSaverPath,
                        kScreenSaverInterface, st->screenCookie, false);
                }
                return;
            }
            if (st->sleepOk && st->screenOk
                && m_powerOwner == st->sleepOwner
                && m_screenOwner == st->screenOwner) {
                m_sleepCookie = st->sleepCookie;
                m_screenCookie = st->screenCookie;
                m_sleepCookieOwner = st->sleepOwner;
                m_screenCookieOwner = st->screenOwner;
                m_activeApplicationId = appId;
                m_pending = false;
                m_lastError.clear();
                emit stateChanged();
                emit operationFinished(true, true, QString());
                return;
            }
            if (st->sleepOk && m_powerOwner == st->sleepOwner) {
                sendUnInhibit(kFdoInhibitService, kFdoInhibitPath,
                    kFdoInhibitInterface, st->sleepCookie, false);
            }
            if (st->screenOk && m_screenOwner == st->screenOwner) {
                sendUnInhibit(kScreenSaverService, kScreenSaverPath,
                    kScreenSaverInterface, st->screenCookie, false);
            }
            m_sleepCookie.reset();
            m_screenCookie.reset();
            m_sleepCookieOwner.clear();
            m_screenCookieOwner.clear();
            m_activeApplicationId.clear();
            m_pending = false;
            m_lastError = st->errorName.isEmpty()
                ? QStringLiteral("unavailable")
                : PunchiEnergy::classifyDbusError(st->errorName);
            emit stateChanged();
            emit operationFinished(true, false, m_lastError);
        };

        auto sendAcquire = [this, &appId, &safeReason, finalizeAcquire](
            const QString &service, const QString &path, const QString &iface,
            bool *doneFlag, bool *okFlag, uint *cookieOut, QString *errorOut) {
            QDBusMessage msg = QDBusMessage::createMethodCall(
                service, path, iface, QStringLiteral("Inhibit"));
            msg << appId << safeReason;
            auto *call = new QDBusPendingCallWatcher(
                m_bus.asyncCall(msg, kInhibitTimeoutMs), this);
            connect(call, &QDBusPendingCallWatcher::finished, this,
                [doneFlag, okFlag, cookieOut, errorOut, finalizeAcquire](
                    QDBusPendingCallWatcher *watcher) {
                    watcher->deleteLater();
                    const QDBusReply<uint> reply = *watcher;
                    *doneFlag = true;
                    if (reply.isValid()) {
                        *okFlag = true;
                        *cookieOut = reply.value();
                    } else if (errorOut->isEmpty()) {
                        *errorOut = watcher->error().name();
                    }
                    finalizeAcquire();
                });
        };

        sendAcquire(kFdoInhibitService, kFdoInhibitPath, kFdoInhibitInterface,
            &st->sleepDone, &st->sleepOk, &st->sleepCookie, &st->errorName);
        sendAcquire(kScreenSaverService, kScreenSaverPath, kScreenSaverInterface,
            &st->screenDone, &st->screenOk, &st->screenCookie, &st->errorName);

        return true;
    }

    // Explicit disable: cancel any in-flight acquire or release owned cookies.
    if (m_pending && m_pendingTarget) {
        ++m_opGeneration;
        m_pending = false;
        m_lastError.clear();
        emit stateChanged();
        emit operationFinished(false, true, QString());
        return true;
    }
    if (m_pending) return false;
    if (!m_sleepCookie.has_value() && !m_screenCookie.has_value()) {
        m_lastError.clear();
        emit stateChanged();
        emit operationFinished(false, true, QString());
        return true;
    }

    const quint64 gen = ++m_opGeneration;
    m_pending = true;
    m_pendingTarget = false;
    m_lastError.clear();
    emit stateChanged();

    struct ReleaseState {
        int remaining = 0;
        QString errorName;
    };
    auto st = std::make_shared<ReleaseState>();

    const bool releaseSleep = m_sleepCookie.has_value()
        && !m_powerOwner.isEmpty() && m_powerOwner == m_sleepCookieOwner;
    const bool releaseScreen = m_screenCookie.has_value()
        && !m_screenOwner.isEmpty() && m_screenOwner == m_screenCookieOwner;

    if (!releaseSleep) {
        m_sleepCookie.reset();
        m_sleepCookieOwner.clear();
    }
    if (!releaseScreen) {
        m_screenCookie.reset();
        m_screenCookieOwner.clear();
    }

    st->remaining = (releaseSleep ? 1 : 0) + (releaseScreen ? 1 : 0);
    if (st->remaining == 0) {
        m_pending = false;
        emit stateChanged();
        emit operationFinished(false, true, QString());
        return true;
    }

    auto finalizeRelease = [this, gen, st]() {
        if (st->remaining > 0) return;
        if (!m_monitoring || gen != m_opGeneration) return;
        m_pending = false;
        const bool ok = !m_sleepCookie.has_value() && !m_screenCookie.has_value();
        if (ok)
            m_activeApplicationId.clear();
        m_lastError = ok ? QString()
            : (st->errorName.isEmpty() ? QStringLiteral("failed")
                : PunchiEnergy::classifyDbusError(st->errorName));
        emit stateChanged();
        emit operationFinished(false, ok, m_lastError);
    };

    auto sendRelease = [this, gen, st, finalizeRelease](
        const QString &service, const QString &path, const QString &iface,
        std::optional<uint> *cookieSlot, QString *ownerSlot) {
        QDBusMessage msg = QDBusMessage::createMethodCall(
            service, path, iface, QStringLiteral("UnInhibit"));
        msg << cookieSlot->value();
        auto *call = new QDBusPendingCallWatcher(
            m_bus.asyncCall(msg, kInhibitTimeoutMs), this);
        connect(call, &QDBusPendingCallWatcher::finished, this,
            [this, gen, st, cookieSlot, ownerSlot, finalizeRelease](
                QDBusPendingCallWatcher *watcher) {
                watcher->deleteLater();
                --st->remaining;
                if (m_monitoring && gen == m_opGeneration) {
                    const QString err = watcher->isError()
                        ? watcher->error().name() : QString();
                    const bool vanished = err.contains(QStringLiteral("ServiceUnknown"))
                        || err.contains(QStringLiteral("NameHasNoOwner"));
                    if (!watcher->isError() || vanished) {
                        cookieSlot->reset();
                        ownerSlot->clear();
                    } else if (st->errorName.isEmpty()) {
                        st->errorName = err;
                    }
                }
                finalizeRelease();
            });
    };

    if (releaseSleep) {
        sendRelease(kFdoInhibitService, kFdoInhibitPath, kFdoInhibitInterface,
            &m_sleepCookie, &m_sleepCookieOwner);
    }
    if (releaseScreen) {
        sendRelease(kScreenSaverService, kScreenSaverPath, kScreenSaverInterface,
            &m_screenCookie, &m_screenCookieOwner);
    }

    return true;
}

void InhibitionLease::onServiceOwnerChanged(const QString &service,
    const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(oldOwner)
    if (!m_monitoring) return;
    bool leaseLost = false;
    if (service == kFdoInhibitService) {
        m_powerOwner = newOwner;
        if (m_sleepCookie.has_value() && newOwner != m_sleepCookieOwner) {
            m_sleepCookie.reset();
            m_sleepCookieOwner.clear();
            if (m_screenCookie.has_value() && !m_screenOwner.isEmpty()
                && m_screenOwner == m_screenCookieOwner) {
                sendUnInhibit(kScreenSaverService, kScreenSaverPath,
                    kScreenSaverInterface, m_screenCookie.value(), false);
            }
            m_screenCookie.reset();
            m_screenCookieOwner.clear();
            leaseLost = true;
        }
    } else if (service == kScreenSaverService) {
        m_screenOwner = newOwner;
        if (m_screenCookie.has_value() && newOwner != m_screenCookieOwner) {
            m_screenCookie.reset();
            m_screenCookieOwner.clear();
            if (m_sleepCookie.has_value() && !m_powerOwner.isEmpty()
                && m_powerOwner == m_sleepCookieOwner) {
                sendUnInhibit(kFdoInhibitService, kFdoInhibitPath,
                    kFdoInhibitInterface, m_sleepCookie.value(), false);
            }
            m_sleepCookie.reset();
            m_sleepCookieOwner.clear();
            leaseLost = true;
        }
    }

    if (m_pending && (newOwner.isEmpty() || leaseLost)) {
        cancelInFlightAndRollback(QStringLiteral("unavailable"));
        return;
    }
    if (leaseLost) {
        m_lastError = QStringLiteral("unavailable");
    }
    emit stateChanged();
}
