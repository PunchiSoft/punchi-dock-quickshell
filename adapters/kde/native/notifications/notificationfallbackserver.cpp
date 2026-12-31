// SPDX-License-Identifier: GPL-3.0-or-later
#include "notificationfallbackserver.h"

#include <QDateTime>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QFileInfo>
#include <QPointer>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <QWindow>
#include <KService>
#include <KWaylandExtras>
#include <KWindowSystem>
#include <algorithm>
#include <limits>
#include <memory>

namespace {
const QString kService = QStringLiteral("org.freedesktop.Notifications");
const QString kPath = QStringLiteral("/org/freedesktop/Notifications");
const QString kInterface = QStringLiteral("org.freedesktop.Notifications");
const QString kProperties = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kDbusService = QStringLiteral("org.freedesktop.DBus");
const QString kDbusPath = QStringLiteral("/org/freedesktop/DBus");
const QString kDbusInterface = QStringLiteral("org.freedesktop.DBus");
const QString kScreenSaverService = QStringLiteral("org.freedesktop.ScreenSaver");
const QString kScreenSaverPath = QStringLiteral("/ScreenSaver");
const QString kScreenSaverInterface = QStringLiteral("org.freedesktop.ScreenSaver");

// DBus request/reply flags per freedesktop D-Bus specification.
constexpr quint32 kNameFlagAllowReplacement = 0x1u;
constexpr quint32 kNameFlagDoNotQueue = 0x4u;
constexpr quint32 kRequestNameReplyPrimaryOwner = 1u;

// CloseNotification reasons per Desktop Notifications spec.
constexpr uint kCloseExpired = 1u;
constexpr uint kCloseDismissedByUser = 2u;
constexpr uint kCloseByCall = 3u;

// Engineering bounds from notification-fallback-plan.md.
constexpr int kMaxVisiblePopups = 3;
constexpr int kMaxLiveItems = 32;
constexpr int kMaxLiveBytes = 256 * 1024;
constexpr int kMaxHistoryItems = 50;
constexpr int kMaxHistoryBytes = 512 * 1024;
constexpr int kMaxAppNameChars = 128;
constexpr int kMaxIconChars = 256;
constexpr int kMaxDesktopEntryChars = 128;
constexpr int kMaxSummaryChars = 256;
constexpr int kMaxBodyChars = 4096;
constexpr int kMaxActions = 16;
constexpr int kMaxActionChars = 128;
constexpr int kDefaultTimeoutMs = 5000;
constexpr int kMinTimeoutMs = 1000;
constexpr int kMaxTimeoutMs = 60000;
constexpr int kHoverResumeGraceMs = 1500;
constexpr int kMaxTimerMs = 600000;
constexpr int kActivationTokenTimeoutMs = 250;
constexpr qint64 kMaxIconFileBytes = 256 * 1024;

QStringList allowedIconRoots()
{
    QStringList roots{
        QStringLiteral("/usr/share/icons/"),
        QStringLiteral("/usr/share/pixmaps/")
    };
    const QStringList dataDirs = QStandardPaths::standardLocations(
        QStandardPaths::GenericDataLocation);
    for (const QString &dir : dataDirs) {
        if (dir.isEmpty()) continue;
        QString iconDir = QFileInfo(dir + QStringLiteral("/icons")).canonicalFilePath();
        if (!iconDir.isEmpty()) {
            if (!iconDir.endsWith(QLatin1Char('/'))) iconDir.append(QLatin1Char('/'));
            if (!roots.contains(iconDir)) roots.append(iconDir);
        }
    }
    return roots;
}

bool hasAllowedImageExtension(const QString &path)
{
    const QString lower = path.toLower();
    return lower.endsWith(QLatin1String(".svg"))
        || lower.endsWith(QLatin1String(".png"))
        || lower.endsWith(QLatin1String(".xpm"))
        || lower.endsWith(QLatin1String(".ico"));
}
}

NotificationServerAdaptor::NotificationServerAdaptor(NotificationFallbackServer *parent)
    : QDBusAbstractAdaptor(parent), m_server(parent)
{
}

bool NotificationServerAdaptor::inhibited() const
{
    return m_server->inhibited();
}

QStringList NotificationServerAdaptor::GetCapabilities()
{
    return m_server->handleGetCapabilities();
}

QString NotificationServerAdaptor::GetServerInformation(
    QString &vendor, QString &version, QString &specVersion)
{
    return m_server->handleGetServerInformation(vendor, version, specVersion);
}

uint NotificationServerAdaptor::Notify(const QString &appName, uint replacesId,
    const QString &appIcon, const QString &summary, const QString &body,
    const QStringList &actions, const QVariantMap &hints, int expireTimeout)
{
    return m_server->handleNotify(appName, replacesId, appIcon, summary, body,
        actions, hints, expireTimeout);
}

void NotificationServerAdaptor::CloseNotification(uint id)
{
    m_server->handleCloseNotification(id);
}

uint NotificationServerAdaptor::Inhibit(const QString &desktopEntry,
    const QString &reason, const QVariantMap &hints)
{
    return m_server->handleInhibit(desktopEntry, reason, hints);
}

void NotificationServerAdaptor::UnInhibit(uint cookie)
{
    m_server->handleUnInhibit(cookie);
}

NotificationFallbackServer::NotificationFallbackServer(QObject *parent)
    : QObject(parent), m_adaptor(new NotificationServerAdaptor(this))
{
    m_expiryTimer.setSingleShot(true);
    connect(&m_expiryTimer, &QTimer::timeout, this,
        &NotificationFallbackServer::onExpiryTimeout);
}

NotificationFallbackServer::~NotificationFallbackServer()
{
    unsubscribeScreenSaver();
    releaseInternal(m_owning);
}

bool NotificationFallbackServer::inhibited() const
{
    return m_manualDndActive || !m_inhibitors.isEmpty();
}

int NotificationFallbackServer::unreadCount() const
{
    if (!m_owning || !m_historyEnabled || m_screenLocked) return 0;
    return m_unreadCount;
}

