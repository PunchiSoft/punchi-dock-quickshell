// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#ifdef PUNCHI_HAS_PIPEWIRE
#include "punchisoundtransition.h"
#include <pipewire/pipewire.h>
#include <atomic>

// The controller owns this pair until the PipeWire loop has stopped.
// The capture stream triggers the playback stream, which owns all DSP history.
class PunchiSoundStream final {
public:
    bool connectPair(pw_core *core, const char *group, const char *target);
    void disconnect();
    double prepare(const std::array<double, 6> &gains, PunchiSoundDsp::SoundMode mode,
                   int intensity, PunchiSoundDsp::RouteClass route, double boostDb);
    double reductionDb() const { return m_reductionTenths.load() / 10.0; }
    bool failed() const { return m_failed.load(); }
    bool verified(bool &running) {
        // A paused graph or stale data must never keep the indicator lit.
        const auto current = m_blocks.load();
        const bool fresh = current != m_lastBlocks;
        m_lastBlocks = current;
        const unsigned processed = m_processed.load();
        running = fresh && processed != 0 && m_streaming.load();
        return running && processed == m_revision;
    }

private:
    void process() noexcept;
    static constexpr unsigned Dirty = 4;
    struct Snapshot {
        PunchiSoundDsp dsp;
        unsigned revision = 0;
    };
    std::array<Snapshot, 3> m_buffers;
    unsigned m_write = 0;
    unsigned m_read = 1;
    std::atomic<unsigned> m_pending {2};
    unsigned m_revision = 0;
    unsigned m_lastBlocks = 0;
    std::atomic<unsigned> m_reductionTenths {0};
    std::atomic<unsigned> m_blocks {0};
    std::atomic<unsigned> m_processed {0};
    std::atomic<bool> m_failed {false};
    std::atomic<bool> m_streaming {false};
    PunchiSoundTransition m_engine;
    bool m_applyPending = false;
    pw_stream *m_capture = nullptr;
    pw_stream *m_playback = nullptr;
    bool m_listening = false;
    spa_hook m_captureListener {};
    spa_hook m_playbackListener {};
};
#endif
