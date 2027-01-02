// SPDX-License-Identifier: GPL-3.0-or-later
#include "audiodeviceobserver.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QMetaObject>

#include <algorithm>
#include <atomic>
#include <cstring>
#include <unordered_map>
#include <utility>

#ifdef PUNCHI_HAS_PIPEWIRE
#include <pipewire/extensions/metadata.h>
#include <pipewire/pipewire.h>
#include <spa/param/profile.h>
#include <spa/param/route.h>
#include <spa/pod/iter.h>
#include <spa/pod/parser.h>
#include <spa/utils/dict.h>
#endif

namespace {

QString safeShort(const QString &raw, int maxLen = 160)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            continue;
        out.append(ch);
        if (out.size() >= maxLen)
            break;
    }
    return out.trimmed();
}

} // namespace

class AudioDeviceObserver::Backend
{
public:
    explicit Backend(AudioDeviceObserver *owner)
        : m_owner(owner)
        , m_alive(std::make_shared<std::atomic_bool>(true))
    {}

    ~Backend()
    {
        stop();
    }

    bool start()
    {
#ifdef PUNCHI_HAS_PIPEWIRE
        if (m_connected)
            return true;
        m_alive->store(true, std::memory_order_release);
        if (!m_pwInitialized) {
            pw_init(nullptr, nullptr);
            m_pwInitialized = true;
        }
        m_threadLoop = pw_thread_loop_new("punchi-audio-obs", nullptr);
        if (!m_threadLoop)
            return false;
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
            events.done = [](void *data, std::uint32_t id, int seq) {
                auto *self = static_cast<Backend *>(data);
                if (!self || id != PW_ID_CORE || seq != self->m_fence)
                    return;
                self->m_fence = -1;
                if (self->m_enumerating) {
                    self->m_enumerating = false;
                    self->scheduleSnapshot();
                    return;
                }
                const bool bump = self->m_initial;
                self->m_initial = false;
                self->publishSnapshot(bump);
            };
            events.error = &Backend::handleCoreError;
            return events;
        }();
        pw_core_add_listener(m_core, &m_coreListener, &coreEvents, this);

        m_registry = pw_core_get_registry(m_core, PW_VERSION_REGISTRY, 0);
        if (!m_registry) {
            stop();
            return false;
        }
        static const pw_registry_events regEvents = [] {
            pw_registry_events events{};
            events.version = PW_VERSION_REGISTRY_EVENTS;
            events.global = &Backend::handleGlobal;
            events.global_remove = &Backend::handleGlobalRemove;
            return events;
        }();
        pw_registry_add_listener(m_registry, &m_registryListener, &regEvents, this);

        m_fence = -1;
        m_initial = true;
        m_enumerating = true;
        m_connected = true;
        scheduleSnapshot();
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
        m_defaultSink.clear();
#endif
    }