QVariantList NotificationFallbackServer::activePopups() const
{
    QVariantList result;
    if (!m_owning || m_screenLocked || inhibited()) return result;
    const int count = std::min(static_cast<int>(m_live.size()), kMaxVisiblePopups);
    // Show the newest visible items first so fresh messages are always seen.
    for (int i = m_live.size() - 1; i >= 0 && result.size() < count; --i) {
        const auto &item = m_live.at(i);
        if (item.popupExpired) continue;
        QVariantList actions;
        for (const auto &action : item.actions) {
            actions.append(QVariantMap{
                {QStringLiteral("key"), action.key},
                {QStringLiteral("label"), action.label}
            });
        }
        result.append(QVariantMap{
            {QStringLiteral("id"), item.id},
            {QStringLiteral("appName"), item.appName},
            {QStringLiteral("appIcon"), item.appIcon},
            {QStringLiteral("appIconIsFile"), item.appIconIsFile},
            {QStringLiteral("desktopEntry"), item.desktopEntry},
            {QStringLiteral("hasDefaultAction"), item.hasDefaultAction},
            {QStringLiteral("defaultActionLabel"), item.defaultActionLabel},
            {QStringLiteral("hasConfigureAction"), item.hasConfigureAction},
            {QStringLiteral("configureActionLabel"), item.configureActionLabel},
            {QStringLiteral("canActivate"), item.hasDefaultAction || !item.desktopEntry.isEmpty()},
            {QStringLiteral("resident"), item.resident},
            {QStringLiteral("summary"), item.summary},
            {QStringLiteral("body"), item.body},
            {QStringLiteral("urgency"), item.urgency},
            {QStringLiteral("actions"), actions},
            {QStringLiteral("createdMs"), item.createdMs},
            {QStringLiteral("updatedMs"), item.updatedMs},
            {QStringLiteral("timeoutTotalMs"), item.timeoutTotalMs},
            {QStringLiteral("expiresAtMs"), item.expiresAtMs},
            {QStringLiteral("hoverPaused"), m_hoveredIds.contains(item.id)},
            {QStringLiteral("pausedRemainingMs"), m_pausedRemainingMs.value(item.id, 0)}
        });
    }
    return result;
}

QVariantList NotificationFallbackServer::history() const
{
    QVariantList result;
    if (!m_owning || !m_historyEnabled || m_screenLocked) return result;
    for (int i = m_history.size() - 1; i >= 0; --i) {
        const auto &item = m_history.at(i);
        const bool isLive = hasLiveId(item.id);
        result.append(QVariantMap{
            {QStringLiteral("id"), item.id},
            {QStringLiteral("appName"), item.appName},
            {QStringLiteral("appIcon"), item.appIcon},
            {QStringLiteral("appIconIsFile"), item.appIconIsFile},
            {QStringLiteral("desktopEntry"), item.desktopEntry},
            {QStringLiteral("hasDefaultAction"), item.hasDefaultAction},
            {QStringLiteral("isLive"), isLive},
            {QStringLiteral("canActivate"), (isLive && item.hasDefaultAction) || !item.desktopEntry.isEmpty()},
            {QStringLiteral("summary"), item.summary},
            {QStringLiteral("body"), item.body},
            {QStringLiteral("urgency"), item.urgency},
            {QStringLiteral("createdMs"), item.createdMs}
        });
    }
    return result;
}

// Audio notices also need lock state, without acquiring Notifications.
void NotificationFallbackServer::setWatchLock(bool watch)
{
    if (m_watchLock == watch) return;
    m_watchLock = watch;
    if (!m_enabled) {
        if (watch) {
            ensureWatchers();
            subscribeScreenSaver();
            queryScreenSaverState();
        } else {
            unsubscribeScreenSaver();
            setScreenLocked(true);
        }
    }
    emit watchLockChanged();
}

void NotificationFallbackServer::setEnabled(bool enabled)
{
    if (m_enabled == enabled) return;
    m_enabled = enabled;
    emit enabledChanged();
    if (enabled) {
        ensureWatchers();
        subscribeScreenSaver();
        queryScreenSaverState();
        maybeAcquire();
    } else {
        if (!m_watchLock) {
            unsubscribeScreenSaver();
            setScreenLocked(true);
        }
        releaseInternal(m_owning);
        m_attemptedThisEpisode = false;
    }
}

void NotificationFallbackServer::setHistoryEnabled(bool enabled)
{
    if (m_historyEnabled == enabled) return;
    m_historyEnabled = enabled;
    emit historyEnabledChanged();
    if (!enabled) clearHistoryInternal();
}

void NotificationFallbackServer::setOwnerState(const QString &state)
{
    if (m_ownerState == state) return;
    m_ownerState = state;
    emit ownerStateChanged();
    if (state != QStringLiteral("absent") && !m_owning && !m_requestInFlight)
        m_attemptedThisEpisode = false;
    maybeAcquire();
}

void NotificationFallbackServer::setAbsenceSettled(bool settled)
{
    if (m_absenceSettled == settled) return;
    m_absenceSettled = settled;
    emit absenceSettledChanged();
    maybeAcquire();
}

void NotificationFallbackServer::setManualDndActive(bool active)
{
    if (m_manualDndActive == active) return;
    const bool prevInhibited = inhibited();
    m_manualDndActive = active;
    emit manualDndActiveChanged();
    emitInhibitedIfChanged(prevInhibited);
    emit liveChanged();
}

void NotificationFallbackServer::release()
{
    releaseInternal(m_owning);
}

void NotificationFallbackServer::ensureWatchers()
{
    if (m_ownerWatcher == nullptr) {
        m_ownerWatcher = new QDBusServiceWatcher(kService, m_bus,
            QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_ownerWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &NotificationFallbackServer::onServiceOwnerChanged);
    }
    if (m_inhibitorWatcher == nullptr) {
        m_inhibitorWatcher = new QDBusServiceWatcher(this);
        m_inhibitorWatcher->setConnection(m_bus);
        m_inhibitorWatcher->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
        connect(m_inhibitorWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &NotificationFallbackServer::onInhibitorOwnerChanged);
    }
    if (m_screenSaverWatcher == nullptr) {
        m_screenSaverWatcher = new QDBusServiceWatcher(kScreenSaverService, m_bus,
            QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_screenSaverWatcher, &QDBusServiceWatcher::serviceOwnerChanged,
            this, &NotificationFallbackServer::onScreenSaverOwnerChanged);
    }
}

