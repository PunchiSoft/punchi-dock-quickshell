// SPDX-License-Identifier: GPL-3.0-or-later
#include "minimizegeometry.h"
#include "taskidentity.h"

#include <KSycoca>
#include <QGuiApplication>
#include <QScreen>
#include <QVariantMap>
#include <QtGlobal>

#include <algorithm>
#include <cstring>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <utility>

#include <wayland-client.h>

#include "plasma-window-management-client.h"
#include "wlr-layer-shell-unstable-v1-client.h"

namespace {
void releaseOutput(wl_output *output)
{
    if (wl_output_get_version(output) >= WL_OUTPUT_RELEASE_SINCE_VERSION)
        wl_output_release(output);
    else
        wl_output_destroy(output);
}

// Output listener: only the connector name is needed; every output event must
// still have a callable member because libwayland dispatches the whole struct.
void outputGeometry(void *, wl_output *, int32_t, int32_t, int32_t, int32_t, int32_t,
    const char *, const char *, int32_t) {}
void outputMode(void *, wl_output *, uint32_t, int32_t, int32_t, int32_t) {}
void outputDone(void *, wl_output *) {}
void outputScale(void *, wl_output *, int32_t) {}
void outputDescription(void *, wl_output *, const char *) {}

// Window listener: the publisher only consumes app id, geometry and unmapped.
void windowTitle(void *, org_kde_plasma_window *, const char *) {}
void windowState(void *, org_kde_plasma_window *, uint32_t) {}
void windowVirtualDesktop(void *, org_kde_plasma_window *, int32_t) {}
void windowThemedIcon(void *, org_kde_plasma_window *, const char *) {}
void windowInitialState(void *, org_kde_plasma_window *) {}
void windowParent(void *, org_kde_plasma_window *, org_kde_plasma_window *) {}
void windowIconChanged(void *, org_kde_plasma_window *) {}
void windowPid(void *, org_kde_plasma_window *, uint32_t) {}
void windowVirtualDesktopEntered(void *, org_kde_plasma_window *, const char *) {}
void windowVirtualDesktopLeft(void *, org_kde_plasma_window *, const char *) {}
void windowApplicationMenu(void *, org_kde_plasma_window *, const char *, const char *) {}
void windowActivityEntered(void *, org_kde_plasma_window *, const char *) {}
void windowActivityLeft(void *, org_kde_plasma_window *, const char *) {}
void windowClientGeometry(void *, org_kde_plasma_window *, int32_t, int32_t, uint32_t,
    uint32_t) {}

void managementShowDesktop(void *, org_kde_plasma_window_management *, uint32_t) {}
void managementStackingOrder(void *, org_kde_plasma_window_management *, wl_array *) {}
void managementStackingUuid(void *, org_kde_plasma_window_management *, const char *) {}
void managementStackingDone(void *, org_kde_plasma_window_management *) {}
}

MinimizeGeometryPublisher::MinimizeGeometryPublisher(QObject *parent)
    : QObject(parent)
{
    // Window geometry can arrive before Qt knows the new screen layout, and the
    // dock sends nothing when its icons keep their place on the output.
    m_reapplyTimer.setSingleShot(true);
    m_reapplyTimer.setInterval(0);
    connect(&m_reapplyTimer, &QTimer::timeout, this, &MinimizeGeometryPublisher::reapply);
    const auto watch = [this](QScreen *screen) {
        connect(screen, &QScreen::geometryChanged, &m_reapplyTimer, qOverload<>(&QTimer::start));
        m_reapplyTimer.start();
    };
    for (auto *screen : QGuiApplication::screens())
        watch(screen);
    connect(qGuiApp, &QGuiApplication::screenAdded, this, watch);
    connect(qGuiApp, &QGuiApplication::screenRemoved, &m_reapplyTimer, qOverload<>(&QTimer::start));
    connect(KSycoca::self(), &KSycoca::databaseChanged, this,
        &MinimizeGeometryPublisher::refreshWindowIdentities);
}

MinimizeGeometryPublisher::~MinimizeGeometryPublisher()
{
    const auto markers = m_markers.values();
    for (auto *marker : markers)
        destroyMarker(marker);
    const auto windows = m_windows;
    for (auto *window : windows)
        removeWindow(window);
    for (auto *output : std::as_const(m_outputGlobals))
        releaseOutput(output);
    if (m_management)
        org_kde_plasma_window_management_destroy(m_management);
    if (m_registry)
        wl_registry_destroy(m_registry);
}