private:
#ifdef PUNCHI_HAS_PIPEWIRE
    struct BoundDevice {
        Backend *backend = nullptr;
        std::uint32_t id = 0;
        pw_device *proxy = nullptr;
        spa_hook listener{};
        QString deviceName;
        QString deviceDescription;
        QString deviceBus;
        std::int32_t activeProfileIndex = -1;
        QString activeProfileName;
        QHash<std::uint32_t, RouteRecord> enumRoutes;
        QHash<std::uint32_t, RouteRecord> activeRoutes;
    };

    struct BoundMetadata {
        Backend *backend = nullptr;
        std::uint32_t id = 0;
        pw_metadata *proxy = nullptr;
        spa_hook listener{};
    };

    static QString propString(const spa_dict *props, const char *key)
    {
        if (!props || !key)
            return {};
        const char *val = spa_dict_lookup(props, key);
        return val ? QString::fromUtf8(val) : QString();
    }

    static QString availabilityString(std::uint32_t avail)
    {
        switch (avail) {
        case SPA_PARAM_AVAILABILITY_yes: return QStringLiteral("yes");
        case SPA_PARAM_AVAILABILITY_no: return QStringLiteral("no");
        default: return QStringLiteral("unknown");
        }
    }

    static void parseRouteInfo(const spa_pod *infoPod, RouteRecord &rec)
    {
        if (!infoPod || infoPod->type != SPA_TYPE_Struct)
            return;
        spa_pod_parser parser;
        spa_pod_parser_pod(&parser, infoPod);
        spa_pod_frame frame;
        if (spa_pod_parser_push_struct(&parser, &frame) < 0)
            return;
        int32_t count = 0;
        if (spa_pod_parser_get_int(&parser, &count) < 0 || count <= 0 || count > 64) {
            spa_pod_parser_pop(&parser, &frame);
            return;
        }
        for (int32_t i = 0; i < count; ++i) {
            const char *k = nullptr;
            const char *v = nullptr;
            if (spa_pod_parser_get_string(&parser, &k) < 0
                || spa_pod_parser_get_string(&parser, &v) < 0) {
                break;
            }
            if (!k || !v)
                continue;
            const QString key = QString::fromUtf8(k);
            const QString val = QString::fromUtf8(v);
            if (key == QLatin1String("port.type"))
                rec.portType = val.toLower();
            else if (key == QLatin1String("device.icon_name") || key == QLatin1String("device.icon-name"))
                rec.iconName = safeShort(val, 80);
            else if (key == QLatin1String("device.product.name"))
                rec.productName = safeShort(val, 120);
        }
        spa_pod_parser_pop(&parser, &frame);
    }

    static void parseProfileParam(BoundDevice *dev, const spa_pod *param)
    {
        if (!dev || !param || !spa_pod_is_object(param))
            return;
        std::int32_t idx = -1;
        const char *name = nullptr;
        spa_pod_parse_object(param, SPA_TYPE_OBJECT_ParamProfile, nullptr,
            SPA_PARAM_PROFILE_index, SPA_POD_OPT_Int(&idx),
            SPA_PARAM_PROFILE_name, SPA_POD_OPT_String(&name));
        if (idx >= 0) {
            dev->activeProfileIndex = idx;
            dev->activeProfileName = name ? safeShort(QString::fromUtf8(name), 120) : QString();
            dev->backend->scheduleSnapshot();
        }
    }

    static void parseRouteParam(BoundDevice *dev, std::uint32_t paramId, const spa_pod *param)
    {
        if (!dev || !param || !spa_pod_is_object(param))
            return;
        if (paramId == SPA_PARAM_Profile) {
            parseProfileParam(dev, param);
            return;
        }
        const bool isActive = (paramId == SPA_PARAM_Route);
        std::uint32_t idx = 0;
        std::uint32_t dir = SPA_DIRECTION_INPUT;
        const char *name = nullptr;
        const char *desc = nullptr;
        std::uint32_t avail = SPA_PARAM_AVAILABILITY_unknown;
        const spa_pod *infoPod = nullptr;
        const spa_pod *devicesPod = nullptr;
        const spa_pod *profilesPod = nullptr;

        spa_pod_parse_object(param, SPA_TYPE_OBJECT_ParamRoute, nullptr,
            SPA_PARAM_ROUTE_index, SPA_POD_OPT_Int(&idx),
            SPA_PARAM_ROUTE_direction, SPA_POD_OPT_Id(&dir),
            SPA_PARAM_ROUTE_name, SPA_POD_OPT_String(&name),
            SPA_PARAM_ROUTE_description, SPA_POD_OPT_String(&desc),
            SPA_PARAM_ROUTE_available, SPA_POD_OPT_Id(&avail),
            SPA_PARAM_ROUTE_info, SPA_POD_OPT_Pod(&infoPod),
            SPA_PARAM_ROUTE_devices, SPA_POD_OPT_Pod(&devicesPod),
            SPA_PARAM_ROUTE_profiles, SPA_POD_OPT_Pod(&profilesPod));

        if (dir != SPA_DIRECTION_OUTPUT)
            return;

        RouteRecord rec;
        rec.deviceId = dev->id;
        rec.routeIndex = idx;
        rec.deviceName = dev->deviceName;
        rec.deviceDescription = dev->deviceDescription;
        rec.deviceBus = dev->deviceBus;
        rec.routeName = name ? safeShort(QString::fromUtf8(name), 120) : QString();
        rec.routeDescription = desc ? safeShort(QString::fromUtf8(desc), 120) : QString();
        rec.availability = availabilityString(avail);
        rec.active = isActive;
        if (devicesPod) {
            std::int32_t dvals[16] {};
            const uint32_t n = spa_pod_copy_array(devicesPod, SPA_TYPE_Int, dvals, 16);
            for (uint32_t i = 0; i < n; ++i)
                if (dvals[i] >= 0)
                    rec.profileDevices.append(static_cast<std::uint32_t>(dvals[i]));
        }
        if (profilesPod) {
            std::int32_t pvals[32] {};
            const uint32_t n = spa_pod_copy_array(profilesPod, SPA_TYPE_Int, pvals, 32);
            for (uint32_t i = 0; i < n; ++i)
                if (pvals[i] >= 0)
                    rec.profiles.append(static_cast<std::uint32_t>(pvals[i]));
        }
        parseRouteInfo(infoPod, rec);
        if (isActive)
            dev->activeRoutes.insert(idx, rec);
        else
            dev->enumRoutes.insert(idx, rec);
        dev->backend->scheduleSnapshot();
    }

    static void handleCoreError(void *data, std::uint32_t, int seq, int res, const char *)
    {
        auto *self = static_cast<Backend *>(data);
        Q_UNUSED(seq)
        if (res == -EPIPE || res == -ECONNRESET) {
            self->m_connected = false;
            QMetaObject::invokeMethod(self->m_owner, [alive = self->m_alive, owner = self->m_owner]() {
                if (alive->load(std::memory_order_acquire))
                    owner->disconnected();
            }, Qt::QueuedConnection);
        }
    }

    static void handleGlobal(void *data, std::uint32_t id, std::uint32_t, const char *type,
                             std::uint32_t, const spa_dict *props)
    {
        auto *self = static_cast<Backend *>(data);
        if (!self || !type || !props)
            return;
        if (std::strcmp(type, PW_TYPE_INTERFACE_Device) == 0) {
            const QString mc = propString(props, PW_KEY_MEDIA_CLASS);
            if (mc != QLatin1String("Audio/Device"))
                return;
            self->bindDevice(id, props);
        } else if (std::strcmp(type, PW_TYPE_INTERFACE_Metadata) == 0) {
            const QString mname = propString(props, "metadata.name");
            if (mname == QLatin1String("default"))
                self->bindMetadata(id);
        }
    }

    static void handleGlobalRemove(void *data, std::uint32_t id)
    {
        auto *self = static_cast<Backend *>(data);
        if (!self)
            return;
        auto dit = self->m_devices.find(id);
        if (dit != self->m_devices.end()) {
            destroyDevice(dit->second.get());
            self->m_devices.erase(dit);
            self->scheduleSnapshot();
            return;
        }
        auto mit = self->m_metadata.find(id);
        if (mit != self->m_metadata.end()) {
            destroyMetadata(mit->second.get());
            self->m_metadata.erase(mit);
            self->m_defaultSink.clear();
            self->m_initial = true;
            self->scheduleSnapshot();
        }
    }

    void bindDevice(std::uint32_t id, const spa_dict *props)
    {
        if (m_devices.count(id) > 0 || m_devices.size() >= 32)
            return;
        auto *proxy = static_cast<pw_device *>(
            pw_registry_bind(m_registry, id, PW_TYPE_INTERFACE_Device, PW_VERSION_DEVICE, 0));
        if (!proxy)
            return;
        auto dev = std::make_unique<BoundDevice>();
        dev->backend = this;
        dev->id = id;
        dev->proxy = proxy;
        dev->deviceName = safeShort(propString(props, PW_KEY_DEVICE_NAME), 160);
        dev->deviceDescription = safeShort(propString(props, PW_KEY_DEVICE_DESCRIPTION), 160);
        dev->deviceBus = safeShort(propString(props, PW_KEY_DEVICE_BUS).toLower(), 32);

        static const pw_device_events devEvents = [] {
            pw_device_events events{};
            events.version = PW_VERSION_DEVICE_EVENTS;
            events.info = [](void *data, const pw_device_info *info) {
                auto *d = static_cast<BoundDevice *>(data);
                if (!d || !info)
                    return;
                if (info->change_mask & PW_DEVICE_CHANGE_MASK_PROPS && info->props) {
                    const QString name = propString(info->props, PW_KEY_DEVICE_NAME);
                    const QString desc = propString(info->props, PW_KEY_DEVICE_DESCRIPTION);
                    const QString bus = propString(info->props, PW_KEY_DEVICE_BUS).toLower();
                    if (!name.isEmpty()) d->deviceName = safeShort(name, 160);
                    if (!desc.isEmpty()) d->deviceDescription = safeShort(desc, 160);
                    if (!bus.isEmpty()) d->deviceBus = safeShort(bus, 32);
                }
                if (info->change_mask & PW_DEVICE_CHANGE_MASK_PARAMS) {
                    d->backend->m_enumerating = true;
                    d->backend->scheduleSnapshot();
                    d->activeProfileIndex = -1;
                    d->activeProfileName.clear();
                    d->enumRoutes.clear();
                    d->activeRoutes.clear();
                    pw_device_enum_params(d->proxy, 0, SPA_PARAM_Profile, 0, UINT32_MAX, nullptr);
                    pw_device_enum_params(d->proxy, 0, SPA_PARAM_EnumRoute, 0, UINT32_MAX, nullptr);
                    pw_device_enum_params(d->proxy, 0, SPA_PARAM_Route, 0, UINT32_MAX, nullptr);
                }
            };
            events.param = [](void *data, int, std::uint32_t paramId, std::uint32_t,
                              std::uint32_t, const spa_pod *param) {
                parseRouteParam(static_cast<BoundDevice *>(data), paramId, param);
            };
            return events;
        }();
        pw_device_add_listener(proxy, &dev->listener, &devEvents, dev.get());

        m_enumerating = true;
        scheduleSnapshot();
        std::uint32_t params[] = { SPA_PARAM_Profile, SPA_PARAM_EnumRoute, SPA_PARAM_Route };
        pw_device_subscribe_params(proxy, params, 3);

        m_devices.emplace(id, std::move(dev));
    }

    void bindMetadata(std::uint32_t id)
    {
        if (m_metadata.count(id) > 0 || m_metadata.size() >= 4)
            return;
        auto *proxy = static_cast<pw_metadata *>(
            pw_registry_bind(m_registry, id, PW_TYPE_INTERFACE_Metadata, PW_VERSION_METADATA, 0));
        if (!proxy)
            return;
        auto meta = std::make_unique<BoundMetadata>();
        meta->backend = this;
        meta->id = id;
        meta->proxy = proxy;
        static const pw_metadata_events metaEvents = [] {
            pw_metadata_events events{};
            events.version = PW_VERSION_METADATA_EVENTS;
            events.property = [](void *data, std::uint32_t subject, const char *key,
                                 const char *, const char *value) -> int {
                auto *m = static_cast<BoundMetadata *>(data);
                if (!m || subject != 0 || !key)
                    return 0;
                const QString k = QString::fromUtf8(key);
                const QString v = value ? AudioDeviceObserver::extractMetadataNodeName(QString::fromUtf8(value)) : QString();
                if (k == QLatin1String("default.audio.sink")) {
                    if (m->backend->m_defaultSink != v) {
                        m->backend->m_defaultSink = v;
                        m->backend->scheduleSnapshot();
                    }
                }
                return 0;
            };
            return events;
        }();
        pw_metadata_add_listener(proxy, &meta->listener, &metaEvents, meta.get());
        m_metadata.emplace(id, std::move(meta));
    }

    static void destroyDevice(BoundDevice *dev)
    {
        if (!dev || !dev->proxy)
            return;
        spa_hook_remove(&dev->listener);
        pw_proxy_destroy(reinterpret_cast<pw_proxy *>(dev->proxy));
        dev->proxy = nullptr;
    }

    static void destroyMetadata(BoundMetadata *meta)
    {
        if (!meta || !meta->proxy)
            return;
        spa_hook_remove(&meta->listener);
        pw_proxy_destroy(reinterpret_cast<pw_proxy *>(meta->proxy));
        meta->proxy = nullptr;
    }

    void destroyAllProxies()
    {
        for (auto &pair : m_devices)
            destroyDevice(pair.second.get());
        m_devices.clear();
        for (auto &pair : m_metadata)
            destroyMetadata(pair.second.get());
        m_metadata.clear();
    }

    // Only the PipeWire loop touches the registry after start. A second
    // round trip covers requests issued by registry and device callbacks.
    int m_fence = -1;
    bool m_initial = true;
    bool m_enumerating = false;

    void scheduleSnapshot()
    {
        if (m_connected && m_fence < 0)
            m_fence = pw_core_sync(m_core, PW_ID_CORE, 0);
    }

    void publishSnapshot(bool bumpGeneration)
    {
        QList<RouteRecord> merged;
        for (const auto &pair : m_devices) {
            const auto *dev = pair.second.get();
            for (auto it = dev->enumRoutes.cbegin(); it != dev->enumRoutes.cend(); ++it) {
                RouteRecord rec = it.value();
                if (!routeMatchesActiveProfile(dev->activeProfileIndex, rec.profiles))
                    continue;
                rec.activeProfileName = dev->activeProfileName;
                if (dev->activeRoutes.contains(it.key())) {
                    const RouteRecord active = dev->activeRoutes.value(it.key());
                    rec.active = true;
                    if (rec.productName.isEmpty()) rec.productName = active.productName;
                    if (rec.portType.isEmpty()) rec.portType = active.portType;
                    if (rec.iconName.isEmpty()) rec.iconName = active.iconName;
                }
                const QString transport = classifyTransport(
                    rec.portType, rec.deviceBus, rec.routeName, rec.deviceName);
                rec.handsFree = (transport == QLatin1String("bluetooth"))
                    && isHandsFreeRoute(rec.routeName, rec.activeProfileName, rec.iconName);
                if (isPhysicalRouteCandidate(rec))
                    merged.append(rec);
            }
        }
        const bool avail = m_connected;
        const QString defSink = m_defaultSink;
        auto alive = m_alive;
        auto *owner = m_owner;
        QMetaObject::invokeMethod(owner, [alive, owner, avail, merged, defSink, bumpGeneration]() {
            if (!alive->load(std::memory_order_acquire))
                return;
            owner->applySnapshot(avail, merged, defSink, bumpGeneration);
        }, Qt::QueuedConnection);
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
    std::unordered_map<std::uint32_t, std::unique_ptr<BoundDevice>> m_devices;
    std::unordered_map<std::uint32_t, std::unique_ptr<BoundMetadata>> m_metadata;
    QString m_defaultSink;
#endif
    AudioDeviceObserver *m_owner = nullptr;
    std::shared_ptr<std::atomic_bool> m_alive;
};