void NotificationFallbackServer::maybeAcquire()
{
    if (!m_enabled || m_owning || m_requestInFlight || m_attemptedThisEpisode)
        return;
    if (m_ownerState != QStringLiteral("absent") || !m_absenceSettled)
        return;
    if (!m_bus.isConnected()) {
        setLastError(QStringLiteral("bus-unavailable"));
        return;
    }

    // Prepare the D-Bus object before requesting the well-known name.
    if (!m_objectRegistered) {
        m_objectRegistered = m_bus.registerObject(kPath, this,
            QDBusConnection::ExportAdaptors);
        if (!m_objectRegistered) {
            m_attemptedThisEpisode = true;
            setLastError(QStringLiteral("object-registration-failed"));
            return;
        }
    }

    const quint64 generation = ++m_ownershipGeneration;
    m_attemptedThisEpisode = true;
    m_requestInFlight = true;
    m_foreignOwnerDuringRequest = false;
    ++m_attemptCount;
    emit attemptCountChanged();

    QDBusMessage msg = QDBusMessage::createMethodCall(kDbusService, kDbusPath,
        kDbusInterface, QStringLiteral("RequestName"));
    msg << kService << static_cast<quint32>(kNameFlagAllowReplacement | kNameFlagDoNotQueue);
    msg.setAutoStartService(false);

    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, generation](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            // Do not compare against m_ownerState here: our own RequestName
            // broadcasts NameOwnerChanged with our unique name before or right
            // as this reply arrives. m_foreignOwnerDuringRequest tracks real
            // competing owners using the unique D-Bus name.
            const bool stale = !m_enabled || generation != m_ownershipGeneration
                || m_foreignOwnerDuringRequest;
            if (generation == m_ownershipGeneration) m_requestInFlight = false;
            if (call->isError() || call->reply().arguments().isEmpty()) {
                if (!stale) {
                    unregisterObject();
                    setLastError(QStringLiteral("request-failed"));
                }
                return;
            }
            const quint32 replyCode = call->reply().arguments().first().toUInt();
            if (replyCode == kRequestNameReplyPrimaryOwner) {
                if (stale) {
                    // Relinquish only our own late primary registration.
                    QDBusMessage releaseMsg = QDBusMessage::createMethodCall(
                        kDbusService, kDbusPath, kDbusInterface, QStringLiteral("ReleaseName"));
                    releaseMsg << kService;
                    releaseMsg.setAutoStartService(false);
                    m_bus.asyncCall(releaseMsg, 2000);
                    if (!m_owning) unregisterObject();
                    return;
                }
                m_owning = true;
                m_lastInhibited = inhibited();
                setLastError(QString());
                emit owningChanged();
                emit liveChanged();
                emit historyChanged();
                emit unreadCountChanged();
                return;
            }
            if (!stale) {
                unregisterObject();
                setLastError(QStringLiteral("name-unavailable"));
            }
        });
}

void NotificationFallbackServer::releaseInternal(bool sendReleaseName)
{
    ++m_ownershipGeneration;
    m_requestInFlight = false;
    const bool wasOwning = m_owning;
    m_owning = false;
    clearRuntimeData();
    unregisterObject();
    if (sendReleaseName && wasOwning && m_bus.isConnected()) {
        QDBusMessage releaseMsg = QDBusMessage::createMethodCall(
            kDbusService, kDbusPath, kDbusInterface, QStringLiteral("ReleaseName"));
        releaseMsg << kService;
        releaseMsg.setAutoStartService(false);
        m_bus.asyncCall(releaseMsg, 2000);
    }
    if (wasOwning) emit owningChanged();
}

void NotificationFallbackServer::unregisterObject()
{
    if (!m_objectRegistered) return;
    m_bus.unregisterObject(kPath);
    m_objectRegistered = false;
}

void NotificationFallbackServer::clearRuntimeData()
{
    m_expiryTimer.stop();
    const bool hadLive = !m_live.isEmpty();
    m_live.clear();
    m_liveBytes = 0;
    m_pendingActionIds.clear();
    m_hoveredIds.clear();
    m_pausedRemainingMs.clear();
    clearHistoryInternal();
    dropAllInhibitors();
    if (hadLive) emit liveChanged();
}

void NotificationFallbackServer::clearHistoryInternal()
{
    const bool hadHistory = !m_history.isEmpty();
    const bool hadUnread = m_unreadCount != 0;
    m_history.clear();
    m_history.squeeze();
    m_historyBytes = 0;
    m_unreadCount = 0;
    if (hadHistory) emit historyChanged();
    if (hadUnread) emit unreadCountChanged();
}

void NotificationFallbackServer::dropAllInhibitors()
{
    if (m_inhibitorWatcher != nullptr) {
        for (const QString &name : std::as_const(m_watchedInhibitors))
            m_inhibitorWatcher->removeWatchedService(name);
    }
    m_watchedInhibitors.clear();
    const bool prevInhibited = inhibited();
    m_inhibitors.clear();
    emitInhibitedIfChanged(prevInhibited);
}

void NotificationFallbackServer::emitInhibitedIfChanged(bool previous)
{
    const bool current = inhibited();
    if (previous == current && m_lastInhibited == current) return;
    m_lastInhibited = current;
    if (current) clearPopupHovers();
    emit inhibitedChanged();
    if (m_owning) notifyPropertiesChangedInhibited();
}

void NotificationFallbackServer::notifyPropertiesChangedInhibited()
{
    if (!m_owning || !m_bus.isConnected()) return;
    QDBusMessage signal = QDBusMessage::createSignal(kPath, kProperties,
        QStringLiteral("PropertiesChanged"));
    QVariantMap changed;
    changed.insert(QStringLiteral("Inhibited"), inhibited());
    signal << kInterface << changed << QStringList();
    m_bus.send(signal);
}

