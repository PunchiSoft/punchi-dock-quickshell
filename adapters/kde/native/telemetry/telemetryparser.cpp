// SPDX-License-Identifier: GPL-3.0-or-later
#include "telemetryparser.h"
#include <QDir>
#include <QFile>
#include <QList>
#include <QStringList>
#include <algorithm>
#include <cmath>

namespace {
constexpr int kMaxSysEntries = 64;

QByteArray readBoundedFile(const QString &path, qint64 maxBytes = 256)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return file.read(maxBytes).trimmed();
}

double parseMillidegreeFile(const QString &path)
{
    bool ok = false;
    const qint64 milli = readBoundedFile(path, 64).toLongLong(&ok);
    if (!ok)
        return -1.0;
    const double celsius = static_cast<double>(milli) / 1000.0;
    if (!std::isfinite(celsius) || celsius < -40.0 || celsius > 150.0)
        return -1.0;
    return celsius;
}
}

TelemetryCpuSample TelemetryParser::parseProcStatSample(const QByteArray &data)
{
    TelemetryCpuSample sample;
    const QList<QByteArray> lines = data.split('\n');
    for (const QByteArray &rawLine : lines) {
        const QByteArray line = rawLine.trimmed();
        if (!line.startsWith("cpu "))
            continue;
        const QList<QByteArray> parts = line.simplified().split(' ');
        if (parts.size() < 5)
            return sample;
        quint64 sum = 0;
        quint64 idle = 0;
        for (int i = 1; i < parts.size(); ++i) {
            bool ok = false;
            const quint64 value = parts.at(i).toULongLong(&ok);
            if (!ok)
                return TelemetryCpuSample{};
            sum += value;
            if (i == 4 || i == 5)
                idle += value;
        }
        sample.total = sum;
        sample.idle = idle;
        sample.valid = sum > 0;
        return sample;
    }
    return sample;
}

double TelemetryParser::computeCpuPercent(const TelemetryCpuSample &previous,
                                          const TelemetryCpuSample &current)
{
    if (!previous.valid || !current.valid || current.total <= previous.total)
        return -1.0;
    const quint64 totalDelta = current.total - previous.total;
    const quint64 idleDelta = current.idle >= previous.idle ? (current.idle - previous.idle) : 0;
    if (totalDelta == 0)
        return -1.0;
    const double activeRatio = 1.0 - (static_cast<double>(idleDelta) / static_cast<double>(totalDelta));
    return std::clamp(activeRatio * 100.0, 0.0, 100.0);
}

TelemetryMemoryStats TelemetryParser::parseProcMeminfo(const QByteArray &data)
{
    TelemetryMemoryStats stats;
    quint64 totalKiB = 0;
    quint64 availableKiB = 0;
    bool hasTotal = false;
    bool hasAvailable = false;

    const QList<QByteArray> lines = data.split('\n');
    for (const QByteArray &rawLine : lines) {
        const QByteArray line = rawLine.simplified();
        if (line.startsWith("MemTotal:")) {
            const QList<QByteArray> parts = line.split(' ');
            if (parts.size() >= 2)
                totalKiB = parts.at(1).toULongLong(&hasTotal);
        } else if (line.startsWith("MemAvailable:")) {
            const QList<QByteArray> parts = line.split(' ');
            if (parts.size() >= 2)
                availableKiB = parts.at(1).toULongLong(&hasAvailable);
        }
        if (hasTotal && hasAvailable)
            break;
    }
    if (!hasTotal || !hasAvailable || totalKiB == 0)
        return stats;
    const quint64 clampedAvail = std::min(availableKiB, totalKiB);
    stats.totalBytes = totalKiB * 1024ULL;
    stats.availableBytes = clampedAvail * 1024ULL;
    stats.usedPercent = std::clamp(
        (static_cast<double>(totalKiB - clampedAvail) / static_cast<double>(totalKiB)) * 100.0,
        0.0, 100.0);
    stats.valid = true;
    return stats;
}

QString TelemetryParser::formatLoadAverage(const QByteArray &data)
{
    const QList<QByteArray> parts = data.simplified().split(' ');
    if (parts.size() < 3)
        return {};
    bool ok1 = false, ok2 = false, ok3 = false;
    const double l1 = parts.at(0).toDouble(&ok1);
    const double l5 = parts.at(1).toDouble(&ok2);
    const double l15 = parts.at(2).toDouble(&ok3);
    if (!ok1 || !ok2 || !ok3 || l1 < 0.0 || l5 < 0.0 || l15 < 0.0)
        return {};
    return QStringLiteral("%1 · %2 · %3")
        .arg(l1, 0, 'f', 2)
        .arg(l5, 0, 'f', 2)
        .arg(l15, 0, 'f', 2);
}

TelemetryHwmonTemps TelemetryParser::readHwmonTemperatures(const QString &hwmonRoot)
{
    TelemetryHwmonTemps temps;
    QDir rootDir(hwmonRoot);
    if (!rootDir.exists())
        return temps;
    const QStringList entries = rootDir.entryList(QStringList{QStringLiteral("hwmon*")},
                                                  QDir::Dirs | QDir::NoDotAndDotDot,
                                                  QDir::Name);
    double fallbackCpu = -1.0;
    const int limit = std::min(static_cast<int>(entries.size()), kMaxSysEntries);
    for (int i = 0; i < limit; ++i) {
        const QString hwDir = rootDir.filePath(entries.at(i));
        const QString name = QString::fromUtf8(readBoundedFile(hwDir + QStringLiteral("/name"), 64)).toLower();
        if (name.isEmpty())
            continue;
        const bool isPrimaryCpu = (name == QLatin1String("k10temp")
                                   || name == QLatin1String("coretemp")
                                   || name == QLatin1String("zenpower"));
        const bool isFallbackCpu = (name == QLatin1String("acpitz"));
        const bool isGpu = (name == QLatin1String("amdgpu")
                            || name == QLatin1String("nouveau")
                            || name == QLatin1String("radeon"));
        if (!isPrimaryCpu && !isFallbackCpu && !isGpu)
            continue;
        const double tempC = parseMillidegreeFile(hwDir + QStringLiteral("/temp1_input"));
        if (tempC < 0.0)
            continue;
        if (isPrimaryCpu && temps.cpuTempC < 0.0)
            temps.cpuTempC = tempC;
        else if (isFallbackCpu && fallbackCpu < 0.0)
            fallbackCpu = tempC;
        else if (isGpu && temps.gpuTempC < 0.0)
            temps.gpuTempC = tempC;
    }
    if (temps.cpuTempC < 0.0)
        temps.cpuTempC = fallbackCpu;
    return temps;
}

double TelemetryParser::readGpuBusyPercent(const QString &drmRoot)
{
    QDir rootDir(drmRoot);
    if (!rootDir.exists())
        return -1.0;
    const QStringList entries = rootDir.entryList(QStringList{QStringLiteral("card*")},
                                                  QDir::Dirs | QDir::NoDotAndDotDot,
                                                  QDir::Name);
    const int limit = std::min(static_cast<int>(entries.size()), kMaxSysEntries);
    for (int i = 0; i < limit; ++i) {
        const QString entry = entries.at(i);
        if (entry.contains(QLatin1Char('-')))
            continue;
        const QByteArray raw = readBoundedFile(
            rootDir.filePath(entry) + QStringLiteral("/device/gpu_busy_percent"), 32);
        if (raw.isEmpty())
            continue;
        bool ok = false;
        const double percent = raw.toDouble(&ok);
        if (ok && std::isfinite(percent))
            return std::clamp(percent, 0.0, 100.0);
    }
    return -1.0;
}
