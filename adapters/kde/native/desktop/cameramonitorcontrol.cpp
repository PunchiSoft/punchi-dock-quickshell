// SPDX-License-Identifier: GPL-3.0-or-later
#include "cameramonitorcontrol.h"

#include <QMetaObject>
#include <QSet>
#include <QVariantMap>

#include <algorithm>
#include <atomic>
#include <cstring>
#include <memory>
#include <mutex>
#include <unordered_map>

#ifdef PUNCHI_HAS_PIPEWIRE
#include <pipewire/pipewire.h>
#include <spa/utils/dict.h>
#endif

class CameraMonitorControl::Backend
{
public:
    explicit Backend(CameraMonitorControl *owner)
        : m_owner(owner)
        , m_alive(std::make_shared<std::atomic_bool>(true))
    {
    }

    ~Backend()
    {
        stop();
    }

    bool start()
    {
#ifdef PUNCHI_HAS_PIPEWIRE
        if (m_threadLoop)
            return true;
        m_alive = std::make_shared<std::atomic_bool>(true);

        pw_init(nullptr, nullptr);
        m_pwInitialized = true;

        m_threadLoop = pw_thread_loop_new("punchi-camera-monitor", nullptr);
        if (!m_threadLoop) {
            stop();
            return false;
        }

        m_context = pw_context_new(pw_thread_loop_get_loop(m_threadLoop), nullptr, 0);
        if (!m_context) {
            stop();
            return false;
        }

        m_core = pw_context_connect(m_context, nullptr, 0);
        if (!m_core) {
            stop();
            return false;
        }

        static const pw_core_events coreEvents = [] {
            pw_core_events events{};
            events.version = PW_VERSION_CORE_EVENTS;
            events.error = handleCoreError;
            return events;
        }();
        pw_core_add_listener(m_core, &m_coreListener, &coreEvents, this);

        m_registry = pw_core_get_registry(m_core, PW_VERSION_REGISTRY, 0);
        if (!m_registry) {
            stop();
            return false;
        }

        static const pw_registry_events registryEvents = [] {
            pw_registry_events events{};
            events.version = PW_VERSION_REGISTRY_EVENTS;
            events.global = handleGlobal;
            events.global_remove = handleGlobalRemove;
            return events;
        }();
        pw_registry_add_listener(m_registry, &m_registryListener, &registryEvents, this);

        m_connected = true;
        publishSnapshot();

        if (pw_thread_loop_start(m_threadLoop) < 0) {
            stop();
            return false;
        }
        m_loopStarted = true;
        return true;
#else
        return false;
#endif
    }

    void stop()
    {
        m_alive->store(false, std::memory_order_release);
#ifdef PUNCHI_HAS_PIPEWIRE
        if (m_threadLoop && m_loopStarted) {
            pw_thread_loop_stop(m_threadLoop);
            m_loopStarted = false;
        }

        destroyAllProxies();

        if (m_registry) {
            spa_hook_remove(&m_registryListener);
            pw_proxy_destroy(reinterpret_cast<pw_proxy *>(m_registry));
            m_registry = nullptr;
        }
        if (m_core) {
            spa_hook_remove(&m_coreListener);
            pw_core_disconnect(m_core);
            m_core = nullptr;
        }
        if (m_context) {
            pw_context_destroy(m_context);
            m_context = nullptr;
        }
        if (m_threadLoop) {
            pw_thread_loop_destroy(m_threadLoop);
            m_threadLoop = nullptr;
        }
        if (m_pwInitialized) {
            pw_deinit();
            m_pwInitialized = false;
        }
        m_connected = false;
        m_records.clear();
#endif
    }

private:
#ifdef PUNCHI_HAS_PIPEWIRE
    struct BoundNode {
        Backend *backend = nullptr;
        std::uint32_t id = 0;
        pw_node *node = nullptr;
        spa_hook nodeListener{};
        spa_hook proxyListener{};
    };

    static QString propString(const spa_dict *props, const char *key)
    {
        if (!props || !key)
            return {};
        const char *val = spa_dict_lookup(props, key);
        return val ? QString::fromUtf8(val) : QString();
    }

