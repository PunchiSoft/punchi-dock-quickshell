// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QByteArray>
#include <QString>

struct TelemetryCpuSample {
    quint64 total = 0;
    quint64 idle = 0;
    bool valid = false;
};

struct TelemetryMemoryStats {
    quint64 totalBytes = 0;
    quint64 availableBytes = 0;
    double usedPercent = -1.0;
    bool valid = false;
};

struct TelemetryHwmonTemps {
    double cpuTempC = -1.0;
    double gpuTempC = -1.0;
};

struct TelemetryGpuInfo {
    bool available = false;
    double busyPercent = -1.0;
    double temperatureC = -1.0;
    QString vendor;
    bool nvidiaDriverActive = false;
};

namespace TelemetryParser {

TelemetryCpuSample parseProcStatSample(const QByteArray &data);
double computeCpuPercent(const TelemetryCpuSample &previous, const TelemetryCpuSample &current);
TelemetryMemoryStats parseProcMeminfo(const QByteArray &data);
QString formatLoadAverage(const QByteArray &data);
TelemetryHwmonTemps readHwmonTemperatures(const QString &hwmonRoot = QStringLiteral("/sys/class/hwmon"));
double readGpuBusyPercent(const QString &drmRoot = QStringLiteral("/sys/class/drm"));
QString vendorIdToSlug(const QString &vendorHex);
TelemetryGpuInfo probeDrmGpu(const QString &drmRoot = QStringLiteral("/sys/class/drm"),
                             const QString &hwmonRoot = QStringLiteral("/sys/class/hwmon"));

}
