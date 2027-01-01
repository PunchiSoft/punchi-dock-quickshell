// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include "adapters/kde/native/telemetry/telemetryhistory.h"
#include <QTemporaryDir>
#include <QFile>
#include "adapters/kde/native/telemetry/telemetryparser.h"

class TelemetryParserTest : public QObject
{
    Q_OBJECT
private slots:
    void boundedHistoryPreservesTimeOrderAndMissingSensors()
    {
        TelemetryHistory history;
        QVERIFY(history.snapshot(0).isEmpty());
        for (int i = 0; i < 100; ++i)
            history.append(i * 500, i, 20, -1, 52, -1, 84);
        const auto samples = history.snapshot(49500);
        QCOMPARE(samples.size(), 64);
        QCOMPARE(samples.last().toMap()["cpuTemp"].toInt(), 52);
        QCOMPARE(samples.last().toMap()["gpuTemp"].toInt(), -1);
        QCOMPARE(samples.last().toMap()["disk"].toInt(), 84);
        QCOMPARE(samples.first().toMap()["cpu"].toInt(), 36);
        QCOMPARE(samples.last().toMap()["age"].toInt(), 0);
        QCOMPARE(samples.last().toMap()["gpu"].toInt(), -1);
        QCOMPARE(history.snapshot(109500).size(), 1);
        QVERIFY(history.snapshot(109501).isEmpty());
    }

    void computesCpuUsageFromProcStatDeltas()
    {
        const TelemetryCpuSample s1 = TelemetryParser::parseProcStatSample(
            QByteArrayLiteral("cpu  100 0 50 850 0 0 0 0 0 0\ncpu0 50 0 25 425 0 0 0 0 0 0\n"));
        const TelemetryCpuSample s2 = TelemetryParser::parseProcStatSample(
            QByteArrayLiteral("cpu  140 0 60 900 0 0 0 0 0 0\n"));
        QVERIFY(s1.valid && s2.valid);
        // Delta total = (140+60+900) - (100+50+850) = 1100 - 1000 = 100; idle delta = 50 -> 50%.
        QCOMPARE(qRound(TelemetryParser::computeCpuPercent(s1, s2)), 50);
        QCOMPARE(TelemetryParser::computeCpuPercent(s2, s1), -1.0);
    }

    void parsesMeminfoAndLoadAverage()
    {
        const QByteArray memRaw = QByteArrayLiteral(
            "MemTotal:       16000000 kB\n"
            "MemFree:         2000000 kB\n"
            "MemAvailable:    4000000 kB\n");
        const TelemetryMemoryStats mem = TelemetryParser::parseProcMeminfo(memRaw);
        QVERIFY(mem.valid);
        QCOMPARE(mem.totalBytes, quint64(16000000) * 1024ULL);
        QCOMPARE(mem.availableBytes, quint64(4000000) * 1024ULL);
        QCOMPARE(qRound(mem.usedPercent), 75);

        QCOMPARE(TelemetryParser::formatLoadAverage(QByteArrayLiteral("1.25 0.90 0.75 2/410 12345\n")),
                 QStringLiteral("1.25 · 0.90 · 0.75"));
        QCOMPARE(TelemetryParser::formatLoadAverage(QByteArrayLiteral("bad")), QString());
    }

    void handlesMissingAndPresentHwmonAndGpuSysfs()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        // Missing sensors report -1 gracefully.
        const TelemetryHwmonTemps emptyTemps = TelemetryParser::readHwmonTemperatures(dir.path());
        QCOMPARE(emptyTemps.cpuTempC, -1.0);
        QCOMPARE(emptyTemps.gpuTempC, -1.0);
        QCOMPARE(TelemetryParser::readGpuBusyPercent(dir.path()), -1.0);

        QDir root(dir.path());
        QVERIFY(root.mkpath(QStringLiteral("hwmon0")));
        QFile nameFile(dir.filePath(QStringLiteral("hwmon0/name")));
        QVERIFY(nameFile.open(QIODevice::WriteOnly));
        nameFile.write("k10temp\n");
        nameFile.close();
        QFile tempFile(dir.filePath(QStringLiteral("hwmon0/temp1_input")));
        QVERIFY(tempFile.open(QIODevice::WriteOnly));
        tempFile.write("61500\n");
        tempFile.close();

        QVERIFY(root.mkpath(QStringLiteral("card0/device")));
        QFile gpuBusy(dir.filePath(QStringLiteral("card0/device/gpu_busy_percent")));
        QVERIFY(gpuBusy.open(QIODevice::WriteOnly));
        gpuBusy.write("42\n");
        gpuBusy.close();