void MinimizeGeometryPublisher::start(wl_display *display)
{
    if (!display || m_registry)
        return;
    m_display = display;
    m_registry = wl_display_get_registry(display);
    static const wl_registry_listener registryListener = {
        &MinimizeGeometryPublisher::onRegistryGlobal,
        &MinimizeGeometryPublisher::onRegistryGlobalRemove};
    wl_registry_add_listener(m_registry, &registryListener, this);
    wl_display_roundtrip(display);
    wl_display_roundtrip(display);
    rebuildMarkers();
}

void MinimizeGeometryPublisher::rebuildMarkers()
{
    for (auto it = m_screens.cbegin(); it != m_screens.cend(); ++it) {
        if (!m_markers.contains(it.key()))
            createMarker(it.key());
    }
}

void MinimizeGeometryPublisher::updateScreen(const QString &screen, const QVariantList &entries,
    const QVariantList &removed, bool vertical)
{
    if (screen.isEmpty())
        return;
    auto &icons = m_screens[screen];
    for (const auto &id : removed)
        icons.remove(id.toString());
    Line line = m_lines.value(screen);
    if (line.vertical != vertical)
        line = {vertical, -1};
    for (const auto &value : entries) {
        const auto entry = value.toMap();
        const QString desktopId = entry.value(QStringLiteral("desktopId")).toString();
        const QRect rect = normalizedRect(entry);
        if (desktopId.isEmpty() || !rect.isValid())
            continue;
        icons.insert(desktopId, rect);
        line.offset = vertical ? rect.x() : rect.y();
    }
    m_lines.insert(screen, line);
    if (icons.isEmpty()) {
        m_screens.remove(screen);
        m_lines.remove(screen);
        reapply();
        destroyMarker(m_markers.value(screen));
        return;
    }
    if (auto *marker = m_markers.value(screen); marker && marker->line != line) {
        if (marker->line.vertical == line.vertical && marker->layer && marker->surface) {
            marker->line = line;
            zwlr_layer_surface_v1_set_margin(marker->layer, line.origin().y(), 0, 0,
                line.origin().x());
            wl_surface_commit(marker->surface);
        } else {
            destroyMarker(marker);
        }
    }
    rebuildMarkers();
    reapply();
    if (m_display)
        wl_display_flush(m_display);
}

QRect MinimizeGeometryPublisher::normalizedRect(const QVariantMap &entry)
{
    const int x = entry.value(QStringLiteral("x")).toInt();
    const int y = entry.value(QStringLiteral("y")).toInt();
    const int width = entry.value(QStringLiteral("width")).toInt();
    const int height = entry.value(QStringLiteral("height")).toInt();
    if (width <= 0 || height <= 0 || width > 4096 || height > 4096)
        return {};
    if (x < 0 || y < 0 || x > 100000 || y > 100000)
        return {};
    return QRect(x, y, width, height);
}

void MinimizeGeometryPublisher::createMarker(const QString &screen)
{
    wl_output *output = m_outputs.value(screen, nullptr);
    const Line line = m_lines.value(screen);
    if (!output || !m_compositor || !m_shm || !m_layerShell || line.offset < 0)
        return;
    auto *marker = new Marker;
    marker->owner = this;
    marker->screen = screen;
    marker->line = line;
    marker->surface = wl_compositor_create_surface(m_compositor);
    if (!marker->surface) {
        delete marker;
        return;
    }
    // KWin's Magic Lamp folds a window towards the side given by the shape of the
    // lowest "dock" surface over the icon. Punchi's own surfaces fill the screen,
    // so their shape follows the monitor instead of the dock; this one is below
    // them. Being near the icons also matters: when Plasma's task manager
    // publishes an icon too, KWin uses the surface closest to the window.
    marker->layer = zwlr_layer_shell_v1_get_layer_surface(m_layerShell, marker->surface,
        output, ZWLR_LAYER_SHELL_V1_LAYER_BOTTOM, "dock");
    if (!marker->layer) {
        wl_surface_destroy(marker->surface);
        delete marker;
        return;
    }
    static const zwlr_layer_surface_v1_listener layerListener = {
        &MinimizeGeometryPublisher::onMarkerConfigure,
        &MinimizeGeometryPublisher::onMarkerClosed};
    zwlr_layer_surface_v1_add_listener(marker->layer, &layerListener, marker);

    m_markers.insert(screen, marker);
    zwlr_layer_surface_v1_set_size(marker->layer, line.vertical ? 1 : 0, line.vertical ? 0 : 1);
    zwlr_layer_surface_v1_set_anchor(marker->layer, ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP
        | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT | (line.vertical ? ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM
            : ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT));
    zwlr_layer_surface_v1_set_margin(marker->layer, line.origin().y(), 0, 0, line.origin().x());
    // Icon rectangles are output coordinates, so space reserved by panels must
    // not push the marker away from the corner.
    zwlr_layer_surface_v1_set_exclusive_zone(marker->layer, -1);
    zwlr_layer_surface_v1_set_keyboard_interactivity(marker->layer,
        ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_NONE);
    wl_surface_commit(marker->surface);
}