    static NodeState mapPwState(pw_node_state state)
    {
        switch (state) {
        case PW_NODE_STATE_RUNNING: return NodeState::Running;
        case PW_NODE_STATE_IDLE: return NodeState::Idle;
        case PW_NODE_STATE_SUSPENDED: return NodeState::Suspended;
        case PW_NODE_STATE_CREATING: return NodeState::Creating;
        case PW_NODE_STATE_ERROR:
        default: return NodeState::Error;
        }
    }

    void destroyAllProxies()
    {
        std::unordered_map<std::uint32_t, std::unique_ptr<BoundNode>> toDestroy;
        toDestroy.swap(m_boundNodes);
        for (auto &entry : toDestroy) {
            BoundNode *bn = entry.second.get();
            if (bn && bn->node) {
                spa_hook_remove(&bn->nodeListener);
                spa_hook_remove(&bn->proxyListener);
                pw_proxy_destroy(reinterpret_cast<pw_proxy *>(bn->node));
                bn->node = nullptr;
            }
        }
    }

    void removeBoundNode(std::uint32_t id)
    {
        auto it = m_boundNodes.find(id);
        if (it == m_boundNodes.end())
            return;
        auto bn = std::move(it->second);
        m_boundNodes.erase(it);
        if (bn && bn->node) {
            spa_hook_remove(&bn->nodeListener);
            spa_hook_remove(&bn->proxyListener);
            pw_proxy_destroy(reinterpret_cast<pw_proxy *>(bn->node));
            bn->node = nullptr;
        }
    }

    void publishSnapshot()
    {
        QList<NodeRecord> snapshot;
        snapshot.reserve(static_cast<qsizetype>(m_records.size()));
        for (const auto &entry : m_records)
            snapshot.append(entry.second);
        const bool connected = m_connected;
        CameraMonitorControl *ownerPtr = m_owner;
        std::shared_ptr<std::atomic_bool> alive = m_alive;
        if (!alive->load(std::memory_order_acquire))
            return;
        QMetaObject::invokeMethod(ownerPtr, [ownerPtr, alive, connected, snapshot]() {
            if (alive->load(std::memory_order_acquire) && ownerPtr->active())
                ownerPtr->applySnapshot(connected, snapshot);
        }, Qt::QueuedConnection);
    }

    static void handleCoreError(void *userData, uint32_t id, int, int, const char *)
    {
        auto *self = static_cast<Backend *>(userData);
        if (id == PW_ID_CORE) {
            self->m_connected = false;
            self->m_records.clear();
            self->publishSnapshot();
        }
    }

    static void handleNodeInfo(void *userData, const pw_node_info *info)
    {
        auto *bn = static_cast<BoundNode *>(userData);
        if (!bn || !bn->backend || !info)
            return;
        auto *self = bn->backend;
        auto it = self->m_records.find(bn->id);
        if (it == self->m_records.end())
            return;
        NodeRecord &rec = it->second;
        rec.state = mapPwState(info->state);
        if (info->props) {
            const QString desc = propString(info->props, PW_KEY_NODE_DESCRIPTION);
            const QString nick = propString(info->props, PW_KEY_NODE_NICK);
            const QString name = propString(info->props, PW_KEY_NODE_NAME);
            const QString appName = propString(info->props, PW_KEY_APP_NAME);
            if (!nick.isEmpty())
                rec.description = sanitizeLabel(nick);
            else if (!desc.isEmpty())
                rec.description = sanitizeLabel(desc);
            if (!name.isEmpty())
                rec.name = sanitizeLabel(name);
            if (!appName.isEmpty())
                rec.appName = sanitizeLabel(appName);
        }
        self->publishSnapshot();
    }

    static void handleProxyDestroy(void *userData)
    {
        auto *bn = static_cast<BoundNode *>(userData);
        if (!bn)
            return;
        spa_hook_remove(&bn->nodeListener);
        spa_hook_remove(&bn->proxyListener);
        bn->node = nullptr;
    }