void NotificationFallbackServer::setLastError(const QString &error)
{
    if (m_lastError == error) return;
    m_lastError = error;
    emit lastErrorChanged();
}

void NotificationFallbackServer::setScreenLocked(bool locked)
{
    if (m_screenLocked == locked) return;
    m_screenLocked = locked;
    if (locked) {
        clearPopupHovers();
        clearHistoryInternal();
    }
    emit screenLockedChanged();
    emit liveChanged();
    emit historyChanged();
    emit unreadCountChanged();
}

void NotificationFallbackServer::subscribeScreenSaver()
{
    if (m_screenSaverSubscribed || !m_bus.isConnected()) return;
    m_screenSaverSubscribed = m_bus.connect(kScreenSaverService, kScreenSaverPath,
        kScreenSaverInterface, QStringLiteral("ActiveChanged"),
        this, SLOT(onScreenSaverActiveChanged(bool)));
}

void NotificationFallbackServer::unsubscribeScreenSaver()
{
    if (!m_screenSaverSubscribed) return;
    m_bus.disconnect(kScreenSaverService, kScreenSaverPath,
        kScreenSaverInterface, QStringLiteral("ActiveChanged"),
        this, SLOT(onScreenSaverActiveChanged(bool)));
    m_screenSaverSubscribed = false;
}

void NotificationFallbackServer::queryScreenSaverState(const QString &owner)
{
    // Fail closed immediately while confirming lock state with the current owner.
    setScreenLocked(true);
    if ((!m_enabled && !m_watchLock) || !m_bus.isConnected()) {
        ++m_lockGeneration;
        return;
    }
    const quint64 lockGen = ++m_lockGeneration;
    const QString target = owner.isEmpty() ? kScreenSaverService : owner;
    QDBusMessage msg = QDBusMessage::createMethodCall(target,
        kScreenSaverPath, kScreenSaverInterface, QStringLiteral("GetActive"));
    msg.setAutoStartService(false);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg, 1500), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
        [this, lockGen, owner](QDBusPendingCallWatcher *call) {
            call->deleteLater();
            if ((!m_enabled && !m_watchLock) || lockGen != m_lockGeneration) return;
            if (!owner.isEmpty() && owner != m_screenSaverOwner) return;
            if (call->isError() || call->reply().arguments().isEmpty()) {
                // Fail closed when lock state cannot be confirmed.
                setScreenLocked(true);
                return;
            }
            const QVariant value = call->reply().arguments().first();
            if (value.metaType().id() != QMetaType::Bool) {
                setScreenLocked(true);
                return;
            }
            setScreenLocked(value.toBool());
        });
}

void NotificationFallbackServer::onScreenSaverOwnerChanged(
    const QString &service, const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(service)
    Q_UNUSED(oldOwner)
    if (!m_enabled && !m_watchLock) return;
    ++m_lockGeneration;
    m_screenSaverOwner = newOwner;
    // Fail closed on both loss and handover until the new owner confirms state.
    setScreenLocked(true);
    if (newOwner.isEmpty()) return;
    queryScreenSaverState(newOwner);
}

void NotificationFallbackServer::onScreenSaverActiveChanged(bool locked)
{
    if (!m_enabled && !m_watchLock) return;
    ++m_lockGeneration;
    setScreenLocked(locked);
}

void NotificationFallbackServer::onServiceOwnerChanged(
    const QString &service, const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(service)
    Q_UNUSED(oldOwner)
    // Ignore our own acquisition event; only foreign owners or drops matter.
    if (newOwner == m_bus.baseService())
        return;
    if (m_requestInFlight && !newOwner.isEmpty()) {
        m_foreignOwnerDuringRequest = true;
        return;
    }
    if (!m_owning) return;
    // Ownership lost to another daemon or dropped; never release their registration.
    m_attemptedThisEpisode = false;
    releaseInternal(false);
}

void NotificationFallbackServer::onInhibitorOwnerChanged(
    const QString &service, const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(oldOwner)
    if (!newOwner.isEmpty()) return;
    const bool prevInhibited = inhibited();
    bool removed = false;
    for (auto it = m_inhibitors.begin(); it != m_inhibitors.end(); ) {
        if (it.value().caller == service) {
            it = m_inhibitors.erase(it);
            removed = true;
        } else {
            ++it;
        }
    }
    if (m_inhibitorWatcher != nullptr && m_watchedInhibitors.remove(service))
        m_inhibitorWatcher->removeWatchedService(service);
    if (removed) {
        emitInhibitedIfChanged(prevInhibited);
        emit liveChanged();
    }
}

QString NotificationFallbackServer::clampPlainText(const QString &value, int maxChars)
{
    return value.size() > maxChars ? value.left(maxChars) : value;
}

int NotificationFallbackServer::measureLiveBytes(const LiveItem &item)
{
    int bytes = (item.appName.size() + item.appIcon.size() + item.desktopEntry.size()
        + item.defaultActionLabel.size() + item.configureActionLabel.size()
        + item.summary.size() + item.body.size()) * 2;
    for (const auto &action : item.actions)
        bytes += (action.key.size() + action.label.size()) * 2;
    return bytes;
}

QString NotificationFallbackServer::resolveFallbackAppIcon(
    const QString &desktopEntry, const QString &appName, bool *isFile)
{
    if (isFile != nullptr) *isFile = false;
    auto tryService = [isFile](const QString &candidate) -> QString {
        if (candidate.isEmpty()) return {};
        const KService::Ptr service = KService::serviceByDesktopName(candidate);
        if (!service) return {};
        const QString icon = service->icon().trimmed();
        if (icon.isEmpty()) return {};
        return sanitizeAppIcon(clampPlainText(icon, kMaxIconChars), isFile);
    };

    if (!desktopEntry.isEmpty()) {
        const QString lower = desktopEntry.toLower();
        QString resolved = tryService(desktopEntry);
        if (!resolved.isEmpty()) return resolved;
        if (lower != desktopEntry) {
            resolved = tryService(lower);
            if (!resolved.isEmpty()) return resolved;
        }
        if (lower == QLatin1String("org.kde.discover.notifier")) {
            resolved = tryService(QStringLiteral("org.kde.discover"));
            if (!resolved.isEmpty()) return resolved;
        }
    }

    const QString normalizedApp = sanitizeDesktopEntry(appName.toLower());
    if (!normalizedApp.isEmpty() && normalizedApp != desktopEntry.toLower())
        return tryService(normalizedApp);
    return {};
}