AudioDeviceObserver::AudioDeviceObserver(QObject *parent)
    : QObject(parent)
    , m_backend(std::make_unique<Backend>(this))
{
    m_retry.setSingleShot(true);
    connect(&m_retry, &QTimer::timeout, this, &AudioDeviceObserver::connectBackend);
}

AudioDeviceObserver::~AudioDeviceObserver()
{
    m_backend->stop();
}

void AudioDeviceObserver::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    m_retry.stop();
    m_failures = 0;
    if (active) {
        connectBackend();
    } else {
        m_backend->stop();
        applySnapshot(false, {}, {}, true);
    }
}

void AudioDeviceObserver::connectBackend()
{
    if (m_active && !m_backend->start())
        disconnected();
}

void AudioDeviceObserver::disconnected()
{
    m_backend->stop();
    applySnapshot(false, {}, {}, true);
#ifdef PUNCHI_HAS_PIPEWIRE
    if (m_active && m_failures < 7)
        m_retry.start(250 << m_failures++);
#endif
}

QString AudioDeviceObserver::sanitizeText(const QString &raw, int maxLen)
{
    return safeShort(raw, maxLen);
}

QString AudioDeviceObserver::classifyTransport(const QString &portType,
                                               const QString &deviceBus,
                                               const QString &routeName,
                                               const QString &deviceName)
{
    const QString pt = portType.trimmed().toLower();
    const QString bus = deviceBus.trimmed().toLower();
    const QString rn = routeName.trimmed().toLower();
    const QString dn = deviceName.trimmed().toLower();

    if (bus == QLatin1String("bluetooth") || dn.startsWith(QLatin1String("bluez_"))
        || pt == QLatin1String("bluetooth")) {
        return QStringLiteral("bluetooth");
    }
    if (pt == QLatin1String("hdmi") || pt == QLatin1String("displayport")
        || rn.contains(QLatin1String("hdmi")) || rn.contains(QLatin1String("displayport"))) {
        return QStringLiteral("hdmi");
    }
    if (bus == QLatin1String("usb") || dn.contains(QLatin1String(".usb-")))
        return QStringLiteral("usb");
    if (pt == QLatin1String("headphones") || pt == QLatin1String("headset")
        || rn.contains(QLatin1String("headphone")) || rn.contains(QLatin1String("headset"))) {
        return QStringLiteral("jack");
    }
    if (pt == QLatin1String("speaker") || rn.contains(QLatin1String("speaker")))
        return QStringLiteral("speaker");
    return QStringLiteral("unknown");
}

