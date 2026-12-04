// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>

#include "power/energyparser.h"

using namespace PunchiEnergy;

namespace {
QVariantMap makeDevice(uint type, bool present, bool powerSupply,
    double percentage, uint state, double capacity,
    double energy = 0.0, double energyFull = 0.0,
    const QString &vendor = QString(), const QString &model = QString(),
    uint batteryLevel = 1, bool chargeThresholdEnabled = false,
    uint chargeStopThreshold = 0)
{
    QVariantMap props;
    props.insert(QStringLiteral("Type"), type);
    props.insert(QStringLiteral("IsPresent"), present);
    props.insert(QStringLiteral("PowerSupply"), powerSupply);
    props.insert(QStringLiteral("Percentage"), percentage);
    props.insert(QStringLiteral("State"), state);
    props.insert(QStringLiteral("Capacity"), capacity);
    props.insert(QStringLiteral("Energy"), energy);
    props.insert(QStringLiteral("EnergyFull"), energyFull);
    props.insert(QStringLiteral("Vendor"), vendor);
    props.insert(QStringLiteral("Model"), model);
    props.insert(QStringLiteral("BatteryLevel"), batteryLevel);
    props.insert(QStringLiteral("ChargeThresholdEnabled"), chargeThresholdEnabled);
    props.insert(QStringLiteral("ChargeStopThreshold"), chargeStopThreshold);
    return props;
}

QVariantMap makeLinePower(bool online)
{
    QVariantMap props;
    props.insert(QStringLiteral("Type"), uint(1));
    props.insert(QStringLiteral("Online"), online);
    return props;
}
}

class EnergyControlTest : public QObject
{
    Q_OBJECT
private slots:
    void noBatteryDesktopDeviceReportsEmptySummary();
    void missingHealthStaysUnavailableInsteadOfZero();
    void unknownBatteryLevelMarksPercentUnknown();
    void chargeStopThresholdNormalizesPendingChargeToFullyCharged();
    void multiBatteryAggregatesEnergyAndAveragesKnownHealth();
    void peripheralOnlyBatteryDoesNotClaimCumulativeInternalBattery();
    void displayDevicePathIsIgnoredInDeviceSummary();
    void acAndBatteryStatesTransitionCleanly();
    void dbusErrorsClassifyCleanly();
};

void EnergyControlTest::noBatteryDesktopDeviceReportsEmptySummary()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/line_power_ACAD"),
        makeLinePower(true));

    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 100, 0);
    QCOMPARE(summary.value(QStringLiteral("hasBatteries")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("hasInternalBatteries")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("hasCumulative")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("percentKnown")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("percent")).toInt(), -1);
    QCOMPARE(summary.value(QStringLiteral("healthKnown")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("healthPercent")).toInt(), -1);
    QCOMPARE(summary.value(QStringLiteral("pluggedIn")).toBool(), true);
    QCOMPARE(summary.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("unknown"));
}

void EnergyControlTest::missingHealthStaysUnavailableInsteadOfZero()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 82.4, 2, 0.0, 41.0, 50.0));

    const QVariantMap summary = summarizeDevices(devices, true, true, true, true, 100, 3600000);
    QCOMPARE(summary.value(QStringLiteral("hasCumulative")).toBool(), true);
    QCOMPARE(summary.value(QStringLiteral("percentKnown")).toBool(), true);
    QCOMPARE(summary.value(QStringLiteral("percent")).toInt(), 82);
    QCOMPARE(summary.value(QStringLiteral("healthKnown")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("healthPercent")).toInt(), -1);
    QCOMPARE(summary.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("discharging"));
    QCOMPARE(summary.value(QStringLiteral("remainingMsec")).toLongLong(), qint64(3600000));
}

void EnergyControlTest::unknownBatteryLevelMarksPercentUnknown()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 50.0, 0, 95.0, 0.0, 0.0, QString(), QString(), 0));

    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 100, 0);
    QCOMPARE(summary.value(QStringLiteral("percentKnown")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("percent")).toInt(), -1);
    QCOMPARE(summary.value(QStringLiteral("healthKnown")).toBool(), true);
    QCOMPARE(summary.value(QStringLiteral("healthPercent")).toInt(), 95);
    QCOMPARE(summary.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("notCharging"));
}

void EnergyControlTest::chargeStopThresholdNormalizesPendingChargeToFullyCharged()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 79.0, 5, 94.9, 40.0, 50.0,
            QString(), QString(), 1, true, 80));

    // PowerDevil reports stop threshold 80 while UPower reports PendingCharge (5) at 79%.
    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 80, 120000);
    QCOMPARE(summary.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("fullyCharged"));
    QCOMPARE(summary.value(QStringLiteral("remainingMsec")).toLongLong(), qint64(0));

    // UPower fallback when PowerDevil is absent (chargeStopThreshold == -1).
    const QVariantMap upowerFallback = summarizeDevices(devices, true, false, false, false, -1, -1);
    QCOMPARE(upowerFallback.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("fullyCharged"));
    QCOMPARE(upowerFallback.value(QStringLiteral("chargeStopThreshold")).toInt(), 80);
}