bool NotificationFallbackServer::hasLiveId(uint id) const
{
    for (const auto &entry : std::as_const(m_live)) {
        if (entry.id == id) return true;
    }
    return false;
}

bool NotificationFallbackServer::hasHistoryId(uint id) const
{
    for (const auto &entry : std::as_const(m_history)) {
        if (entry.id == id) return true;
    }
    return false;
}

QString NotificationFallbackServer::sanitizeDesktopEntry(const QString &raw)
{
    QString trimmed = raw.trimmed();
    while (trimmed.endsWith(QLatin1String(".desktop"), Qt::CaseInsensitive))
        trimmed.chop(8);
    if (trimmed.isEmpty() || trimmed.size() > kMaxDesktopEntryChars) return {};
    if (trimmed.contains(QLatin1String(".."))) return {};
    static const QRegularExpression desktopEntryPattern(
        QStringLiteral("^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$"));
    if (!desktopEntryPattern.match(trimmed).hasMatch()) return {};
    return trimmed;
}

QStringList NotificationFallbackServer::handleGetCapabilities() const
{
    QStringList caps{QStringLiteral("body"), QStringLiteral("actions")};
    if (m_historyEnabled) caps.append(QStringLiteral("persistence"));
    return caps;
}

QString NotificationFallbackServer::handleGetServerInformation(
    QString &vendor, QString &version, QString &specVersion) const
{
    vendor = QStringLiteral("PunchiSoft");
    version = QStringLiteral("0.2.0-beta.1");
    specVersion = QStringLiteral("1.2");
    return QStringLiteral("Punchi Dock Quickshell");
}

QString NotificationFallbackServer::sanitizeAppIcon(const QString &raw, bool *isFile)
{
    if (isFile != nullptr) *isFile = false;
    const QString trimmed = raw.trimmed();
    if (trimmed.isEmpty() || trimmed.size() > kMaxIconChars) return {};

    QString localPath;
    if (trimmed.startsWith(QLatin1String("file://"), Qt::CaseInsensitive)) {
        const QUrl url(trimmed);
        if (!url.isValid() || !url.isLocalFile()) return {};
        localPath = url.toLocalFile();
    } else if (trimmed.contains(QLatin1Char(':'))) {
        // Reject http:, https:, ftp:, data:, qrc:, and other URI schemes.
        return {};
    } else if (trimmed.startsWith(QLatin1Char('/'))) {
        localPath = trimmed;
    } else {
        static const QRegularExpression themeNamePattern(
            QStringLiteral("^[A-Za-z0-9._-]{1,128}$"));
        if (trimmed.contains(QLatin1String(".."))
            || !themeNamePattern.match(trimmed).hasMatch()) {
            return {};
        }
        return trimmed;
    }

    if (!localPath.startsWith(QLatin1Char('/'))) return {};
    const QFileInfo info(localPath);
    if (!info.exists() || !info.isFile() || !info.isReadable()) return {};
    if (info.size() <= 0 || info.size() > kMaxIconFileBytes) return {};
    const QString canonical = info.canonicalFilePath();
    if (canonical.isEmpty() || !hasAllowedImageExtension(canonical)) return {};
    const QStringList roots = allowedIconRoots();
    bool insideAllowedRoot = false;
    for (const QString &root : roots) {
        if (canonical.startsWith(root)) {
            insideAllowedRoot = true;
            break;
        }
    }
    if (!insideAllowedRoot) return {};
    if (isFile != nullptr) *isFile = true;
    return QUrl::fromLocalFile(canonical).toString();
}