QString AudioDeviceObserver::friendlyLabelFor(const RouteRecord &rec)
{
    const QString prod = safeShort(rec.productName, 80);
    const QString transport = classifyTransport(rec.portType, rec.deviceBus, rec.routeName, rec.deviceName);
    if (transport == QLatin1String("hdmi") && !prod.isEmpty())
        return prod;
    if (transport == QLatin1String("jack") || transport == QLatin1String("speaker")) {
        const QString desc = safeShort(rec.routeDescription, 80);
        if (!desc.isEmpty())
            return desc;
    }
    if (!prod.isEmpty())
        return prod;
    const QString ddesc = safeShort(rec.deviceDescription, 80);
    if (!ddesc.isEmpty())
        return ddesc;
    const QString rdesc = safeShort(rec.routeDescription, 80);
    if (!rdesc.isEmpty())
        return rdesc;
    return safeShort(rec.deviceName, 80);
}

QString AudioDeviceObserver::connectorLabelFor(const RouteRecord &rec)
{
    const QString rdesc = safeShort(rec.routeDescription, 60);
    if (!rdesc.isEmpty())
        return rdesc;
    const QString rn = safeShort(rec.routeName, 60);
    if (!rn.isEmpty())
        return rn;
    return safeShort(rec.deviceBus, 32);
}

