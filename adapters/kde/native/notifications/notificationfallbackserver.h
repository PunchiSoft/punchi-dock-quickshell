// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusContext>
#include <QHash>
#include <QList>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QDBusServiceWatcher;
class QWindow;
class NotificationFallbackServer;

// D-Bus adaptor exposing the Freedesktop Notifications protocol plus KDE's
// Inhibit / UnInhibit / Inhibited extension on /org/freedesktop/Notifications.
class NotificationServerAdaptor final : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Notifications")
    Q_PROPERTY(bool Inhibited READ inhibited)
public:
    explicit NotificationServerAdaptor(NotificationFallbackServer *parent);
    bool inhibited() const;

public slots:
    QStringList GetCapabilities();
    QString GetServerInformation(QString &vendor, QString &version, QString &specVersion);
    uint Notify(const QString &appName, uint replacesId, const QString &appIcon,
        const QString &summary, const QString &body, const QStringList &actions,
        const QVariantMap &hints, int expireTimeout);
    void CloseNotification(uint id);
    uint Inhibit(const QString &desktopEntry, const QString &reason, const QVariantMap &hints);
    void UnInhibit(uint cookie);

signals:
    void NotificationClosed(uint id, uint reason);
    void ActionInvoked(uint id, const QString &actionKey);
    void ActivationToken(uint id, const QString &activationToken);

private:
    NotificationFallbackServer *m_server;
};

// Optional, default-off fallback owner for org.freedesktop.Notifications.
// Never replaces an existing owner (DontQueueService | AllowReplacement),
// enforces strict payload/count/byte bounds without retaining image buffers,
// fails closed on screen lock or unknown lock state, and keeps optional
// session history strictly in memory.
class NotificationFallbackServer : public QObject, protected QDBusContext
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool watchLock READ watchLock WRITE setWatchLock NOTIFY watchLockChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool historyEnabled READ historyEnabled WRITE setHistoryEnabled NOTIFY historyEnabledChanged)
    Q_PROPERTY(QString ownerState READ ownerState WRITE setOwnerState NOTIFY ownerStateChanged)
    Q_PROPERTY(bool absenceSettled READ absenceSettled WRITE setAbsenceSettled NOTIFY absenceSettledChanged)
    Q_PROPERTY(bool manualDndActive READ manualDndActive WRITE setManualDndActive NOTIFY manualDndActiveChanged)
    Q_PROPERTY(bool owning READ owning NOTIFY owningChanged)
    Q_PROPERTY(bool inhibited READ inhibited NOTIFY inhibitedChanged)
    Q_PROPERTY(bool screenLocked READ screenLocked NOTIFY screenLockedChanged)
    Q_PROPERTY(int liveCount READ liveCount NOTIFY liveChanged)
    Q_PROPERTY(int historyCount READ historyCount NOTIFY historyChanged)
    Q_PROPERTY(int unreadCount READ unreadCount NOTIFY unreadCountChanged)
    Q_PROPERTY(int attemptCount READ attemptCount NOTIFY attemptCountChanged)
    Q_PROPERTY(int rejectedCount READ rejectedCount NOTIFY rejectedCountChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)
    Q_PROPERTY(QVariantList activePopups READ activePopups NOTIFY liveChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)
public:
    explicit NotificationFallbackServer(QObject *parent = nullptr);
    ~NotificationFallbackServer() override;

    bool watchLock() const { return m_watchLock; }
    void setWatchLock(bool watch);
    bool enabled() const { return m_enabled; }
    void setEnabled(bool enabled);
    bool historyEnabled() const { return m_historyEnabled; }
    void setHistoryEnabled(bool enabled);
    QString ownerState() const { return m_ownerState; }
    void setOwnerState(const QString &state);
    bool absenceSettled() const { return m_absenceSettled; }
    void setAbsenceSettled(bool settled);
    bool manualDndActive() const { return m_manualDndActive; }
    void setManualDndActive(bool active);
    bool owning() const { return m_owning; }
    bool inhibited() const;
    bool screenLocked() const { return m_screenLocked; }
    int liveCount() const { return m_live.size(); }
    int historyCount() const { return m_history.size(); }
    int unreadCount() const;
    int attemptCount() const { return m_attemptCount; }
    int rejectedCount() const { return m_rejectedCount; }
    QString lastError() const { return m_lastError; }
    QVariantList activePopups() const;
    QVariantList history() const;

    Q_INVOKABLE void release();
    Q_INVOKABLE void dismissNotification(uint id);
    Q_INVOKABLE void invokeAction(uint id, const QString &actionKey, QWindow *window = nullptr);
    Q_INVOKABLE void setPopupHovered(uint id, bool hovered);
    Q_INVOKABLE void clearPopupHovers();
    Q_INVOKABLE void removeHistoryItem(uint id);
    Q_INVOKABLE void markHistoryRead();
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE static QString sanitizeAppIcon(const QString &raw, bool *isFile = nullptr);
    Q_INVOKABLE static QString sanitizeDesktopEntry(const QString &raw);

    // Protocol entry points invoked by NotificationServerAdaptor.
    QStringList handleGetCapabilities() const;
    QString handleGetServerInformation(QString &vendor, QString &version, QString &specVersion) const;
    uint handleNotify(const QString &appName, uint replacesId, const QString &appIcon,
        const QString &summary, const QString &body, const QStringList &actions,
        const QVariantMap &hints, int expireTimeout);
    void handleCloseNotification(uint id);
    uint handleInhibit(const QString &desktopEntry, const QString &reason, const QVariantMap &hints);
    void handleUnInhibit(uint cookie);