    static void handleGlobal(void *userData, uint32_t id, uint32_t, const char *type,
                             uint32_t, const spa_dict *props)
    {
        auto *self = static_cast<Backend *>(userData);
        if (!self || !type || !props || std::strcmp(type, PW_TYPE_INTERFACE_Node) != 0)
            return;
        if (self->m_records.size() >= static_cast<std::size_t>(kMaxEntries * 2))
            return;

        const QString mediaClass = propString(props, PW_KEY_MEDIA_CLASS);
        const QString mediaRole = propString(props, PW_KEY_MEDIA_ROLE);
        const bool isCamera = isCameraMediaClass(mediaClass, mediaRole);
        const bool isClient = !isCamera && isVideoInputClientClass(mediaClass, mediaRole);
        if (!isCamera && !isClient)
            return;

        NodeRecord rec;
        rec.id = id;
        rec.isCameraSource = isCamera;
        rec.isVideoClient = isClient;
        rec.name = sanitizeLabel(propString(props, PW_KEY_NODE_NAME));
        const QString nick = propString(props, PW_KEY_NODE_NICK);
        const QString desc = propString(props, PW_KEY_NODE_DESCRIPTION);
        rec.description = sanitizeLabel(!nick.isEmpty() ? nick : desc);
        rec.appName = sanitizeLabel(propString(props, PW_KEY_APP_NAME));
        rec.state = NodeState::Suspended;
        self->m_records[id] = rec;

        auto *proxy = static_cast<pw_node *>(pw_registry_bind(
            self->m_registry, id, PW_TYPE_INTERFACE_Node, PW_VERSION_NODE, 0));
        if (proxy) {
            auto bn = std::make_unique<BoundNode>();
            bn->backend = self;
            bn->id = id;
            bn->node = proxy;

            static const pw_node_events nodeEvents = [] {
                pw_node_events events{};
                events.version = PW_VERSION_NODE_EVENTS;
                events.info = handleNodeInfo;
                return events;
            }();
            static const pw_proxy_events proxyEvents = [] {
                pw_proxy_events events{};
                events.version = PW_VERSION_PROXY_EVENTS;
                events.destroy = handleProxyDestroy;
                return events;
            }();

            pw_node_add_listener(proxy, &bn->nodeListener, &nodeEvents, bn.get());
            pw_proxy_add_listener(reinterpret_cast<pw_proxy *>(proxy),
                &bn->proxyListener, &proxyEvents, bn.get());
            self->m_boundNodes[id] = std::move(bn);
        }

        self->publishSnapshot();
    }

    static void handleGlobalRemove(void *userData, uint32_t id)
    {
        auto *self = static_cast<Backend *>(userData);
        if (!self)
            return;
        const bool erased = self->m_records.erase(id) > 0;
        self->removeBoundNode(id);
        if (erased)
            self->publishSnapshot();
    }

    pw_thread_loop *m_threadLoop = nullptr;
    pw_context *m_context = nullptr;
    pw_core *m_core = nullptr;
    pw_registry *m_registry = nullptr;
    spa_hook m_coreListener{};
    spa_hook m_registryListener{};
    bool m_pwInitialized = false;
    bool m_loopStarted = false;
    bool m_connected = false;
    std::unordered_map<std::uint32_t, NodeRecord> m_records;
    std::unordered_map<std::uint32_t, std::unique_ptr<BoundNode>> m_boundNodes;
#endif

    CameraMonitorControl *m_owner = nullptr;
    std::shared_ptr<std::atomic_bool> m_alive;
};

CameraMonitorControl::CameraMonitorControl(QObject *parent)
    : QObject(parent)
    , m_backend(std::make_unique<Backend>(this))
{
}

CameraMonitorControl::~CameraMonitorControl()
{
    if (m_backend)
        m_backend->stop();
}

void CameraMonitorControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active) {
        if (!m_backend->start())
            applySnapshot(false, {});
    } else {
        m_backend->stop();
        applySnapshot(false, {});
    }
}

bool CameraMonitorControl::isCameraMediaClass(const QString &mediaClass, const QString &mediaRole)
{
    if (mediaRole.compare(QLatin1String("Screen"), Qt::CaseInsensitive) == 0)
        return false;
    return mediaClass.compare(QLatin1String("Video/Source"), Qt::CaseInsensitive) == 0;
}

bool CameraMonitorControl::isVideoInputClientClass(const QString &mediaClass, const QString &mediaRole)
{
    if (mediaRole.compare(QLatin1String("Screen"), Qt::CaseInsensitive) == 0)
        return false;
    return mediaClass.compare(QLatin1String("Stream/Input/Video"), Qt::CaseInsensitive) == 0;
}

