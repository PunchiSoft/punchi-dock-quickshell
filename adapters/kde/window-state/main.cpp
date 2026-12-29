// SPDX-License-Identifier: GPL-3.0-or-later
#include "registration.h"
#include "snapshot.h"
#include "activationdecision.h"
#include "windowtaskactions.h"
#include "commandreader.h"
#include "minimizegeometry.h"
#include "thumbnailcapture.h"
#include "desktoppreview.h"
#include "../native/windows/kwinminimizeeffect.h"
#include "../native/windows/kwinradialswitcher.h"
#include <QGuiApplication>
#include <QtGui/qguiapplication_platform.h>
#include <QPointer>
#include <QSocketNotifier>
#include <QThreadPool>
#include <QTimer>
#include <QQmlComponent>
#include <QQmlEngine>
#include <KWindowSystem>
#include <wayland-client.h>
#include <cstdio>
#include <unistd.h>
#include <memory>

class WindowObserver : public QObject
{
    Q_OBJECT
public:
    explicit WindowObserver(QObject *parent) : QObject(parent),
        m_minimizeGeometry(new MinimizeGeometryPublisher(this)) {
        m_thumbnailPool.setMaxThreadCount(2);
        m_previewTimer.setSingleShot(true);
        m_previewTimer.setInterval(100);
        connect(&m_previewTimer, &QTimer::timeout, this, &WindowObserver::publishDesktopPreview);
    }
    ~WindowObserver() override {
        m_thumbnailPool.clear();
        m_thumbnailPool.waitForDone(5000);
        m_object.reset();
        if (m_sync) wl_callback_destroy(m_sync);
        if (m_registry) wl_registry_destroy(m_registry);
    }
    void start() {
        const auto native = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        if (!native) { publish(); return; }
        m_minimizeGeometry->start(native->display());
        m_registry = wl_display_get_registry(native->display());
        static const wl_registry_listener registryListener = {
            [](void *data, wl_registry *, uint32_t name, const char *interface, uint32_t) {
                auto self = static_cast<WindowObserver *>(data);
                if (QByteArray(interface) == "org_kde_plasma_window_management") self->m_global = name;
            },
            [](void *data, wl_registry *, uint32_t name) {
                auto self = static_cast<WindowObserver *>(data);
                if (self->m_global == name) {
                    self->m_available = false;
                    self->publish();
                }
            }};
        wl_registry_add_listener(m_registry, &registryListener, this);
        m_sync = wl_display_sync(native->display());
        static const wl_callback_listener syncListener = {
            [](void *data, wl_callback *callback, uint32_t) {
                auto self = static_cast<WindowObserver *>(data);
                wl_callback_destroy(callback);
                self->m_sync = nullptr;
                if (!self->m_global) { self->publish(); return; }
                QQmlComponent component(&self->m_engine,
                    QUrl(QStringLiteral("qrc:/adapters/kde/window-state/PunchiWindowModels.qml")));
                self->m_object.reset(component.create());
                self->m_model = self->m_object ? qobject_cast<QAbstractItemModel *>(
                    self->m_object->property("allTasks").value<QObject *>()) : nullptr;
                self->m_visibleModel = self->m_object ? qobject_cast<QAbstractItemModel *>(
                    self->m_object->property("visibleTasks").value<QObject *>()) : nullptr;
                self->m_currentModel = self->m_object ? qobject_cast<QAbstractItemModel *>(
                    self->m_object->property("currentDesktopTasks").value<QObject *>()) : nullptr;
                self->m_virtualDesktopInfo = self->m_object
                    ? self->m_object->property("virtualDesktopInfo").value<QObject *>() : nullptr;
                self->m_activityInfo = self->m_object
                    ? self->m_object->property("activityInfo").value<QObject *>() : nullptr;
                if (!self->m_model || !self->m_model->roleNames().values().contains("AppId")
                    || !self->m_model->roleNames().values().contains("IsWindow")) {
                    qWarning() << "KDE task model unavailable";
                    self->publish();
                    return;
                }
                const auto update = [self]() { self->schedule(); };
                for (auto *model : {self->m_model, self->m_visibleModel, self->m_currentModel}) {
                    if (!model) continue;
                    connect(model, &QAbstractItemModel::rowsInserted, self, update);
                    connect(model, &QAbstractItemModel::rowsRemoved, self, update);
                    connect(model, &QAbstractItemModel::rowsMoved, self, update);
                    connect(model, &QAbstractItemModel::dataChanged, self, update);
                    connect(model, &QAbstractItemModel::modelReset, self, update);
                }
                if (self->m_virtualDesktopInfo) {
                    for (const auto *signal : {"numberOfDesktopsChanged()", "desktopIdsChanged()",
                            "desktopNamesChanged()", "currentDesktopChanged()"}) {
                        const int signalIndex = self->m_virtualDesktopInfo->metaObject()->indexOfSignal(signal);
                        if (signalIndex >= 0) QObject::connect(self->m_virtualDesktopInfo,
                            self->m_virtualDesktopInfo->metaObject()->method(signalIndex), self,
                            self->metaObject()->method(self->metaObject()->indexOfSlot("schedule()")));
                    }
                }
                if (self->m_activityInfo) {
                    for (const auto *signal : {"currentActivityChanged()", "numberOfRunningActivitiesChanged()",
                            "namesOfRunningActivitiesChanged()"}) {
                        const int signalIndex = self->m_activityInfo->metaObject()->indexOfSignal(signal);
                        if (signalIndex >= 0) QObject::connect(self->m_activityInfo,
                            self->m_activityInfo->metaObject()->method(signalIndex), self,
                            self->metaObject()->method(self->metaObject()->indexOfSlot("schedule()")));
                    }
                }
                connect(KWindowSystem::self(), &KWindowSystem::showingDesktopChanged, self, update);
                self->m_available = true;
                self->publish();
            }};
        wl_callback_add_listener(m_sync, &syncListener, this);
        wl_display_flush(native->display());
    }
    void dispatch(const QJsonObject &request) {
        if (request.value(QStringLiteral("type")).toString() == QLatin1String("desktop-preview")) {
            const int generation = request.value(QStringLiteral("generation")).toInt(-1);
            if (generation < 0)
                return;
            m_previewTimer.stop();
            m_previewGeneration = generation;
            m_previousPreview.clear();
            publishDesktopPreview();
            return;
        }
        if (request.value(QStringLiteral("type")).toString() == QLatin1String("window-group")) {
            const int generation = request.value(QStringLiteral("generation")).toInt(-1);
            const QString desktopId = normalizedApplicationId(
                request.value(QStringLiteral("desktopId")).toString());
            if (generation < 0)
                return;
            m_groupGeneration = generation;
            m_groupDesktopId = generation > 0 ? desktopId : QString();
            m_previousGroup.clear();
            if (generation > 0)
                publishWindowGroup();
            return;
        }
        if (request.value(QStringLiteral("type")).toString() == QLatin1String("minimize-geometry")) {
            m_minimizeGeometry->updateScreen(request.value(QStringLiteral("screen")).toString(),
                request.value(QStringLiteral("entries")).toArray().toVariantList(),
                request.value(QStringLiteral("removed")).toArray().toVariantList(),
                request.value(QStringLiteral("vertical")).toBool());
            return;
        }
        if (request.value(QStringLiteral("type")).toString() == QLatin1String("thumbnail")) {
            const ThumbnailCapturePlan plan = prepareThumbnailRequest(m_model, m_available, request);
            if (!plan.valid) {
                qWarning() << "punchi-window-state: ignored an invalid thumbnail command";
                return;
            }
            if (!plan.immediateReply.isEmpty()) {
                send(QJsonDocument(plan.immediateReply).toJson(QJsonDocument::Compact) + '\n');
                return;
            }
            if (m_activeThumbnails >= 4) {
                QJsonObject busy{{QStringLiteral("version"), 1},
                    {QStringLiteral("type"), QStringLiteral("thumbnail-result")},
                    {QStringLiteral("requestId"), request.value(QStringLiteral("requestId")).toInt()},
                    {QStringLiteral("desktopId"), request.value(QStringLiteral("desktopId")).toString()},
                    {QStringLiteral("status"), QStringLiteral("unavailable")}};
                if (request.contains(QStringLiteral("winId")))
                    busy.insert(QStringLiteral("winId"), request.value(QStringLiteral("winId")).toString().trimmed());
                send(QJsonDocument(busy).toJson(QJsonDocument::Compact) + '\n');
                return;
            }
            ++m_activeThumbnails;
            QPointer<WindowObserver> self(this);
            m_thumbnailPool.start([self, plan]() {
                const QJsonObject reply = executeThumbnailCapture(plan);
                if (!self) return;
                QMetaObject::invokeMethod(self.data(), [self, reply]() {
                    if (!self) return;
                    if (self->m_activeThumbnails > 0) --self->m_activeThumbnails;
                    if (!reply.isEmpty())
                        self->send(QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n');
                }, Qt::QueuedConnection);
            });
            return;
        }
        const auto desktops = m_virtualDesktopInfo
            ? m_virtualDesktopInfo->property("desktopIds").toList() : QVariantList();
        const QJsonObject reply = request.value(QStringLiteral("type")).toString() == QLatin1String("window-action")
            ? windowActionRequest(m_model, m_available, desktops, request)
            : activateWindowRequest(m_model, m_available, request);
        if (reply.isEmpty()) {
            // A command from a newer shell must not kill the window backend;
            // the provider stays available and the caller times out its request.
            qWarning() << "punchi-window-state: ignored an invalid command";
            return;
        }
        send(QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n');
    }
private:
    void send(const QByteArray &message) {
        if (std::fwrite(message.constData(), 1, message.size(), stdout) != size_t(message.size())) QCoreApplication::quit();
        std::fflush(stdout);
    }
private slots:
    void schedule() {
        if (m_pending) return;
        m_pending = true;
        // Plasma settles newly created-window positions before deciding overlap.
        QTimer::singleShot(10, this, [this]() { m_pending = false; publish(); });
    }
private:
    void publishDesktopPreview()
    {
        if (m_previewGeneration == 0)
            return;
        const bool ready = m_available && m_model && m_model->rowCount() <= 4096;
        const QString activity = m_activityInfo
            ? m_activityInfo->property("currentActivity").toString() : QString();
        const QJsonObject reply{
            {QStringLiteral("type"), QStringLiteral("desktop-preview")},
            {QStringLiteral("generation"), m_previewGeneration},
            {QStringLiteral("windows"), ready ? desktopPreviewWindows(*m_model, activity) : QJsonArray()},
        };
        const QByteArray snapshot = QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n';
        if (snapshot == m_previousPreview)
            return;
        m_previousPreview = snapshot;
        send(snapshot);
    }

    void publishWindowGroup()
    {
        if (m_groupGeneration == 0 || m_groupDesktopId.isEmpty())
            return;
        const bool ready = m_available && m_model && m_model->rowCount() <= 4096;
        const QString activity = m_activityInfo
            ? m_activityInfo->property("currentActivity").toString() : QString();
        const QJsonObject reply{
            {QStringLiteral("type"), QStringLiteral("window-group")},
            {QStringLiteral("generation"), m_groupGeneration},
            {QStringLiteral("desktopId"), m_groupDesktopId},
            {QStringLiteral("windows"), ready
                ? windowGroupSnapshot(m_model, m_groupDesktopId, activity) : QJsonArray()},
        };
        const QByteArray snapshot = QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n';
        if (snapshot == m_previousGroup)
            return;
        m_previousGroup = snapshot;
        send(snapshot);
    }

    void publish() {
        if (m_previewGeneration != 0 && !m_previewTimer.isActive())
            m_previewTimer.start();
        publishWindowGroup();
        const bool ready = m_available && m_model && m_model->rowCount() <= 4096;
        const QStringList ids = ready ? runningDesktopIds(*m_model) : QStringList();
        QMap<QString, QByteArray> iconPayloads;
        const QJsonArray applications = ready
            ? runningApplicationEntries(*m_model, &iconPayloads) : QJsonArray();
        const QStringList currentIds = ready && m_currentModel
            && m_currentModel->rowCount() <= 4096 ? runningDesktopIds(*m_currentModel) : QStringList();
        const QJsonArray activities = activitiesSnapshot(m_activityInfo, ready);
        auto object = QJsonDocument::fromJson(windowStateSnapshot(ready && ids.size() <= 1024, ids,
            windowVisibilitySnapshot(m_visibleModel, ready, ready && KWindowSystem::showingDesktop()),
            applications, currentIds.size() <= 1024 ? currentIds : QStringList(), activities)).object();
        if (ready && m_virtualDesktopInfo) {
            const auto actions = windowActionsSnapshot(m_model, ids.size() <= 1024,
                m_virtualDesktopInfo->property("desktopIds").toList(),
                m_virtualDesktopInfo->property("desktopNames").toStringList(),
                m_virtualDesktopInfo->property("currentDesktop"));
            object.insert(QStringLiteral("windowActions"), actions.value(QStringLiteral("applications")));
            object.insert(QStringLiteral("virtualDesktops"), actions.value(QStringLiteral("desktops")));
        }
        object.insert(QStringLiteral("activationAvailable"), ready && supportsWindowActivation(m_model));
        const QByteArray snapshot = QJsonDocument(object).toJson(QJsonDocument::Compact) + '\n';
        const bool snapshotChanged = snapshot != m_previous;
        if (snapshotChanged) {
            // Send the snapshot first so the receiver evicts retired tokens
            // before new app-icon payloads arrive against the 128-token cap.
            m_previous = snapshot;
            send(snapshot);
        }
        for (auto it = m_sentIconTokens.begin(); it != m_sentIconTokens.end();) {
            if (!iconPayloads.contains(*it)) it = m_sentIconTokens.erase(it);
            else ++it;
        }
        for (auto it = iconPayloads.cbegin(); it != iconPayloads.cend(); ++it) {
            if (m_sentIconTokens.contains(it.key())) continue;
            const QJsonObject iconMessage{
                {QStringLiteral("type"), QStringLiteral("app-icon")},
                {QStringLiteral("token"), it.key()},
                {QStringLiteral("mime"), QStringLiteral("image/png")},
                {QStringLiteral("data"), QString::fromLatin1(it.value().toBase64())},
            };
            send(QJsonDocument(iconMessage).toJson(QJsonDocument::Compact) + '\n');
            m_sentIconTokens.insert(it.key());
        }
        if (!snapshotChanged) return;
    }
    wl_registry *m_registry = nullptr;
    wl_callback *m_sync = nullptr;
    uint32_t m_global = 0;
    bool m_available = false;
    bool m_pending = false;
    QByteArray m_previous;
    QByteArray m_previousPreview;
    int m_previewGeneration = 0;
    QByteArray m_previousGroup;
    QString m_groupDesktopId;
    int m_groupGeneration = 0;
    QTimer m_previewTimer;
    QQmlEngine m_engine;
    std::unique_ptr<QObject> m_object;
    QAbstractItemModel *m_model = nullptr;
    QAbstractItemModel *m_visibleModel = nullptr;
    QAbstractItemModel *m_currentModel = nullptr;
    QObject *m_virtualDesktopInfo = nullptr;
    QObject *m_activityInfo = nullptr;
    MinimizeGeometryPublisher *m_minimizeGeometry = nullptr;
    QThreadPool m_thumbnailPool;
    int m_activeThumbnails = 0;
    QSet<QString> m_sentIconTokens;
};

int main(int argc, char **argv)
{
    if (argc == 2 && QByteArray(argv[1]) == "--restore-desktop-settings") {
        QCoreApplication app(argc, argv);
        app.setApplicationName(QStringLiteral("punchi-window-state"));
        return KWinMinimizeEffectController::restoreOwnedSettings() ? 0 : 1;
    }
    if (argc == 2 && QByteArray(argv[1]) == "--restore-radial-switcher") {
        QCoreApplication app(argc, argv);
        app.setApplicationName(QStringLiteral("punchi-window-state"));
        QString notice;
        const bool ok = KWinRadialSwitcherController::restoreOwnedForUninstall(&notice, true);
        if (!notice.isEmpty())
            fprintf(stderr, "%s\n", notice.toUtf8().constData());
        return ok ? 0 : 1;
    }
    if (argc == 2 && (QByteArray(argv[1]) == "--register" || QByteArray(argv[1]) == "--unregister")) {
        QCoreApplication app(argc, argv);
        return registerWindowBackend(QByteArray(argv[1]) == "--unregister");
    }
    if (argc != 1) return 2;
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("punchi-window-state"));
    app.setDesktopFileName(QStringLiteral("org.punchi.Shell.WindowState"));
    app.setQuitOnLastWindowClosed(false);
    WindowObserver observer(&app);
    WindowCommandReader commands([&](const QJsonObject &request) { observer.dispatch(request); }, &app);
    QTimer::singleShot(0, &observer, [&]() { observer.start(); });
    return app.exec();
}
#include "main.moc"