uint NotificationFallbackServer::handleNotify(const QString &appName, uint replacesId,
    const QString &appIcon, const QString &summary, const QString &body,
    const QStringList &actions, const QVariantMap &hints, int expireTimeout)
{
    if (!m_owning) {
        if (calledFromDBus())
            sendErrorReply(QDBusError::ServiceUnknown, QStringLiteral("Fallback server not active"));
        return 0;
    }

    LiveItem item;
    item.appName = clampPlainText(appName, kMaxAppNameChars);
    item.appIcon = sanitizeAppIcon(clampPlainText(appIcon, kMaxIconChars), &item.appIconIsFile);
    const QVariant desktopEntryHint = hints.value(QStringLiteral("desktop-entry"));
    if (desktopEntryHint.metaType().id() == QMetaType::QString)
        item.desktopEntry = sanitizeDesktopEntry(desktopEntryHint.toString());
    const QString rawIcon = clampPlainText(appIcon, kMaxIconChars);
    item.appIcon = sanitizeAppIcon(rawIcon, &item.appIconIsFile);
    // Only fill missing icons from KService; never replace a rejected hostile icon.
    if (rawIcon.trimmed().isEmpty())
        item.appIcon = resolveFallbackAppIcon(item.desktopEntry, item.appName, &item.appIconIsFile);
    item.summary = clampPlainText(summary, kMaxSummaryChars);
    item.body = clampPlainText(body, kMaxBodyChars);
    // Reject image/pixmap hints by ignoring them; no image buffers retained.
    const int actionPairs = std::min(static_cast<int>(actions.size()) / 2, kMaxActions);
    for (int i = 0; i < actionPairs; ++i) {
        const ActionEntry entry{
            clampPlainText(actions.at(i * 2), kMaxActionChars),
            clampPlainText(actions.at(i * 2 + 1), kMaxActionChars)
        };
        if (entry.key == QLatin1String("default")) {
            if (!item.hasDefaultAction) {
                item.hasDefaultAction = true;
                item.defaultActionLabel = entry.label;
            }
            continue;
        }
        if (entry.key == QLatin1String("settings")) {
            if (!item.hasConfigureAction) {
                item.hasConfigureAction = true;
                item.configureActionLabel = entry.label;
            }
            continue;
        }
        item.actions.append(entry);
    }
    item.hasActions = item.hasDefaultAction || item.hasConfigureAction || !item.actions.isEmpty();
    item.transient = hints.value(QStringLiteral("transient"), false).toBool();
    item.popupExpired = false;
    item.urgency = std::clamp(hints.value(QStringLiteral("urgency"), 1).toInt(), 0, 2);
    item.resident = hints.value(QStringLiteral("resident"), false).toBool();
    item.createdMs = QDateTime::currentMSecsSinceEpoch();
    item.updatedMs = item.createdMs;
    if (expireTimeout == 0) {
        item.timeoutTotalMs = 0;
        item.expiresAtMs = 0;
    } else if (expireTimeout < 0) {
        item.timeoutTotalMs = kDefaultTimeoutMs;
        item.expiresAtMs = item.createdMs + item.timeoutTotalMs;
    } else {
        item.timeoutTotalMs = std::clamp(expireTimeout, kMinTimeoutMs, kMaxTimeoutMs);
        item.expiresAtMs = item.createdMs + item.timeoutTotalMs;
    }
    item.byteSize = measureLiveBytes(item);

    int existingIndex = -1;
    if (replacesId > 0) {
        for (int i = 0; i < m_live.size(); ++i) {
            if (m_live.at(i).id == replacesId) {
                existingIndex = i;
                break;
            }
        }
    }

    if (existingIndex >= 0) {
        const int nextBytes = m_liveBytes - m_live.at(existingIndex).byteSize + item.byteSize;
        if (nextBytes > kMaxLiveBytes) {
            ++m_rejectedCount;
            emit rejectedCountChanged();
            if (calledFromDBus())
                sendErrorReply(QDBusError::LimitsExceeded, QStringLiteral("Notification byte budget exceeded"));
            return 0;
        }
        item.id = replacesId;
        if (m_hoveredIds.contains(replacesId)) {
            if (item.timeoutTotalMs > 0)
                m_pausedRemainingMs.insert(replacesId, item.timeoutTotalMs);
            else
                m_pausedRemainingMs.remove(replacesId);
            item.expiresAtMs = 0;
        }
        m_liveBytes = nextBytes;
        m_live[existingIndex] = item;
    } else {
        if (m_live.size() >= kMaxLiveItems || m_liveBytes + item.byteSize > kMaxLiveBytes)
            evictExpiredLiveIfNeeded(item.byteSize);
        if (m_live.size() >= kMaxLiveItems || m_liveBytes + item.byteSize > kMaxLiveBytes) {
            ++m_rejectedCount;
            emit rejectedCountChanged();
            if (calledFromDBus())
                sendErrorReply(QDBusError::LimitsExceeded, QStringLiteral("Notification queue limit reached"));
            return 0;
        }
        item.id = m_nextId++;
        if (m_nextId == 0) m_nextId = 1;
        m_liveBytes += item.byteSize;
        m_live.append(item);
    }

    if (m_historyEnabled && !m_screenLocked) appendHistory(item, existingIndex >= 0);
    rescheduleExpiry();
    emit liveChanged();
    return item.id;
}

void NotificationFallbackServer::handleCloseNotification(uint id)
{
    for (int i = 0; i < m_live.size(); ++i) {
        if (m_live.at(i).id == id) {
            removeLiveAt(i, kCloseByCall);
            return;
        }
    }
}

uint NotificationFallbackServer::handleInhibit(const QString &desktopEntry,
    const QString &reason, const QVariantMap &hints)
{
    Q_UNUSED(desktopEntry)
    Q_UNUSED(reason)
    Q_UNUSED(hints)
    if (!m_owning) return 0;
    const QString caller = calledFromDBus() ? message().service() : QString();
    if (calledFromDBus() && caller.isEmpty()) return 0;
    const bool prevInhibited = inhibited();
    const uint cookie = m_nextCookie++;
    if (m_nextCookie == 0) m_nextCookie = 1;
    m_inhibitors.insert(cookie, InhibitorEntry{caller});
    if (!caller.isEmpty() && m_inhibitorWatcher != nullptr
        && !m_watchedInhibitors.contains(caller)) {
        m_watchedInhibitors.insert(caller);
        m_inhibitorWatcher->addWatchedService(caller);
    }
    emitInhibitedIfChanged(prevInhibited);
    emit liveChanged();
    return cookie;
}

void NotificationFallbackServer::handleUnInhibit(uint cookie)
{
    const auto it = m_inhibitors.find(cookie);
    if (it == m_inhibitors.end()) return;
    const QString caller = it.value().caller;
    if (calledFromDBus()) {
        const QString sender = message().service();
        if (sender.isEmpty() || caller != sender) return;
    } else if (!caller.isEmpty()) {
        return;
    }
    const bool prevInhibited = inhibited();
    m_inhibitors.erase(it);
    if (!caller.isEmpty() && m_inhibitorWatcher != nullptr) {
        bool stillUsed = false;
        for (const auto &entry : std::as_const(m_inhibitors)) {
            if (entry.caller == caller) {
                stillUsed = true;
                break;
            }
        }
        if (!stillUsed && m_watchedInhibitors.remove(caller))
            m_inhibitorWatcher->removeWatchedService(caller);
    }
    emitInhibitedIfChanged(prevInhibited);
    emit liveChanged();
}

void NotificationFallbackServer::dismissNotification(uint id)
{
    for (int i = 0; i < m_live.size(); ++i) {
        if (m_live.at(i).id == id) {
            removeLiveAt(i, kCloseDismissedByUser);
            return;
        }
    }
}