void EnergyControlTest::multiBatteryAggregatesEnergyAndAveragesKnownHealth()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT0"),
        makeDevice(2, true, true, 100.0, 4, 90.0, 20.0, 20.0));
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 50.0, 1, 80.0, 30.0, 60.0));

    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 100, 900000);
    // Weighted energy: (20 + 30) / (20 + 60) = 62.5 -> 63%.
    QCOMPARE(summary.value(QStringLiteral("percent")).toInt(), 63);
    QCOMPARE(summary.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("charging"));
    QCOMPARE(summary.value(QStringLiteral("healthPercent")).toInt(), 85);
}

void EnergyControlTest::peripheralOnlyBatteryDoesNotClaimCumulativeInternalBattery()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/mouse_hid"),
        makeDevice(5, true, false, 65.0, 2, 0.0, 0.0, 0.0,
            QStringLiteral("Logitech"), QStringLiteral("MX Master")));

    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 100, 0);
    QCOMPARE(summary.value(QStringLiteral("hasBatteries")).toBool(), true);
    QCOMPARE(summary.value(QStringLiteral("hasInternalBatteries")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("hasCumulative")).toBool(), false);
    QCOMPARE(summary.value(QStringLiteral("percentKnown")).toBool(), false);
    const QVariantList batteries = summary.value(QStringLiteral("batteries")).toList();
    QCOMPARE(batteries.size(), 1);
    QCOMPARE(batteries.first().toMap().value(QStringLiteral("type")).toString(),
        QStringLiteral("mouse"));
    QCOMPARE(batteries.first().toMap().value(QStringLiteral("percent")).toInt(), 65);
    QCOMPARE(batteries.first().toMap().value(QStringLiteral("healthKnown")).toBool(), false);
}

void EnergyControlTest::displayDevicePathIsIgnoredInDeviceSummary()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/DisplayDevice"),
        makeDevice(2, true, true, 96.0, 4, 0.0));
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 96.0, 4, 95.0));

    const QVariantMap summary = summarizeDevices(devices, true, false, false, false, 100, 0);
    QCOMPARE(summary.value(QStringLiteral("batteries")).toList().size(), 1);
    QCOMPARE(summary.value(QStringLiteral("healthPercent")).toInt(), 95);
}

void EnergyControlTest::acAndBatteryStatesTransitionCleanly()
{
    QMap<QString, QVariantMap> devices;
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/line_power_ACAD"),
        makeLinePower(false));
    devices.insert(QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1"),
        makeDevice(2, true, true, 72.0, 2, 95.0));

    const QVariantMap discharging = summarizeDevices(devices, true, true, false, false, 100, 5400000);
    QCOMPARE(discharging.value(QStringLiteral("pluggedIn")).toBool(), false);
    QCOMPARE(discharging.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("discharging"));
    QCOMPARE(discharging.value(QStringLiteral("remainingMsec")).toLongLong(), qint64(5400000));

    devices[QStringLiteral("/org/freedesktop/UPower/devices/line_power_ACAD")] = makeLinePower(true);
    devices[QStringLiteral("/org/freedesktop/UPower/devices/battery_BAT1")] =
        makeDevice(2, true, true, 73.0, 1, 95.0);
    const QVariantMap charging = summarizeDevices(devices, true, false, false, false, 100, 1800000);
    QCOMPARE(charging.value(QStringLiteral("pluggedIn")).toBool(), true);
    QCOMPARE(charging.value(QStringLiteral("chargeState")).toString(),
        QStringLiteral("charging"));
}

void EnergyControlTest::dbusErrorsClassifyCleanly()
{
    QCOMPARE(classifyDbusError(QStringLiteral("org.freedesktop.DBus.Error.ServiceUnknown")),
        QStringLiteral("unavailable"));
    QCOMPARE(classifyDbusError(QStringLiteral("org.freedesktop.DBus.Error.NoReply")),
        QStringLiteral("timeout"));
    QCOMPARE(classifyDbusError(QStringLiteral("org.freedesktop.DBus.Error.AccessDenied")),
        QStringLiteral("rejected"));
    QCOMPARE(classifyDbusError(QStringLiteral("org.freedesktop.DBus.Error.Failed")),
        QStringLiteral("failed"));
}

QTEST_MAIN(EnergyControlTest)
#include "energy_control_test.moc"
