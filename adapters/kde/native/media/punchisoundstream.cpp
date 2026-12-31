// SPDX-License-Identifier: GPL-3.0-or-later
#include "punchisoundstream.h"

#ifdef PUNCHI_HAS_PIPEWIRE
#include <spa/param/audio/format-utils.h>
#include <spa/param/latency-utils.h>
#include <algorithm>
#include <cstring>
#include <string>

namespace {
// Both streams negotiate the same explicit processing format. PipeWire
// converts to the hardware rate outside the filter, including 44.1 kHz sinks.
constexpr unsigned Rate = PunchiSoundTransition::Rate;
constexpr auto Format = SPA_AUDIO_FORMAT_F32P;
static_assert(std::atomic<unsigned>::is_always_lock_free);
static_assert(std::atomic<bool>::is_always_lock_free);
}

double PunchiSoundStream::prepare(const std::array<double, 6> &gains, PunchiSoundDsp::SoundMode mode,
                                  int intensity, PunchiSoundDsp::RouteClass route, double boostDb)
{
    // Single producer / single consumer. Only the middle slot is exchanged.
    auto &next = m_buffers[m_write];
    next.dsp.configure(Rate, gains, mode, intensity, route, boostDb);
    next.revision = ++m_revision;
    const double preamp = next.dsp.preampDb();
    m_write = m_pending.exchange(m_write | Dirty) & ~Dirty;
    return preamp;
}

bool PunchiSoundStream::connectPair(pw_core *core, const char *group, const char *target)
{
#if !PW_CHECK_VERSION(0, 3, 73)
    // Older headers cannot express the deferred capture buffer lifetime.
    (void)core;
    (void)group;
    (void)target;
    return false;
#else
    const std::string input = std::string(group) + ".input";
    const std::string output = std::string(group) + ".output";
    // WirePlumber pairs a virtual Audio/Sink with a Stream/Output/Audio
    // by node.link-group. A standalone DSP node is not a smart filter.
    m_capture = pw_stream_new(core, "PunchiSound input", pw_properties_new(
        PW_KEY_NODE_NAME, input.c_str(), PW_KEY_NODE_DESCRIPTION, "PunchiSound",
        PW_KEY_MEDIA_CLASS, "Audio/Sink", PW_KEY_MEDIA_ROLE, "DSP",
        PW_KEY_NODE_VIRTUAL, "true", PW_KEY_NODE_GROUP, group, PW_KEY_NODE_LINK_GROUP, group,
        "filter.smart", "true", "filter.smart.name", "punchi.sound.dsp",
        "filter.smart.target", target, nullptr));
    m_playback = pw_stream_new(core, "PunchiSound output", pw_properties_new(
        PW_KEY_NODE_NAME, output.c_str(), PW_KEY_NODE_DESCRIPTION, "PunchiSound",
        PW_KEY_MEDIA_CLASS, "Stream/Output/Audio", PW_KEY_MEDIA_ROLE, "DSP",
        PW_KEY_NODE_GROUP, group, PW_KEY_NODE_LINK_GROUP, group,
        PW_KEY_NODE_PASSIVE, "true", "stream.dont-remix", "true", nullptr));
    if (!m_capture || !m_playback)
        return false;

    static const pw_stream_events captureEvents = [] {
        pw_stream_events events {};
        events.version = PW_VERSION_STREAM_EVENTS;
        events.state_changed = [](void *data, pw_stream_state, pw_stream_state state, const char *) {
            auto *self = static_cast<PunchiSoundStream *>(data);
            if (state == PW_STREAM_STATE_ERROR || state == PW_STREAM_STATE_UNCONNECTED)
                self->m_failed = true;
        };
        events.process = [](void *data) {
            auto *self = static_cast<PunchiSoundStream *>(data);
            if (pw_stream_trigger_process(self->m_playback) < 0)
                self->m_failed = true;
        };
        return events;
    }();
    static const pw_stream_events playbackEvents = [] {
        pw_stream_events events {};
        events.version = PW_VERSION_STREAM_EVENTS;
        events.state_changed = [](void *data, pw_stream_state, pw_stream_state state, const char *) {
            auto *self = static_cast<PunchiSoundStream *>(data);
            self->m_streaming = state == PW_STREAM_STATE_STREAMING;
            if (!self->m_streaming)
                self->m_processed = 0;
            if (state == PW_STREAM_STATE_ERROR || state == PW_STREAM_STATE_UNCONNECTED)
                self->m_failed = true;
        };
        events.process = [](void *data) { static_cast<PunchiSoundStream *>(data)->process(); };
        return events;
    }();
    pw_stream_add_listener(m_capture, &m_captureListener, &captureEvents, this);
    pw_stream_add_listener(m_playback, &m_playbackListener, &playbackEvents, this);
    m_listening = true;

    uint8_t storage[1024];
    spa_pod_builder builder = SPA_POD_BUILDER_INIT(storage, sizeof(storage));
    spa_audio_info_raw info {};
    info.format = Format;
    info.rate = Rate;
    info.channels = 2;
    info.position[0] = SPA_AUDIO_CHANNEL_FL;
    info.position[1] = SPA_AUDIO_CHANNEL_FR;
    const spa_pod *format = spa_format_audio_raw_build(&builder, SPA_PARAM_EnumFormat, &info);
    constexpr auto flags = PW_STREAM_FLAG_MAP_BUFFERS | PW_STREAM_FLAG_RT_PROCESS;
    spa_process_latency_info delay {};
    delay.ns = 1000000000LL * PunchiSoundDsp::LookaheadSamples / Rate;
    const spa_pod *params[] = {
        format, spa_process_latency_build(&builder, SPA_PARAM_ProcessLatency, &delay)
    };
    // Capture only triggers playback. Its buffer must survive the capture
    // callback until process() dequeues it from the playback callback.
    constexpr auto captureFlags = flags | PW_STREAM_FLAG_ASYNC;
    return format && params[1] && pw_stream_connect(m_playback, PW_DIRECTION_OUTPUT, PW_ID_ANY,
        static_cast<pw_stream_flags>(flags | PW_STREAM_FLAG_AUTOCONNECT | PW_STREAM_FLAG_TRIGGER),
        params, 2) >= 0 && pw_stream_connect(m_capture, PW_DIRECTION_INPUT, PW_ID_ANY,
        static_cast<pw_stream_flags>(captureFlags), &format, 1) >= 0;
#endif
}