void NotificationFallbackServer::finalizeInvokeAction(
    uint id, const QString &actionKey, const QString &token)
{
    if (!m_owning || m_screenLocked) return;
    for (int i = 0; i < m_live.size(); ++i) {
        if (m_live.at(i).id != id) continue;
        const bool resident = m_live.at(i).resident;
        if (!token.isEmpty()) emit m_adaptor->ActivationToken(id, token);
        emit m_adaptor->ActionInvoked(id, actionKey);
        if (!resident) removeLiveAt(i, kCloseDismissedByUser);
        return;
    }
}

void NotificationFallbackServer::invokeAction(
    uint id, const QString &actionKey, QWindow *window)
{
    if (!m_owning || m_screenLocked) return;
    QString desktopEntry;
    bool found = false;
    for (const auto &item : std::as_const(m_live)) {
        if (item.id == id) {
            desktopEntry = item.desktopEntry;
            found = true;
            break;
        }
    }
    if (!found) return;

    if (!KWindowSystem::isPlatformWayland() || window == nullptr || desktopEntry.isEmpty()) {
        finalizeInvokeAction(id, actionKey, QString());
        return;
    }

    // Guard in-flight activation tokens per notification id so rapid body +
    // action clicks on a resident notification cannot fire both actions.
    if (m_pendingActionIds.contains(id)) return;
    m_pendingActionIds.insert(id);

    const quint64 ownerGen = m_ownershipGeneration;
    const quint64 lockGen = m_lockGeneration;
    auto settled = std::make_shared<bool>(false);
    auto finish = [this, id, actionKey, ownerGen, lockGen, settled](const QString &token) {
        if (*settled) return;
        *settled = true;
        m_pendingActionIds.remove(id);
        if (ownerGen != m_ownershipGeneration || lockGen != m_lockGeneration) return;
        finalizeInvokeAction(id, actionKey, token);
    };

    QPointer<QTimer> timeoutTimer = new QTimer(this);
    timeoutTimer->setSingleShot(true);
    connect(timeoutTimer, &QTimer::timeout, this, [timeoutTimer, finish]() {
        if (timeoutTimer) timeoutTimer->deleteLater();
        finish(QString());
    });
    timeoutTimer->start(kActivationTokenTimeoutMs);

    auto tokenFuture = KWaylandExtras::xdgActivationToken(window, desktopEntry);
    tokenFuture.then(this, [timeoutTimer, finish](const QString &token) {
        if (timeoutTimer) {
            if (timeoutTimer->isActive()) timeoutTimer->stop();
            timeoutTimer->deleteLater();
        }
        finish(token);
    });
}

void NotificationFallbackServer::setPopupHovered(uint id, bool hovered)
{
    if (hovered) {
        if (!m_owning || m_screenLocked || inhibited()) return;
        if (m_hoveredIds.contains(id)) return;
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        for (auto &item : m_live) {
            if (item.id != id || item.popupExpired) continue;
            m_hoveredIds.insert(id);
            if (item.expiresAtMs > 0) {
                const qint64 remaining = std::max<qint64>(kHoverResumeGraceMs, item.expiresAtMs - now);
                m_pausedRemainingMs.insert(id, remaining);
                item.expiresAtMs = 0;
                rescheduleExpiry();
            }
            emit liveChanged();
            return;
        }
        return;
    }

    const bool wasHovered = m_hoveredIds.remove(id);
    const bool hadPaused = m_pausedRemainingMs.contains(id);
    const qint64 remaining = hadPaused ? m_pausedRemainingMs.take(id) : 0;
    if (!wasHovered && !hadPaused) return;
    if (hadPaused) {
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        for (auto &item : m_live) {
            if (item.id != id || item.popupExpired) continue;
            if (item.timeoutTotalMs > 0) {
                item.expiresAtMs = now + std::max<qint64>(kHoverResumeGraceMs, remaining);
                rescheduleExpiry();
            }
            break;
        }
    }
    emit liveChanged();
}

void NotificationFallbackServer::clearPopupHovers()
{
    if (m_hoveredIds.isEmpty() && m_pausedRemainingMs.isEmpty()) return;
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    bool rescheduled = false;
    for (auto &item : m_live) {
        if (!m_pausedRemainingMs.contains(item.id) || item.popupExpired) continue;
        const qint64 remaining = m_pausedRemainingMs.value(item.id);
        if (item.timeoutTotalMs > 0) {
            item.expiresAtMs = now + std::max<qint64>(kHoverResumeGraceMs, remaining);
            rescheduled = true;
        }
    }
    m_hoveredIds.clear();
    m_pausedRemainingMs.clear();
    if (rescheduled) rescheduleExpiry();
    if (m_owning) emit liveChanged();
}

void NotificationFallbackServer::removeHistoryItem(uint id)
{
    for (int i = m_history.size() - 1; i >= 0; --i) {
        if (m_history.at(i).id != id) continue;
        const HistoryItem removed = m_history.takeAt(i);
        m_historyBytes = std::max(0, m_historyBytes - removed.byteSize);
        bool unreadChanged = false;
        if (removed.unread && m_unreadCount > 0) {
            --m_unreadCount;
            unreadChanged = true;
        }
        for (int j = m_live.size() - 1; j >= 0; --j) {
            if (m_live.at(j).id == id && m_live.at(j).popupExpired) {
                removeLiveAt(j, kCloseDismissedByUser);
                break;
            }
        }
        emit historyChanged();
        if (unreadChanged) emit unreadCountChanged();
        return;
    }
}

void NotificationFallbackServer::markHistoryRead()
{
    if (m_unreadCount == 0) return;
    for (auto &entry : m_history)
        entry.unread = false;
    m_unreadCount = 0;
    emit unreadCountChanged();
}

void NotificationFallbackServer::clearHistory()
{
    bool liveDirty = false;
    for (int i = m_live.size() - 1; i >= 0; --i) {
        if (!m_live.at(i).popupExpired) continue;
        const LiveItem removed = m_live.takeAt(i);
        m_liveBytes = std::max(0, m_liveBytes - removed.byteSize);
        if (m_owning) emit m_adaptor->NotificationClosed(removed.id, kCloseDismissedByUser);
        liveDirty = true;
    }
    clearHistoryInternal();
    if (liveDirty) emit liveChanged();
}