QString AudioDeviceObserver::stableIdentityKey(const QString &deviceName, const QString &routeName)
{
    const QString d = safeShort(deviceName, 160);
    const QString r = safeShort(routeName, 120);
    if (d.isEmpty() || r.isEmpty())
        return {};
    return d + QStringLiteral("::") + r;
}

QString AudioDeviceObserver::extractMetadataNodeName(const QString &jsonValue)
{
    const QByteArray bytes = jsonValue.trimmed().toUtf8();
    if (bytes.isEmpty() || bytes.size() > 1024)
        return {};
    const QJsonDocument doc = QJsonDocument::fromJson(bytes);
    if (!doc.isObject())
        return {};
    const QString name = safeShort(doc.object().value(QStringLiteral("name")).toString(), 160);
    if (name.startsWith(QLatin1String("punchi.")))
        return {};
    return name;
}

bool AudioDeviceObserver::isPhysicalRouteCandidate(const RouteRecord &rec)
{
    if (rec.deviceName.isEmpty() || rec.routeName.isEmpty())
        return false;
    if (rec.deviceName.startsWith(QLatin1String("punchi."))
        || rec.deviceName.contains(QLatin1String("easyeffects"))
        || rec.deviceName.contains(QLatin1String("jamesdsp"))) {
        return false;
    }
    return true;
}