QString CameraMonitorControl::sanitizeLabel(const QString &raw, int maxLen)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (out.size() >= maxLen)
            break;
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            continue;
        out.append(ch);
    }
    return out.trimmed();
}

QString CameraMonitorControl::stateKeyFor(NodeState state)
{
    switch (state) {
    case NodeState::Running: return QStringLiteral("running");
    case NodeState::Idle: return QStringLiteral("idle");
    case NodeState::Suspended: return QStringLiteral("suspended");
    case NodeState::Creating: return QStringLiteral("creating");
    case NodeState::Error:
    default: return QStringLiteral("error");
    }
}

QString CameraMonitorControl::stateTextFor(NodeState state)
{
    switch (state) {
    case NodeState::Running: return tr("In use");
    case NodeState::Idle: return tr("Idle");
    case NodeState::Suspended: return tr("Standby");
    case NodeState::Creating: return tr("Starting…");
    case NodeState::Error:
    default: return tr("Unavailable");
    }
}

void CameraMonitorControl::applySnapshot(bool available, const QList<NodeRecord> &records)
{
    QList<NodeRecord> sorted = records;
    std::sort(sorted.begin(), sorted.end(), [](const NodeRecord &a, const NodeRecord &b) {
        return a.id < b.id;
    });

    QVariantList cameras;
    QVariantList apps;
    QSet<QString> seenApps;
    int activeCameras = 0;

    if (available) {
        for (const NodeRecord &rec : std::as_const(sorted)) {
            if (rec.isCameraSource && cameras.size() < kMaxEntries) {
                const bool running = rec.state == NodeState::Running;
                if (running)
                    ++activeCameras;
                const QString display = !rec.description.isEmpty()
                    ? rec.description
                    : (!rec.name.isEmpty() ? rec.name : tr("Camera %1").arg(rec.id));
                QVariantMap cam;
                cam.insert(QStringLiteral("id"), static_cast<qulonglong>(rec.id));
                cam.insert(QStringLiteral("name"), display);
                cam.insert(QStringLiteral("stateKey"), stateKeyFor(rec.state));
                cam.insert(QStringLiteral("stateText"), stateTextFor(rec.state));
                cam.insert(QStringLiteral("inUse"), running);
                cameras.append(cam);
            } else if (rec.isVideoClient && rec.state == NodeState::Running
                       && apps.size() < kMaxEntries) {
                const QString appLabel = !rec.appName.isEmpty()
                    ? rec.appName
                    : (!rec.description.isEmpty() ? rec.description : rec.name);
                if (!appLabel.isEmpty() && !seenApps.contains(appLabel)) {
                    seenApps.insert(appLabel);
                    QVariantMap app;
                    app.insert(QStringLiteral("id"), static_cast<qulonglong>(rec.id));
                    app.insert(QStringLiteral("name"), appLabel);
                    apps.append(app);
                }
            }
        }
    }

    QString status;
    if (!available) {
        status = tr("Camera monitor unavailable");
    } else if (cameras.isEmpty()) {
        status = tr("No cameras detected");
    } else if (activeCameras > 0) {
        if (activeCameras == 1) {
            QString activeName;
            for (const QVariant &v : std::as_const(cameras)) {
                const QVariantMap m = v.toMap();
                if (m.value(QStringLiteral("inUse")).toBool()) {
                    activeName = m.value(QStringLiteral("name")).toString();
                    break;
                }
            }
            status = !activeName.isEmpty()
                ? tr("%1 in use").arg(activeName)
                : tr("Camera in use");
        } else {
            status = tr("%1 cameras in use").arg(activeCameras);
        }
    } else if (cameras.size() == 1) {
        status = tr("%1 · Idle").arg(cameras.first().toMap().value(QStringLiteral("name")).toString());
    } else {
        status = tr("%1 cameras · Idle").arg(cameras.size());
    }

    if (m_available == available && m_activeCameraCount == activeCameras
        && m_cameras == cameras && m_activeApps == apps && m_statusText == status) {
        return;
    }

    m_available = available;
    m_activeCameraCount = activeCameras;
    m_cameras = std::move(cameras);
    m_activeApps = std::move(apps);
    m_statusText = std::move(status);
    emit stateChanged();
}