void NotificationFallbackServer::evictExpiredLiveIfNeeded(int incomingBytes)
{
    bool liveDirty = false;
    bool historyDirty = false;
    for (int i = 0; i < m_live.size(); ) {
        if (m_live.size() < kMaxLiveItems && m_liveBytes + incomingBytes <= kMaxLiveBytes)
            break;
        if (!m_live.at(i).popupExpired) {
            ++i;
            continue;
        }
        const LiveItem removed = m_live.takeAt(i);
        m_liveBytes = std::max(0, m_liveBytes - removed.byteSize);
        if (m_historyEnabled && hasHistoryId(removed.id)) historyDirty = true;
        if (m_owning) emit m_adaptor->NotificationClosed(removed.id, kCloseExpired);
        liveDirty = true;
    }
    if (liveDirty) emit liveChanged();
    if (historyDirty) emit historyChanged();
}

void NotificationFallbackServer::removeLiveAt(int index, uint closeReason)
{
    const LiveItem removed = m_live.takeAt(index);
    m_pendingActionIds.remove(removed.id);
    m_hoveredIds.remove(removed.id);
    m_pausedRemainingMs.remove(removed.id);
    m_liveBytes = std::max(0, m_liveBytes - removed.byteSize);
    const bool historyDirty = m_historyEnabled && hasHistoryId(removed.id);
    rescheduleExpiry();
    if (m_owning) emit m_adaptor->NotificationClosed(removed.id, closeReason);
    emit liveChanged();
    if (historyDirty) emit historyChanged();
}

void NotificationFallbackServer::appendHistory(const LiveItem &item, bool isReplacement)
{
    const int entryBytes = (item.appName.size() + item.appIcon.size() + item.desktopEntry.size()
        + item.summary.size() + item.body.size()) * 2;
    if (entryBytes > kMaxHistoryBytes) return;

    const int prevUnread = m_unreadCount;
    if (isReplacement) {
        for (int i = m_history.size() - 1; i >= 0; --i) {
            if (m_history.at(i).id != item.id) continue;
            // Update in place so replacing an older alert keeps its chronological
            // position and read/unread state instead of moving it to the top.
            HistoryItem &target = m_history[i];
            const int delta = entryBytes - target.byteSize;
            target.appName = item.appName;
            target.appIcon = item.appIcon;
            target.appIconIsFile = item.appIconIsFile;
            target.desktopEntry = item.desktopEntry;
            target.hasDefaultAction = item.hasDefaultAction;
            target.summary = item.summary;
            target.body = item.body;
            target.urgency = item.urgency;
            target.createdMs = item.createdMs;
            target.byteSize = entryBytes;
            m_historyBytes = std::max(0, m_historyBytes + delta);
            int targetIndex = i;
            while (m_historyBytes > kMaxHistoryBytes && m_history.size() > 1) {
                const int evictIndex = (targetIndex == 0) ? 1 : 0;
                const HistoryItem evicted = m_history.takeAt(evictIndex);
                if (evictIndex < targetIndex) --targetIndex;
                m_historyBytes = std::max(0, m_historyBytes - evicted.byteSize);
                if (evicted.unread && m_unreadCount > 0) --m_unreadCount;
            }
            emit historyChanged();
            if (m_unreadCount != prevUnread) emit unreadCountChanged();
            return;
        }
    }

    const bool entryUnread = !isReplacement;
    while (m_history.size() >= kMaxHistoryItems
        || (m_historyBytes + entryBytes > kMaxHistoryBytes && !m_history.isEmpty())) {
        const HistoryItem evicted = m_history.takeFirst();
        m_historyBytes = std::max(0, m_historyBytes - evicted.byteSize);
        if (evicted.unread && m_unreadCount > 0) --m_unreadCount;
    }

    m_history.append(HistoryItem{
        item.id, item.appName, item.appIcon, item.appIconIsFile,
        item.desktopEntry, item.hasDefaultAction,
        item.summary, item.body, item.urgency, item.createdMs, entryBytes, entryUnread
    });
    m_historyBytes += entryBytes;
    if (entryUnread)
        m_unreadCount = std::min(static_cast<int>(m_history.size()), m_unreadCount + 1);
    emit historyChanged();
    if (m_unreadCount != prevUnread) emit unreadCountChanged();
}

void NotificationFallbackServer::rescheduleExpiry()
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    qint64 earliest = std::numeric_limits<qint64>::max();
    for (const auto &item : std::as_const(m_live)) {
        if (item.expiresAtMs > 0)
            earliest = std::min(earliest, item.expiresAtMs);
    }
    if (earliest == std::numeric_limits<qint64>::max()) {
        m_expiryTimer.stop();
        return;
    }
    const qint64 delayMs = std::clamp<qint64>(earliest - now, 1, kMaxTimerMs);
    m_expiryTimer.start(static_cast<int>(delayMs));
}

void NotificationFallbackServer::onExpiryTimeout()
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    bool liveDirty = false;
    bool historyDirty = false;
    for (int i = m_live.size() - 1; i >= 0; --i) {
        auto &entry = m_live[i];
        if (entry.popupExpired || entry.expiresAtMs <= 0 || entry.expiresAtMs > now)
            continue;
        if (entry.resident || (entry.hasActions && !entry.transient)) {
            // Mirror KDE Plasma (Globals.qml onExpired): hide the floating
            // popup while keeping the notification alive so its actions stay
            // invokable from history.
            entry.popupExpired = true;
            entry.expiresAtMs = 0;
            liveDirty = true;
            if (m_historyEnabled && hasHistoryId(entry.id)) historyDirty = true;
        } else {
            const LiveItem removed = m_live.takeAt(i);
            m_liveBytes = std::max(0, m_liveBytes - removed.byteSize);
            if (m_historyEnabled && hasHistoryId(removed.id)) historyDirty = true;
            if (m_owning) emit m_adaptor->NotificationClosed(removed.id, kCloseExpired);
            liveDirty = true;
        }
    }
    rescheduleExpiry();
    if (liveDirty) emit liveChanged();
    if (historyDirty) emit historyChanged();
}
