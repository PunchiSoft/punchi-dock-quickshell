// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "telemetryparser.h"
#include "telemetryhistory.h"
#include <QElapsedTimer>
#include <QLibrary>
#include <QObject>
#include <QString>
#include <QTimer>
#include <qqmlintegration.h>

// Gated native host telemetry reader for the top panel. Polling stops completely
// when active is false, and no synthetic fallback metrics are emitted when a
// hardware sensor (such as GPU utilization/thermal) is absent.
class SystemTelemetryControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool fastSampling READ fastSampling WRITE setFastSampling NOTIFY fastSamplingChanged)
    Q_PROPERTY(bool available READ available NOTIFY updated)
    Q_PROPERTY(QVariantList history READ history NOTIFY updated)
    Q_PROPERTY(double cpuPercent READ cpuPercent NOTIFY updated)
    Q_PROPERTY(double cpuTemperatureC READ cpuTemperatureC NOTIFY updated)
    Q_PROPERTY(double memoryPercent READ memoryPercent NOTIFY updated)
    Q_PROPERTY(double memoryUsedGiB READ memoryUsedGiB NOTIFY updated)
    Q_PROPERTY(double memoryTotalGiB READ memoryTotalGiB NOTIFY updated)
    Q_PROPERTY(double rootDiskPercent READ rootDiskPercent NOTIFY updated)
    Q_PROPERTY(double rootDiskUsedGiB READ rootDiskUsedGiB NOTIFY updated)
    Q_PROPERTY(double rootDiskTotalGiB READ rootDiskTotalGiB NOTIFY updated)
    Q_PROPERTY(bool gpuAvailable READ gpuAvailable NOTIFY updated)
    Q_PROPERTY(double gpuPercent READ gpuPercent NOTIFY updated)
    Q_PROPERTY(double gpuTemperatureC READ gpuTemperatureC NOTIFY updated)
    Q_PROPERTY(QString gpuVendor READ gpuVendor NOTIFY updated)
    Q_PROPERTY(QString gpuName READ gpuName NOTIFY updated)
    Q_PROPERTY(QString loadAverageText READ loadAverageText NOTIFY updated)
public:
    explicit SystemTelemetryControl(QObject *parent = nullptr);
    ~SystemTelemetryControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool fastSampling() const { return m_fastSampling; }
    void setFastSampling(bool fast);

    bool available() const { return m_available; }
    QVariantList history() const { return m_clock.isValid() ? m_history.snapshot(m_clock.elapsed()) : QVariantList{}; }
    double cpuPercent() const { return m_cpuPercent; }
    double cpuTemperatureC() const { return m_cpuTemperatureC; }
    double memoryPercent() const { return m_memoryPercent; }
    double memoryUsedGiB() const { return m_memoryUsedGiB; }
    double memoryTotalGiB() const { return m_memoryTotalGiB; }
    double rootDiskPercent() const { return m_rootDiskPercent; }
    double rootDiskUsedGiB() const { return m_rootDiskUsedGiB; }
    double rootDiskTotalGiB() const { return m_rootDiskTotalGiB; }
    bool gpuAvailable() const { return m_gpuAvailable; }
    double gpuPercent() const { return m_gpuPercent; }
    double gpuTemperatureC() const { return m_gpuTemperatureC; }
    QString gpuVendor() const { return m_gpuVendor; }
    QString gpuName() const { return m_gpuName; }
    QString loadAverageText() const { return m_loadAverageText; }

    Q_INVOKABLE void refresh();

signals:
    void activeChanged();
    void fastSamplingChanged();
    void updated();

private:
    void sample();
    void scheduleNext();
    bool sampleNvidiaNvml(double &percentOut, double &tempCOut);
    void shutdownNvml();

    bool m_active = false;
    bool m_fastSampling = false;
    bool m_available = false;
    double m_cpuPercent = -1.0;
    double m_cpuTemperatureC = -1.0;
    double m_memoryPercent = -1.0;
    double m_memoryUsedGiB = 0.0;
    double m_memoryTotalGiB = 0.0;
    double m_rootDiskPercent = -1.0;
    double m_rootDiskUsedGiB = 0.0;
    double m_rootDiskTotalGiB = 0.0;
    bool m_gpuAvailable = false;
    double m_gpuPercent = -1.0;
    double m_gpuTemperatureC = -1.0;
    QString m_gpuVendor;
    QString m_gpuName;
    QString m_loadAverageText;
    TelemetryCpuSample m_previousCpu;
    QTimer m_timer;
    QElapsedTimer m_clock;
    TelemetryHistory m_history;

    // Lazy NVML FFI state (loaded only when an active NVIDIA DRM device is present).
    QLibrary m_nvmlLibrary;
    bool m_nvmlAttempted = false;
    bool m_nvmlInitialized = false;
    void *m_nvmlDevice = nullptr;
    QFunctionPointer m_nvmlShutdownFn = nullptr;
    QFunctionPointer m_nvmlUtilFn = nullptr;
    QFunctionPointer m_nvmlTempFn = nullptr;
    QFunctionPointer m_nvmlNameFn = nullptr;
};