bool AudioDeviceObserver::isHandsFreeRoute(const QString &routeName,
                                           const QString &profileName,
                                           const QString &iconName)
{
    const QString combined = (routeName + QLatin1Char(' ') + profileName + QLatin1Char(' ') + iconName).toLower();
    return combined.contains(QLatin1String("headphone-hf"))
        || combined.contains(QLatin1String("headset-output"))
        || combined.contains(QLatin1String("handsfree"))
        || combined.contains(QLatin1String("hands-free"))
        || combined.contains(QLatin1String("headset-head-unit"))
        || combined.contains(QLatin1String("audio-headset-bluetooth"))
        || combined.contains(QLatin1String("hfp"))
        || combined.contains(QLatin1String("hsp"));
}

bool AudioDeviceObserver::routeMatchesActiveProfile(std::int32_t activeProfileIndex,
                                                    const QList<std::uint32_t> &routeProfiles)
{
    if (activeProfileIndex < 0 || routeProfiles.isEmpty())
        return true;
    return routeProfiles.contains(static_cast<std::uint32_t>(activeProfileIndex));
}

QVariantMap AudioDeviceObserver::recordToVariantMap(const RouteRecord &rec)
{
    const QString transport = classifyTransport(rec.portType, rec.deviceBus, rec.routeName, rec.deviceName);
    const QString key = stableIdentityKey(rec.deviceName, rec.routeName);
    const bool handsFree = (transport == QLatin1String("bluetooth"))
        && (rec.handsFree || isHandsFreeRoute(rec.routeName, rec.activeProfileName, rec.iconName));
    QVariantList profileDevs;
    for (std::uint32_t d : rec.profileDevices)
        profileDevs.append(d);

    return QVariantMap{
        {QStringLiteral("id"), key},
        {QStringLiteral("deviceId"), rec.deviceId},
        {QStringLiteral("routeIndex"), rec.routeIndex},
        {QStringLiteral("deviceName"), rec.deviceName},
        {QStringLiteral("deviceDescription"), rec.deviceDescription},
        {QStringLiteral("deviceBus"), rec.deviceBus},
        {QStringLiteral("routeName"), rec.routeName},
        {QStringLiteral("routeDescription"), rec.routeDescription},
        {QStringLiteral("portType"), rec.portType},
        {QStringLiteral("transport"), transport},
        {QStringLiteral("handsFree"), handsFree},
        {QStringLiteral("friendlyName"), friendlyLabelFor(rec)},
        {QStringLiteral("connector"), connectorLabelFor(rec)},
        {QStringLiteral("iconName"), rec.iconName},
        {QStringLiteral("productName"), rec.productName},
        {QStringLiteral("available"), rec.availability == QLatin1String("yes")},
        {QStringLiteral("availability"), rec.availability},
        {QStringLiteral("active"), rec.active},
        {QStringLiteral("ambiguous"), rec.ambiguous || key.isEmpty()},
        {QStringLiteral("profileDevices"), profileDevs}
    };
}

void AudioDeviceObserver::applySnapshot(bool available,
                                        const QList<RouteRecord> &records,
                                        const QString &defaultSink,
                                        bool bumpGeneration)
{
    if (bumpGeneration)
        ++m_generation;
    if (available)
        m_failures = 0;
    m_available = available;
    m_defaultSinkName = safeShort(defaultSink, 160);

    QVariantList out;
    const int limit = std::min(static_cast<int>(records.size()), kMaxRoutes);
    out.reserve(limit);
    for (int i = 0; i < limit; ++i) {
        if (isPhysicalRouteCandidate(records.at(i)))
            out.append(recordToVariantMap(records.at(i)));
    }
    m_routes = out;
    emit stateChanged();
}
