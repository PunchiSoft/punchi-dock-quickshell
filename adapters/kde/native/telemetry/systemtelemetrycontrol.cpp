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
constexpr unsigned int kNvmlTempGpu = 0;

struct NvmlUtilizationRaw {
    unsigned int gpu = 0;
    unsigned int memory = 0;
};

using FnNvmlInit = int (*)();
using FnNvmlShutdown = int (*)();
using FnNvmlDeviceGetCount = int (*)(unsigned int *);
using FnNvmlDeviceGetHandleByIndex = int (*)(unsigned int, void **);
using FnNvmlDeviceGetUtilizationRates = int (*)(void *, NvmlUtilizationRaw *);
using FnNvmlDeviceGetTemperature = int (*)(void *, unsigned int, unsigned int *);
using FnNvmlDeviceGetName = int (*)(void *, char *, unsigned int);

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

SystemTelemetryControl::~SystemTelemetryControl()
{
    shutdownNvml();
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
        shutdownNvml();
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

void SystemTelemetryControl::shutdownNvml()
{
    if (m_nvmlInitialized && m_nvmlShutdownFn) {
        auto fnShutdown = reinterpret_cast<FnNvmlShutdown>(m_nvmlShutdownFn);
        fnShutdown();
    }
    m_nvmlInitialized = false;
    m_nvmlAttempted = false;
    m_nvmlDevice = nullptr;
    m_nvmlShutdownFn = nullptr;
    m_nvmlUtilFn = nullptr;
    m_nvmlTempFn = nullptr;
    m_nvmlNameFn = nullptr;
    if (m_nvmlLibrary.isLoaded())
        m_nvmlLibrary.unload();
}

bool SystemTelemetryControl::sampleNvidiaNvml(double &percentOut, double &tempCOut)
{
    if (!m_nvmlAttempted) {
        m_nvmlAttempted = true;
        m_nvmlLibrary.setFileNameAndVersion(QStringLiteral("nvidia-ml"), 1);
        if (!m_nvmlLibrary.load())
            return false;
        auto fnInit = reinterpret_cast<FnNvmlInit>(m_nvmlLibrary.resolve("nvmlInit_v2"));
        auto fnCount = reinterpret_cast<FnNvmlDeviceGetCount>(
            m_nvmlLibrary.resolve("nvmlDeviceGetCount_v2"));
        auto fnHandle = reinterpret_cast<FnNvmlDeviceGetHandleByIndex>(
            m_nvmlLibrary.resolve("nvmlDeviceGetHandleByIndex_v2"));
        m_nvmlShutdownFn = m_nvmlLibrary.resolve("nvmlShutdown");
        m_nvmlUtilFn = m_nvmlLibrary.resolve("nvmlDeviceGetUtilizationRates");
        m_nvmlTempFn = m_nvmlLibrary.resolve("nvmlDeviceGetTemperature");
        m_nvmlNameFn = m_nvmlLibrary.resolve("nvmlDeviceGetName");
        if (!fnInit || !fnCount || !fnHandle || !m_nvmlShutdownFn) {
            shutdownNvml();
            m_nvmlAttempted = true;
            return false;
        }
        if (fnInit() != 0) {
            m_nvmlLibrary.unload();
            return false;
        }
        m_nvmlInitialized = true;
        unsigned int count = 0;
        if (fnCount(&count) != 0 || count == 0 || fnHandle(0, &m_nvmlDevice) != 0 || !m_nvmlDevice) {
            shutdownNvml();
            m_nvmlAttempted = true;
            return false;
        }
        if (m_nvmlNameFn && m_gpuName.isEmpty()) {
            char nameBuf[96] = {};
            auto fnName = reinterpret_cast<FnNvmlDeviceGetName>(m_nvmlNameFn);
            if (fnName(m_nvmlDevice, nameBuf, sizeof(nameBuf) - 1) == 0) {
                nameBuf[sizeof(nameBuf) - 1] = '\0';
                m_gpuName = QString::fromUtf8(nameBuf).trimmed();
            }
        }
    }

    if (!m_nvmlInitialized || !m_nvmlDevice)
        return false;

    bool readAny = false;
    if (m_nvmlUtilFn) {
        NvmlUtilizationRaw util{};
        auto fnUtil = reinterpret_cast<FnNvmlDeviceGetUtilizationRates>(m_nvmlUtilFn);
        if (fnUtil(m_nvmlDevice, &util) == 0) {
            percentOut = std::clamp<double>(static_cast<double>(util.gpu), 0.0, 100.0);
            readAny = true;
        }
    }
    if (m_nvmlTempFn) {
        unsigned int temp = 0;
        auto fnTemp = reinterpret_cast<FnNvmlDeviceGetTemperature>(m_nvmlTempFn);
        if (fnTemp(m_nvmlDevice, kNvmlTempGpu, &temp) == 0 && temp <= 150) {
            tempCOut = static_cast<double>(temp);
            readAny = true;
        }
    }
    return readAny;
}

void SystemTelemetryControl::sample()
{
    if (!m_clock.isValid())
        m_clock.start();
    double cpuReading = -1.0;
    const TelemetryCpuSample cpuSample = TelemetryParser::parseProcStatSample(
        readProcBounded(QStringLiteral("/proc/stat")));
    if (m_previousCpu.valid && cpuSample.valid) {
        const double pct = TelemetryParser::computeCpuPercent(m_previousCpu, cpuSample);
        if (pct >= 0.0) {
            cpuReading = pct;
            m_cpuPercent = pct;
        }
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
    double diskReading = -1.0;
    if (rootFs.isValid() && rootFs.isReady() && rootFs.bytesTotal() > 0) {
        const qint64 total = rootFs.bytesTotal();
        const qint64 avail = std::clamp<qint64>(rootFs.bytesAvailable(), 0, total);
        const qint64 used = total - avail;
        m_rootDiskTotalGiB = static_cast<double>(total) / kGiB;
        m_rootDiskUsedGiB = static_cast<double>(used) / kGiB;
        m_rootDiskPercent = std::clamp((static_cast<double>(used) / static_cast<double>(total)) * 100.0,
                                       0.0, 100.0);
        diskReading = m_rootDiskPercent;
    }

    const TelemetryHwmonTemps temps = TelemetryParser::readHwmonTemperatures();
    m_cpuTemperatureC = temps.cpuTempC;

    const TelemetryGpuInfo drmGpu = TelemetryParser::probeDrmGpu();
    m_gpuVendor = drmGpu.vendor;
    if (m_gpuVendor != QLatin1String("nvidia"))
        m_gpuName.clear();
    m_gpuTemperatureC = drmGpu.temperatureC;
    m_gpuPercent = drmGpu.busyPercent;
    if (drmGpu.nvidiaDriverActive && (m_gpuPercent < 0.0 || m_gpuTemperatureC < 0.0)) {
        double nvmlPct = m_gpuPercent;
        double nvmlTemp = m_gpuTemperatureC;
        if (sampleNvidiaNvml(nvmlPct, nvmlTemp)) {
            if (m_gpuPercent < 0.0)
                m_gpuPercent = nvmlPct;
            if (m_gpuTemperatureC < 0.0)
                m_gpuTemperatureC = nvmlTemp;
        }
    }
    m_gpuAvailable = m_gpuPercent >= 0.0 || m_gpuTemperatureC >= 0.0;
    m_loadAverageText = TelemetryParser::formatLoadAverage(
        readProcBounded(QStringLiteral("/proc/loadavg")));
    m_history.append(m_clock.elapsed(), cpuReading, mem.valid ? m_memoryPercent : -1.0, m_gpuPercent,
                     m_cpuTemperatureC, m_gpuTemperatureC, diskReading);
    m_available = mem.valid || m_rootDiskPercent >= 0.0 || m_cpuPercent >= 0.0;
    emit updated();
}