void MinimizeGeometryPublisher::attachMarker(Marker *marker, const QSize &wanted)
{
    if (!marker || !marker->surface || !m_compositor || !m_shm)
        return;
    // A new memory file reads as zeros, which is a transparent image.
    const int stride = wanted.width() * 4;
    const int size = stride * wanted.height();
    const int fd = memfd_create("punchi-minimize", MFD_CLOEXEC);
    if (fd < 0)
        return;
    wl_buffer *replacement = nullptr;
    if (ftruncate(fd, size) == 0) {
        if (auto *pool = wl_shm_create_pool(m_shm, fd, size)) {
            replacement = wl_shm_pool_create_buffer(pool, 0, wanted.width(),
                wanted.height(), stride, WL_SHM_FORMAT_ARGB8888);
            wl_shm_pool_destroy(pool);
        }
    }
    close(fd);
    if (!replacement)
        return;
    wl_buffer *previous = std::exchange(marker->buffer, replacement);
    marker->size = wanted;
    wl_surface_attach(marker->surface, marker->buffer, 0, 0);
    wl_surface_damage_buffer(marker->surface, 0, 0, marker->size.width(), marker->size.height());
    wl_region *empty = wl_compositor_create_region(m_compositor);
    if (empty) {
        wl_surface_set_input_region(marker->surface, empty);
        wl_region_destroy(empty);
    }
    wl_surface_commit(marker->surface);
    if (previous)
        wl_buffer_destroy(previous);
    if (m_display)
        wl_display_flush(m_display);
}

void MinimizeGeometryPublisher::destroyMarker(Marker *marker)
{
    if (!marker)
        return;
    m_markers.remove(marker->screen);
    if (marker->layer)
        zwlr_layer_surface_v1_destroy(marker->layer);
    if (marker->buffer)
        wl_buffer_destroy(marker->buffer);
    if (marker->surface)
        wl_surface_destroy(marker->surface);
    for (auto *window : std::as_const(m_windows)) {
        if (window->marker == marker)
            window->marker = nullptr;
    }
    delete marker;
}

void MinimizeGeometryPublisher::applyWindow(Window *window)
{
    if (!window || !window->handle)
        return;
    Marker *target = nullptr;
    QRect rect;
    if (!window->geometry.isEmpty()) {
        for (auto *screen : QGuiApplication::screens()) {
            if (!screen->geometry().contains(window->geometry.center()))
                continue;
            const auto &icons = m_screens.value(screen->name());
            for (const QString &candidate : std::as_const(window->candidateIds)) {
                const QRect candidateRect = icons.value(candidate);
                if (candidateRect.isValid()) {
                    rect = candidateRect;
                    break;
                }
            }
            target = rect.isValid() ? m_markers.value(screen->name(), nullptr) : nullptr;
            if (target)
                rect.translate(-target->line.origin());
            // An icon before the line still has the position of the previous edge.
            if (rect.x() < 0 || rect.y() < 0)
                target = nullptr;
            break;
        }
    }
    // Moving or resizing a window lands here on every step.
    if (target == window->marker && (!target || rect == window->published))
        return;
    if (window->marker && window->marker != target)
        org_kde_plasma_window_unset_minimized_geometry(window->handle,
            window->marker->surface);
    window->marker = target;
    window->published = rect;
    if (target)
        org_kde_plasma_window_set_minimized_geometry(window->handle, target->surface,
            uint32_t(rect.x()), uint32_t(rect.y()),
            uint32_t(rect.width()), uint32_t(rect.height()));
}

