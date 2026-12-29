// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QElapsedTimer>
#include <QProcess>
#include <QRect>
#include <QSet>
#include <QVariantMap>
#include <QHash>
#include <QPointer>
#include <QTimer>
class ThumbnailImageProvider;
class QJsonObject;
#include <QtQml/qqmlregistration.h>
#include <QQmlParserStatus>
#include "windowvisibilitystate.h"
#include "windowactivation.h"

class RunningApplications : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    QML_ELEMENT
    Q_INTERFACES(QQmlParserStatus)
    Q_PROPERTY(QString executable READ executable WRITE setExecutable NOTIFY executableChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(QStringList desktopIds READ desktopIds NOTIFY changed)
    Q_PROPERTY(QVariantList applicationEntries READ applicationEntries NOTIFY changed)
    Q_PROPERTY(QVariantList virtualDesktops READ virtualDesktops NOTIFY changed)
    Q_PROPERTY(QStringList currentDesktopIds READ currentDesktopIds NOTIFY changed)
    Q_PROPERTY(QVariantList activities READ activities NOTIFY changed)
    Q_PROPERTY(bool desktopPreviewsRequested READ desktopPreviewsRequested WRITE setDesktopPreviewsRequested NOTIFY desktopPreviewChanged)
    Q_PROPERTY(QVariantList desktopPreviewWindows READ desktopPreviewWindows NOTIFY desktopPreviewChanged)
    Q_PROPERTY(QString previewGroupDesktopId READ previewGroupDesktopId NOTIFY previewGroupChanged)
    Q_PROPERTY(QVariantList previewGroupWindows READ previewGroupWindows NOTIFY previewGroupChanged)
    Q_PROPERTY(WindowVisibilityState *visibilityState READ visibilityState CONSTANT)
    Q_PROPERTY(WindowActivation *windowActivation READ windowActivation CONSTANT)
public:
    explicit RunningApplications(QObject *parent = nullptr);
    ~RunningApplications() override;
    QString executable() const { return m_executable; }
    bool enabled() const { return m_enabled; }
    bool available() const { return m_available; }
    int revision() const { return m_revision; }
    QStringList desktopIds() const { auto ids = m_ids.values(); ids.sort(); return ids; }
    QVariantList applicationEntries() const { return m_applicationEntries; }
    QVariantList virtualDesktops() const { return m_virtualDesktops; }
    QStringList currentDesktopIds() const { return m_currentDesktopIds; }
    QVariantList activities() const { return m_activities; }
    WindowVisibilityState *visibilityState() { return &m_visibility; }
    WindowActivation *windowActivation() { return &m_activation; }
    void setExecutable(const QString &value);
    void setEnabled(bool value);
    bool desktopPreviewsRequested() const { return m_desktopPreviewsRequested; }
    QVariantList desktopPreviewWindows() const { return m_desktopPreviewWindows; }
    void setDesktopPreviewsRequested(bool requested);
    QString previewGroupDesktopId() const { return m_previewGroupDesktopId; }
    QVariantList previewGroupWindows() const { return m_previewGroupWindows; }
    Q_INVOKABLE bool requestWindowGroup(const QString &desktopId);
    Q_INVOKABLE void clearWindowGroup();
    Q_INVOKABLE bool isRunning(const QString &desktopId) const;
    Q_INVOKABLE int windowCount(const QString &desktopId) const;
    Q_INVOKABLE QString iconSource(const QString &desktopId) const;
    Q_INVOKABLE QVariantMap windowActions(const QString &desktopId) const;
    Q_INVOKABLE bool activatePreviewWindow(const QString &winId, const QString &desktopId);
    Q_INVOKABLE int activateExactWindow(const QString &desktopId, const QString &winId);
    Q_INVOKABLE int closeExactWindow(const QString &desktopId, const QString &winId);
    // Resting icon rectangles of one screen. Only what changed for applications
    // with open windows reaches the backend, in lines it accepts.
    Q_INVOKABLE void setMinimizeGeometry(const QString &screen, const QVariantList &entries,
        bool vertical = false);
    // One bounded static capture request. The reply is asynchronous and carries
    // an opaque image token, never a window handle, title or PID.
    Q_INVOKABLE int requestThumbnail(const QString &desktopId, int maxWidth, int maxHeight);
    Q_INVOKABLE int requestWindowThumbnail(const QString &desktopId, const QString &winId,
        int maxWidth, int maxHeight);
    Q_INVOKABLE void releaseThumbnail(int requestId);
    void classBegin() override {}
    void componentComplete() override;
signals:
    void changed();
    void desktopPreviewChanged();
    void previewGroupChanged();
    void thumbnailReady(int requestId, const QString &desktopId, const QString &status,
        const QString &source, int width, int height);
    void executableChanged();
    void enabledChanged();
private:
    void restart();
    void launch();
    void reject(const char *reason);
    void scheduleRestart();
    void syncMinimizeGeometry(const QString &rotatedScreen = {});
    void requestDesktopPreviews();
    void updateDesktopPreviews(QVariantList windows);
    void stop();
    void consume();
    bool acceptThumbnailResult(const QJsonObject &object);
    bool acceptAppIcon(const QJsonObject &object);
    void scheduleIconRefresh();
    void flushIconRefresh();
    void completeThumbnail(int requestId, const QString &status,
        const QString &source = {}, int width = 0, int height = 0);
    void update(bool available, const QSet<QString> &ids = {}, const QVariantList &applicationEntries = {},
        const QVariantMap &windowActions = {}, const QVariantList &virtualDesktops = {},
        const QStringList &currentDesktopIds = {}, const QVariantList &activities = {});
    QProcess m_process;
    QTimer m_restartTimer;
    QElapsedTimer m_uptime;
    int m_restartAttempts = 0;
    using IconRects = QHash<QString, QRect>;
    QHash<QString, IconRects> m_iconRects;
    QHash<QString, IconRects> m_sentIconRects;
    QSet<QString> m_verticalScreens;
    QString m_executable;
    QByteArray m_buffer;
    QSet<QString> m_ids;
    QVariantList m_applicationEntries;
    QVariantMap m_windowActions;
    QVariantList m_virtualDesktops;
    QStringList m_currentDesktopIds;
    QVariantList m_activities;
    WindowVisibilityState m_visibility;
    WindowActivation m_activation;
    struct PendingThumbnail { QString desktopId; QString winId; QTimer *timer = nullptr; };
    QHash<int, PendingThumbnail> m_pendingThumbnails;
    QPointer<ThumbnailImageProvider> m_thumbnailProvider;
    QPointer<ThumbnailImageProvider> m_appIconProvider;
    QSet<QString> m_appIconTokens;
    QSet<QString> m_referencedIconTokens;
    QHash<QString, QString> m_iconTokenByDesktopId;
    bool m_iconRefreshScheduled = false;
    int m_nextThumbnailId = 0;
    bool m_desktopPreviewsRequested = false;
    int m_previewGeneration = 0;
    QVariantList m_desktopPreviewWindows;
    int m_groupGeneration = 0;
    bool m_previewGroupResolved = false;
    QString m_previewGroupDesktopId;
    QVariantList m_previewGroupWindows;
    bool m_enabled = false;
    bool m_available = false;
    bool m_complete = false;
    bool m_stopping = false;
    int m_revision = 0;
};