        const TelemetryHwmonTemps temps = TelemetryParser::readHwmonTemperatures(dir.path());
        QCOMPARE(qRound(temps.cpuTempC * 10), 615);
        QCOMPARE(temps.gpuTempC, -1.0);
        QCOMPARE(qRound(TelemetryParser::readGpuBusyPercent(dir.path())), 42);
    }

    void probesDrmGpuVendorsHwmonAndSuspendedNvidiaSafely()
    {
        QCOMPARE(TelemetryParser::vendorIdToSlug(QStringLiteral("0x1002")), QStringLiteral("amd"));
        QCOMPARE(TelemetryParser::vendorIdToSlug(QStringLiteral("0x8086")), QStringLiteral("intel"));
        QCOMPARE(TelemetryParser::vendorIdToSlug(QStringLiteral("0x10DE")), QStringLiteral("nvidia"));
        QCOMPARE(TelemetryParser::vendorIdToSlug(QStringLiteral("0x9999")), QString());

        QTemporaryDir amdDir;
        QVERIFY(amdDir.isValid());
        QDir amdRoot(amdDir.path());
        QVERIFY(amdRoot.mkpath(QStringLiteral("card0/device/hwmon/hwmon2")));
        auto writeText = [](const QString &path, const QByteArray &text) {
            QFile f(path);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(text);
        };
        writeText(amdDir.filePath(QStringLiteral("card0/device/vendor")), "0x1002\n");
        writeText(amdDir.filePath(QStringLiteral("card0/device/uevent")), "DRIVER=amdgpu\n");
        writeText(amdDir.filePath(QStringLiteral("card0/device/gpu_busy_percent")), "63\n");
        writeText(amdDir.filePath(QStringLiteral("card0/device/hwmon/hwmon2/temp1_input")), "57000\n");

        const TelemetryGpuInfo amdInfo = TelemetryParser::probeDrmGpu(amdDir.path(), amdDir.path());
        QVERIFY(amdInfo.available);
        QCOMPARE(amdInfo.vendor, QStringLiteral("amd"));
        QCOMPARE(qRound(amdInfo.busyPercent), 63);
        QCOMPARE(qRound(amdInfo.temperatureC), 57);
        QVERIFY(!amdInfo.nvidiaDriverActive);

        // Suspended NVIDIA card must not mark nvidiaDriverActive so D3cold dGPUs stay asleep.
        QTemporaryDir nvDir;
        QVERIFY(nvDir.isValid());
        QDir nvRoot(nvDir.path());
        QVERIFY(nvRoot.mkpath(QStringLiteral("card1/device/power")));
        writeText(nvDir.filePath(QStringLiteral("card1/device/vendor")), "0x10de\n");
        writeText(nvDir.filePath(QStringLiteral("card1/device/uevent")), "DRIVER=nvidia\n");
        writeText(nvDir.filePath(QStringLiteral("card1/device/power/runtime_status")), "suspended\n");
        const TelemetryGpuInfo nvSuspended = TelemetryParser::probeDrmGpu(nvDir.path(), nvDir.path());
        QCOMPARE(nvSuspended.vendor, QStringLiteral("nvidia"));
        QVERIFY(!nvSuspended.nvidiaDriverActive);

        // Active Intel card reads i915 hwmon temperature cleanly.
        QTemporaryDir intelDir;
        QVERIFY(intelDir.isValid());
        QDir intelRoot(intelDir.path());
        QVERIFY(intelRoot.mkpath(QStringLiteral("card0/device/hwmon/hwmon1")));
        writeText(intelDir.filePath(QStringLiteral("card0/device/vendor")), "0x8086\n");
        writeText(intelDir.filePath(QStringLiteral("card0/device/uevent")), "DRIVER=i915\n");
        writeText(intelDir.filePath(QStringLiteral("card0/device/hwmon/hwmon1/temp1_input")), "49000\n");
        const TelemetryGpuInfo intelInfo = TelemetryParser::probeDrmGpu(intelDir.path(), intelDir.path());
        QVERIFY(intelInfo.available);
        QCOMPARE(intelInfo.vendor, QStringLiteral("intel"));
        QCOMPARE(intelInfo.busyPercent, -1.0);
        QCOMPARE(qRound(intelInfo.temperatureC), 49);
    }
};

QTEST_MAIN(TelemetryParserTest)
#include "telemetry_parser_test.moc"