void MinimizeGeometryPublisher::reapply()
{
    for (auto *window : std::as_const(m_windows))
        applyWindow(window);
    if (m_display)
        wl_display_flush(m_display);
}

void MinimizeGeometryPublisher::updateWindowIdentity(Window *window)
{
    if (!window)
        return;
    window->candidateIds = plasmaWindowApplicationIds(window->rawAppId, window->resourceName);
}

void MinimizeGeometryPublisher::refreshWindowIdentities()
{
    for (auto *window : std::as_const(m_windows))
        updateWindowIdentity(window);
    m_reapplyTimer.start();
}

void MinimizeGeometryPublisher::addWindow(org_kde_plasma_window *handle)
{
    if (!handle)
        return;
    auto *window = new Window;
    window->owner = this;
    window->handle = handle;
    m_windows.append(window);
    static const org_kde_plasma_window_listener windowListener = {
        windowTitle, &MinimizeGeometryPublisher::onWindowAppId, windowState,
        windowVirtualDesktop, windowThemedIcon, &MinimizeGeometryPublisher::onWindowUnmapped,
        windowInitialState, windowParent, &MinimizeGeometryPublisher::onWindowGeometry,
        windowIconChanged, windowPid, windowVirtualDesktopEntered, windowVirtualDesktopLeft,
        windowApplicationMenu, windowActivityEntered, windowActivityLeft,
        &MinimizeGeometryPublisher::onWindowResourceName, windowClientGeometry};
    org_kde_plasma_window_add_listener(handle, &windowListener, window);
}

void MinimizeGeometryPublisher::removeWindow(Window *window)
{
    if (!window)
        return;
    if (window->marker && window->handle)
        org_kde_plasma_window_unset_minimized_geometry(window->handle,
            window->marker->surface);
    m_windows.removeAll(window);
    if (window->handle) {
        org_kde_plasma_window_destroy(window->handle);
        window->handle = nullptr;
    }
    delete window;
}

void MinimizeGeometryPublisher::onRegistryGlobal(void *data, wl_registry *registry,
    uint32_t name, const char *interface, uint32_t version)
{
    auto *self = static_cast<MinimizeGeometryPublisher *>(data);
    if (std::strcmp(interface, wl_compositor_interface.name) == 0) {
        self->m_compositor = static_cast<wl_compositor *>(wl_registry_bind(registry, name,
            &wl_compositor_interface, std::min(version, 4u)));
    } else if (std::strcmp(interface, wl_shm_interface.name) == 0) {
        self->m_shm = static_cast<wl_shm *>(wl_registry_bind(registry, name,
            &wl_shm_interface, 1));
    } else if (std::strcmp(interface, wl_output_interface.name) == 0) {
        auto *output = static_cast<wl_output *>(wl_registry_bind(registry, name,
            &wl_output_interface, std::min(version, 4u)));
        if (!output)
            return;
        self->m_outputGlobals.insert(name, output);
        static const wl_output_listener listener = {
            outputGeometry, outputMode, outputDone, outputScale,
            &MinimizeGeometryPublisher::onOutputName, outputDescription};
        wl_output_add_listener(output, &listener, self);
    } else if (std::strcmp(interface, zwlr_layer_shell_v1_interface.name) == 0) {
        self->m_layerShell = static_cast<zwlr_layer_shell_v1 *>(wl_registry_bind(registry,
            name, &zwlr_layer_shell_v1_interface, 1));
    } else if (std::strcmp(interface, org_kde_plasma_window_management_interface.name) == 0) {
        self->m_management = static_cast<org_kde_plasma_window_management *>(
            wl_registry_bind(registry, name, &org_kde_plasma_window_management_interface,
                std::min(version, 18u)));
        static const org_kde_plasma_window_management_listener listener = {
            managementShowDesktop, &MinimizeGeometryPublisher::onManagementWindow,
            managementStackingOrder, managementStackingUuid,
            &MinimizeGeometryPublisher::onManagementWindowWithUuid, managementStackingDone};
        org_kde_plasma_window_management_add_listener(self->m_management, &listener, self);
    }
}

