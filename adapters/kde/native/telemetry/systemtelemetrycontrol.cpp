// SPDX-License-Identifier: GPL-3.0-or-later
#include "systemtelemetrycontrol.h"
#include <QFile>
#include <QStorageInfo>
#include <algorithm>

namespace {
constexpr double kGiB = 1024.0 * 1024.0 * 1024.0;
constexpr int kFastIntervalMs = 1200;
constexpr int kStandbyIntervalMs = 2500;
constexpr int kInitialCpuWarmupMs = 250;

QByteArray readProcBounded(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return file.read(16384);
}
}

SystemTelemetryControl::SystemTelemetryControl(QObject *parent)
    : QObject(parent)
{
    m_timer.setSingleShot(true);
    connect(&m_timer, &QTimer::timeout, this, [this]() {
        if (!m_active)
            return;
        sample();
        scheduleNext();
    });
}

void SystemTelemetryControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (!m_active) {
        m_timer.stop();
        m_previousCpu = TelemetryCpuSample{};
        return;
    }
    sample();
    scheduleNext();
}

void SystemTelemetryControl::setFastSampling(bool fast)
{
    if (m_fastSampling == fast)
        return;
    m_fastSampling = fast;
    emit fastSamplingChanged();
    if (m_active)
        scheduleNext();
}

void SystemTelemetryControl::refresh()
{
    if (!m_active)
        return;
    sample();
    scheduleNext();
}

void SystemTelemetryControl::scheduleNext()
{
    if (!m_active)
        return;
    const int interval = !m_previousCpu.valid || m_cpuPercent < 0.0
        ? kInitialCpuWarmupMs
        : (m_fastSampling ? kFastIntervalMs : kStandbyIntervalMs);
    m_timer.start(interval);
}

void SystemTelemetryControl::sample()
{
    const TelemetryCpuSample cpuSample = TelemetryParser::parseProcStatSample(
        readProcBounded(QStringLiteral("/proc/stat")));
    if (m_previousCpu.valid && cpuSample.valid) {
        const double pct = TelemetryParser::computeCpuPercent(m_previousCpu, cpuSample);
        if (pct >= 0.0)
            m_cpuPercent = pct;
    }
    if (cpuSample.valid)
        m_previousCpu = cpuSample;

    const TelemetryMemoryStats mem = TelemetryParser::parseProcMeminfo(
        readProcBounded(QStringLiteral("/proc/meminfo")));
    if (mem.valid) {
        m_memoryPercent = mem.usedPercent;
        m_memoryTotalGiB = static_cast<double>(mem.totalBytes) / kGiB;
        m_memoryUsedGiB = static_cast<double>(mem.totalBytes - mem.availableBytes) / kGiB;
    }

    const QStorageInfo rootFs = QStorageInfo::root();
    if (rootFs.isValid() && rootFs.isReady() && rootFs.bytesTotal() > 0) {
        const qint64 total = rootFs.bytesTotal();
        const qint64 avail = std::clamp<qint64>(rootFs.bytesAvailable(), 0, total);
        const qint64 used = total - avail;
        m_rootDiskTotalGiB = static_cast<double>(total) / kGiB;
        m_rootDiskUsedGiB = static_cast<double>(used) / kGiB;
        m_rootDiskPercent = std::clamp((static_cast<double>(used) / static_cast<double>(total)) * 100.0,
                                       0.0, 100.0);
    }

    const TelemetryHwmonTemps temps = TelemetryParser::readHwmonTemperatures();
    m_cpuTemperatureC = temps.cpuTempC;
    m_gpuTemperatureC = temps.gpuTempC;
    m_gpuPercent = TelemetryParser::readGpuBusyPercent();
    m_gpuAvailable = m_gpuPercent >= 0.0 || m_gpuTemperatureC >= 0.0;
    m_loadAverageText = TelemetryParser::formatLoadAverage(
        readProcBounded(QStringLiteral("/proc/loadavg")));
    m_available = mem.valid || m_rootDiskPercent >= 0.0 || m_cpuPercent >= 0.0;
    emit updated();
}
