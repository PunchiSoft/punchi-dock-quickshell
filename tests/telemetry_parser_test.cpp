// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QTemporaryDir>
#include <QFile>
#include "adapters/kde/native/telemetry/telemetryparser.h"

class TelemetryParserTest : public QObject
{
    Q_OBJECT
private slots:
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
};

QTEST_MAIN(TelemetryParserTest)
#include "telemetry_parser_test.moc"