void MinimizeGeometryPublisher::onRegistryGlobalRemove(void *data, wl_registry *, uint32_t name)
{
    auto *self = static_cast<MinimizeGeometryPublisher *>(data);
    auto *output = self->m_outputGlobals.take(name);
    if (!output)
        return;
    // Only retire this binding. A replacement may already use the same name.
    const QString screen = self->m_outputs.key(output);
    if (!screen.isEmpty()) {
        self->m_outputs.remove(screen);
        self->destroyMarker(self->m_markers.value(screen));
        // The dock sends removals for its logical screen independently of
        // registry ordering. A rebound output can reuse any newer positions.
        self->m_reapplyTimer.start();
    }
    releaseOutput(output);
}

void MinimizeGeometryPublisher::onOutputName(void *data, wl_output *output, const char *name)
{
    auto *self = static_cast<MinimizeGeometryPublisher *>(data);
    if (!name || !*name)
        return;
    const QString screen = QString::fromUtf8(name);
    if (self->m_outputs.value(screen) != output)
        self->destroyMarker(self->m_markers.value(screen));
    self->m_outputs.insert(screen, output);
    self->rebuildMarkers();
    self->reapply();
}

void MinimizeGeometryPublisher::onManagementWindow(void *data,
    org_kde_plasma_window_management *management, uint32_t id)
{
    auto *self = static_cast<MinimizeGeometryPublisher *>(data);
    self->addWindow(org_kde_plasma_window_management_get_window(management, id));
}

void MinimizeGeometryPublisher::onManagementWindowWithUuid(void *data,
    org_kde_plasma_window_management *management, uint32_t, const char *uuid)
{
    auto *self = static_cast<MinimizeGeometryPublisher *>(data);
    if (!uuid)
        return;
    self->addWindow(org_kde_plasma_window_management_get_window_by_uuid(management, uuid));
}

void MinimizeGeometryPublisher::onWindowAppId(void *data, org_kde_plasma_window *,
    const char *appId)
{
    auto *window = static_cast<Window *>(data);
    window->rawAppId = QString::fromUtf8(appId ? appId : "");
    window->owner->updateWindowIdentity(window);
    window->owner->applyWindow(window);
}

void MinimizeGeometryPublisher::onWindowResourceName(void *data, org_kde_plasma_window *,
    const char *resourceName)
{
    auto *window = static_cast<Window *>(data);
    window->resourceName = QString::fromUtf8(resourceName ? resourceName : "");
    window->owner->updateWindowIdentity(window);
    window->owner->applyWindow(window);
}

void MinimizeGeometryPublisher::onWindowGeometry(void *data, org_kde_plasma_window *,
    int32_t x, int32_t y, uint32_t width, uint32_t height)
{
    auto *window = static_cast<Window *>(data);
    window->geometry = QRect(x, y, int(width), int(height));
    window->owner->applyWindow(window);
}

void MinimizeGeometryPublisher::onWindowUnmapped(void *data, org_kde_plasma_window *)
{
    auto *window = static_cast<Window *>(data);
    window->owner->removeWindow(window);
}

void MinimizeGeometryPublisher::onMarkerConfigure(void *data, zwlr_layer_surface_v1 *layer,
    uint32_t serial, uint32_t width, uint32_t height)
{
    auto *marker = static_cast<Marker *>(data);
    zwlr_layer_surface_v1_ack_configure(layer, serial);
    // One side is always a pixel, so a wrong size cannot ask for a large buffer.
    const int length = int(std::clamp(std::max(width, height), 1u, 32768u));
    const QSize wanted = marker->line.vertical ? QSize(1, length) : QSize(length, 1);
    if (marker->size == wanted)
        return;
    const bool wasUnmapped = (marker->buffer == nullptr);
    marker->owner->attachMarker(marker, wanted);
    if (wasUnmapped && marker->buffer)
        marker->owner->m_reapplyTimer.start();
}

void MinimizeGeometryPublisher::onMarkerClosed(void *data, zwlr_layer_surface_v1 *)
{
    auto *marker = static_cast<Marker *>(data);
    marker->owner->destroyMarker(marker);
}