void PunchiSoundStream::process() noexcept
{
    pw_buffer *out = pw_stream_dequeue_buffer(m_playback);
    if (!out)
        return;
    pw_buffer *in = pw_stream_dequeue_buffer(m_capture);
    uint32_t bytes = 0;
    if (in && in->buffer->n_datas == 2 && out->buffer->n_datas == 2) {
        bytes = in->buffer->datas[0].chunk->size;
        for (unsigned c = 0; c < 2; ++c) {
            const auto &src = in->buffer->datas[c];
            const auto &dst = out->buffer->datas[c];
            if (!src.data || !dst.data || src.chunk->offset > src.maxsize
                || bytes > src.maxsize - src.chunk->offset || bytes > dst.maxsize
                || src.chunk->size != bytes || bytes % sizeof(float)) {
                bytes = 0;
                break;
            }
        }
    }
    for (unsigned c = 0; c < out->buffer->n_datas; ++c) {
        auto &dst = out->buffer->datas[c];
        dst.chunk->offset = 0;
        dst.chunk->stride = sizeof(float);
        dst.chunk->size = bytes;
        if (bytes) {
            const auto &src = in->buffer->datas[c];
            std::memmove(dst.data, static_cast<const uint8_t *>(src.data) + src.chunk->offset, bytes);
        }
    }
    if (bytes) {
        if (m_pending.load() & Dirty) {
            m_read = m_pending.exchange(m_read) & ~Dirty;
            m_applyPending = true;
        }
        if (m_applyPending)
            m_applyPending = !m_engine.apply(m_buffers[m_read].dsp);
        m_engine.processBlock(static_cast<float *>(out->buffer->datas[0].data),
                              static_cast<float *>(out->buffer->datas[1].data), bytes / sizeof(float));
        const double reduction = m_engine.reductionDb();
        m_reductionTenths = static_cast<unsigned>(reduction * 10.0 + 0.5);
        m_processed = m_applyPending || m_engine.fading() ? 0 : m_buffers[m_read].revision;
        ++m_blocks;
    } else {
        m_processed = 0;
    }
    if (in)
        pw_stream_queue_buffer(m_capture, in);
    out->size = bytes / sizeof(float);
    pw_stream_queue_buffer(m_playback, out);
}

void PunchiSoundStream::disconnect()
{
    if (m_listening) {
        spa_hook_remove(&m_captureListener);
        spa_hook_remove(&m_playbackListener);
        m_listening = false;
        pw_stream_set_active(m_capture, false);
        pw_stream_set_active(m_playback, false);
        pw_stream_disconnect(m_capture);
        pw_stream_disconnect(m_playback);
    }
    if (m_capture)
        pw_stream_destroy(m_capture);
    if (m_playback)
        pw_stream_destroy(m_playback);
    m_capture = m_playback = nullptr;
}
#endif
