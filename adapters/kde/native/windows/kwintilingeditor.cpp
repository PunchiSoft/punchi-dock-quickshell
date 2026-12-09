// SPDX-License-Identifier: GPL-3.0-or-later
#include "kwintilingeditor.h"

#include <KGlobalShortcutInfo>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QVariant>

namespace {
const QString kGlobalAccelService = QStringLiteral("org.kde.kglobalaccel");
const QString kKWinService = QStringLiteral("org.kde.KWin");
const QString kComponentPath = QStringLiteral("/component/kwin");
const QString kComponentInterface = QStringLiteral("org.kde.kglobalaccel.Component");
// The stable KGlobalAccel action name for KWin's tiling editor (the key recorded
// in [kwin] of kglobalshortcutsrc). It is not translated user-facing text.
const QString kActionName = QStringLiteral("Edit Tiles");
constexpr int kProbeTimeoutMs = 2000;
constexpr int kInvokeTimeoutMs = 3000;
} // namespace

KWinTilingEditor::KWinTilingEditor(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<QKeySequence>();
    qDBusRegisterMetaType<QList<QKeySequence>>();
    // A late KGlobalAccel or KWin start must enable the button without a shell
    // restart. WatchForOwnerChange reports both appearance and disappearance.
    m_watcher = new QDBusServiceWatcher(kGlobalAccelService, m_bus,
        QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
        [this](const QString &, const QString &, const QString &) {
            refreshAvailability();
        });
    auto *kwinWatcher = new QDBusServiceWatcher(kKWinService, m_bus,
        QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(kwinWatcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
        [this](const QString &, const QString &, const QString &) {
            refreshAvailability();
        });
    refreshAvailability();
}

bool KWinTilingEditor::open()
{
    if (!m_available || !m_bus.isConnected()) return false;
    QDBusMessage invoke = QDBusMessage::createMethodCall(kGlobalAccelService, kComponentPath,
        kComponentInterface, QStringLiteral("invokeShortcut"));
    invoke << kActionName;
    auto *watcher = new QDBusPendingCallWatcher(
        m_bus.asyncCall(invoke, kInvokeTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (call->isError())
                qWarning() << "Punchi Dock Quickshell could not open the native KWin tiling editor:"
                           << call->error().message();
        });
    return true;
}

void KWinTilingEditor::refresh()
{
    refreshAvailability();
}

void KWinTilingEditor::setAvailability(bool available, bool known)
{
    if (!available) setShortcutText({});
    if (m_available == available && m_availabilityKnown == known) return;
    m_available = available;
    m_availabilityKnown = known;
    emit availableChanged();
}

void KWinTilingEditor::setShortcutText(const QString &shortcutText)
{
    if (m_shortcutText == shortcutText) return;
    m_shortcutText = shortcutText;
    emit shortcutTextChanged();
}

void KWinTilingEditor::refreshShortcut(quint64 generation)
{
    auto request = QDBusMessage::createMethodCall(kGlobalAccelService,
        QStringLiteral("/kglobalaccel"), QStringLiteral("org.kde.KGlobalAccel"),
        QStringLiteral("shortcutKeys"));
    request.setAutoStartService(false);
    request << QStringList{QStringLiteral("kwin"), kActionName, QString(), QString()};
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(request, kProbeTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *call) {
            const QDBusPendingReply<QList<QKeySequence>> reply = *call;
            call->deleteLater();
            if (generation != m_probeGeneration) return;
            if (!reply.isError()) {
                const auto shortcuts = reply.value();
                for (const auto &shortcut : shortcuts) {
                    if (!shortcut.isEmpty()) {
                        setShortcutText(shortcut.toString(QKeySequence::NativeText));
                        return;
                    }
                }
            }
            setShortcutText({});
        });
}

void KWinTilingEditor::refreshAvailability()
{
    // Only the newest probe may publish a result; an owner change during a
    // pending probe supersedes it.
    const quint64 generation = ++m_probeGeneration;
    if (!m_bus.isConnected()) {
        setAvailability(false, true);
        return;
    }
    QDBusMessage hasOwner = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"),
        QStringLiteral("/org/freedesktop/DBus"), QStringLiteral("org.freedesktop.DBus"),
        QStringLiteral("NameHasOwner"));
    hasOwner << kGlobalAccelService;
    auto *ownerCall = new QDBusPendingCallWatcher(
        m_bus.asyncCall(hasOwner, kProbeTimeoutMs), this);
    connect(ownerCall, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if (generation != m_probeGeneration) return;
            if (call->isError() || call->reply().arguments().size() != 1
                || call->reply().arguments().first().metaType().id() != QMetaType::Bool) {
                setAvailability(false, true);
                return;
            }
            if (!call->reply().arguments().first().toBool()) {
                setAvailability(false, true);
                return;
            }
            QDBusMessage names = QDBusMessage::createMethodCall(kGlobalAccelService,
                kComponentPath, kComponentInterface, QStringLiteral("shortcutNames"));
            auto *namesCall = new QDBusPendingCallWatcher(
                m_bus.asyncCall(names, kProbeTimeoutMs), this);
            connect(namesCall, &QDBusPendingCallWatcher::finished, this,
                [this, generation](QDBusPendingCallWatcher *namesWatcher) {
                    namesWatcher->deleteLater();
                    if (generation != m_probeGeneration) return;
                    if (namesWatcher->isError() || namesWatcher->reply().arguments().size() != 1) {
                        setAvailability(false, true);
                        return;
                    }
                    const QVariant advertised = namesWatcher->reply().arguments().first();
                    if (advertised.metaType().id() != QMetaType::QStringList) {
                        setAvailability(false, true);
                        return;
                    }
                    const bool available = advertised.toStringList().contains(kActionName);
                    setAvailability(available, true);
                    if (available) refreshShortcut(generation);
                });
        });
}