signals:
    void watchLockChanged();
    void enabledChanged();
    void historyEnabledChanged();
    void ownerStateChanged();
    void absenceSettledChanged();
    void manualDndActiveChanged();
    void owningChanged();
    void inhibitedChanged();
    void screenLockedChanged();
    void liveChanged();
    void historyChanged();
    void unreadCountChanged();
    void attemptCountChanged();
    void rejectedCountChanged();
    void lastErrorChanged();

private slots:
    void onServiceOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);
    void onInhibitorOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);
    void onScreenSaverOwnerChanged(const QString &service, const QString &oldOwner,
        const QString &newOwner);
    void onScreenSaverActiveChanged(bool locked);
    void onExpiryTimeout();

private:
    struct ActionEntry {
        QString key;
        QString label;
    };
    struct LiveItem {
        uint id = 0;
        QString appName;
        QString appIcon;
        bool appIconIsFile = false;
        QString desktopEntry;
        bool hasDefaultAction = false;
        QString defaultActionLabel;
        bool hasConfigureAction = false;
        QString configureActionLabel;
        bool hasActions = false;
        bool transient = false;
        bool popupExpired = false;
        QString summary;
        QString body;
        QList<ActionEntry> actions;
        int urgency = 1;
        bool resident = false;
        qint64 createdMs = 0;
        qint64 updatedMs = 0;
        qint64 timeoutTotalMs = 0; // 0 means persistent.
        qint64 expiresAtMs = 0; // 0 means never expires (or paused while hovered).
        int byteSize = 0;
    };
    struct HistoryItem {
        uint id = 0;
        QString appName;
        QString appIcon;
        bool appIconIsFile = false;
        QString desktopEntry;
        bool hasDefaultAction = false;
        QString summary;
        QString body;
        int urgency = 1;
        qint64 createdMs = 0;
        int byteSize = 0;
        bool unread = true;
    };
    struct InhibitorEntry {
        QString caller;
    };

    void ensureWatchers();
    void maybeAcquire();
    void releaseInternal(bool sendReleaseName);
    void unregisterObject();
    void clearRuntimeData();
    void clearHistoryInternal();
    void dropAllInhibitors();
    void emitInhibitedIfChanged(bool previous);
    void notifyPropertiesChangedInhibited();
    void setLastError(const QString &error);
    void setScreenLocked(bool locked);
    void queryScreenSaverState(const QString &owner = QString());
    void subscribeScreenSaver();
    void unsubscribeScreenSaver();
    void rescheduleExpiry();
    void appendHistory(const LiveItem &item, bool isReplacement);
    void removeLiveAt(int index, uint closeReason);
    void evictExpiredLiveIfNeeded(int incomingBytes);
    void finalizeInvokeAction(uint id, const QString &actionKey, const QString &token);
    bool hasLiveId(uint id) const;
    bool hasHistoryId(uint id) const;
    static QString clampPlainText(const QString &value, int maxChars);
    static QString resolveFallbackAppIcon(const QString &desktopEntry, const QString &appName, bool *isFile);
    static int measureLiveBytes(const LiveItem &item);

    NotificationServerAdaptor *m_adaptor = nullptr;
    QDBusConnection m_bus = QDBusConnection::sessionBus();
    QDBusServiceWatcher *m_ownerWatcher = nullptr;
    QDBusServiceWatcher *m_inhibitorWatcher = nullptr;
    QDBusServiceWatcher *m_screenSaverWatcher = nullptr;
    QTimer m_expiryTimer;
    QList<LiveItem> m_live;
    QList<HistoryItem> m_history;
    QHash<uint, InhibitorEntry> m_inhibitors;
    QSet<QString> m_watchedInhibitors;
    QSet<uint> m_pendingActionIds;
    QSet<uint> m_hoveredIds;
    QHash<uint, qint64> m_pausedRemainingMs;
    quint64 m_ownershipGeneration = 0;
    quint64 m_lockGeneration = 0;
    uint m_nextId = 1;
    uint m_nextCookie = 1;
    int m_liveBytes = 0;
    int m_historyBytes = 0;
    int m_unreadCount = 0;
    int m_attemptCount = 0;
    int m_rejectedCount = 0;
    bool m_watchLock = false;
    bool m_enabled = false;
    bool m_historyEnabled = false;
    QString m_ownerState = QStringLiteral("unknown");
    bool m_absenceSettled = false;
    bool m_manualDndActive = false;
    bool m_owning = false;
    bool m_objectRegistered = false;
    bool m_requestInFlight = false;
    bool m_foreignOwnerDuringRequest = false;
    bool m_attemptedThisEpisode = false;
    bool m_lastInhibited = false;
    // Fail closed until org.freedesktop.ScreenSaver confirms unlocked state.
    bool m_screenLocked = true;
    bool m_screenSaverSubscribed = false;
    QString m_screenSaverOwner;
    QString m_lastError;
};
