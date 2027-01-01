// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QVariant>
#include <array>

// Retain raw samples only. Materialize the QML snapshot on demand.
class TelemetryHistory
{
public:
    void append(qint64 now, double cpu, double memory, double gpu,
                double cpuTemp, double gpuTemp, double disk)
    {
        m_samples[m_next] = {now, cpu, memory, gpu, cpuTemp, gpuTemp, disk};
        m_next = (m_next + 1) % capacity;
        if (m_size < capacity)
            ++m_size;
    }

    QVariantList snapshot(qint64 now) const
    {
        QVariantList result;
        result.reserve(m_size);
        for (int i = m_size; i > 0; --i) {
            const auto &s = m_samples[(m_next + capacity - i) % capacity];
            const auto age = now - s.time;
            if (age >= 0 && age <= 60000)
                result.append(QVariantMap{{QStringLiteral("age"), age},
                                          {QStringLiteral("cpu"), s.cpu},
                                          {QStringLiteral("memory"), s.memory},
                                          {QStringLiteral("cpuTemp"), s.cpuTemp},
                                          {QStringLiteral("gpuTemp"), s.gpuTemp},
                                          {QStringLiteral("disk"), s.disk},
                                          {QStringLiteral("gpu"), s.gpu}});
        }
        return result;
    }

private:
    struct Sample {
        qint64 time;
        double cpu, memory, gpu, cpuTemp, gpuTemp, disk;
    };
    static constexpr int capacity = 64;
    std::array<Sample, capacity> m_samples{};
    int m_size = 0;
    int m_next = 0;
};
