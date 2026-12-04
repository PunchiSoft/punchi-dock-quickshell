// SPDX-License-Identifier: GPL-3.0-or-later
#include "energyparser.h"

#include <QDBusArgument>
#include <QDBusVariant>
#include <QtMath>

#include <algorithm>
#include <cmath>

namespace {
constexpr uint kUpowerTypeLinePower = 1;
constexpr uint kUpowerTypeBattery = 2;
constexpr uint kUpowerLevelUnknown = 0;

constexpr uint kUpowerStateUnknown = 0;
constexpr uint kUpowerStateCharging = 1;
constexpr uint kUpowerStateDischarging = 2;
constexpr uint kUpowerStateEmpty = 3;
constexpr uint kUpowerStateFullyCharged = 4;
constexpr uint kUpowerStatePendingCharge = 5;
constexpr uint kUpowerStatePendingDischarge = 6;

constexpr uint kInhibitionActiveFlag = 0x1;
constexpr uint kInhibitionAllowedFlag = 0x2;

QVariant unwrap(QVariant value)
{
    if (value.metaType().id() == qMetaTypeId<QDBusVariant>())
        value = value.value<QDBusVariant>().variant();
    return value;
}

bool validDouble(const QVariant &value, double *out)
{
    const QVariant unwrapped = unwrap(value);
    if (!unwrapped.isValid()) return false;
    const int typeId = unwrapped.metaType().id();
    if (typeId == QMetaType::Bool || typeId == QMetaType::QString) return false;
    bool ok = false;
    const double number = unwrapped.toDouble(&ok);
    if (!ok || !std::isfinite(number)) return false;
    *out = number;
    return true;
}

bool validUInt(const QVariant &value, uint *out)
{
    const QVariant unwrapped = unwrap(value);
    if (!unwrapped.isValid()) return false;
    const int typeId = unwrapped.metaType().id();
    if (typeId == QMetaType::Bool || typeId == QMetaType::QString) return false;
    bool ok = false;
    const uint number = unwrapped.toUInt(&ok);
    if (!ok) return false;
    *out = number;
    return true;
}

bool validBool(const QVariant &value, bool *out)
{
    const QVariant unwrapped = unwrap(value);
    if (unwrapped.metaType().id() != QMetaType::Bool) return false;
    *out = unwrapped.toBool();
    return true;
}

qint64 validInt64(const QVariant &value)
{
    const QVariant unwrapped = unwrap(value);
    if (!unwrapped.isValid()) return 0;
    bool ok = false;
    const qint64 number = unwrapped.toLongLong(&ok);
    return ok && number > 0 ? number : 0;
}

bool withinChargeThreshold(int percent, int chargeStopThreshold)
{
    return chargeStopThreshold > 0 && chargeStopThreshold <= 100
        && percent >= 0 && percent >= chargeStopThreshold - 1
        && percent <= chargeStopThreshold + 1;
}
}

namespace PunchiEnergy {

QVariantMap unwrapDbusMap(const QVariant &value)
{
    const QVariant unwrapped = unwrap(value);
    if (unwrapped.metaType().id() == qMetaTypeId<QDBusArgument>()) {
        QDBusArgument argument = unwrapped.value<QDBusArgument>();
        QVariantMap map;
        argument >> map;
        return map;
    }
    return unwrapped.toMap();
}

QString batteryTypeName(uint upowerType, const QString &nativePath)
{
    switch (upowerType) {
    case 1: return QStringLiteral("linePower");
    case 2: return QStringLiteral("battery");
    case 3: return QStringLiteral("ups");
    case 4: return QStringLiteral("monitor");
    case 5: return QStringLiteral("mouse");
    case 6: return QStringLiteral("keyboard");
    case 7: return QStringLiteral("pda");
    case 8: return QStringLiteral("phone");
    case 10: return QStringLiteral("tablet");
    case 12: return QStringLiteral("gamingInput");
    case 14: return QStringLiteral("touchpad");
    case 17: return QStringLiteral("headset");
    case 19: return QStringLiteral("headphones");
    case 26: return QStringLiteral("wearable");
    case 28: return QStringLiteral("bluetooth");
    default: break;
    }
    if (nativePath.startsWith(QStringLiteral("/org/bluez/")))
        return QStringLiteral("bluetooth");
    return QStringLiteral("unknown");
}

QString normalizeChargeState(uint upowerState, int percent, bool pluggedIn,
    int chargeStopThreshold)
{
    if (upowerState > kUpowerStatePendingDischarge)
        return QStringLiteral("unknown");
    if (upowerState == kUpowerStateCharging)
        return QStringLiteral("charging");
    if (upowerState == kUpowerStateDischarging)
        return QStringLiteral("discharging");
    if (upowerState == kUpowerStateFullyCharged)
        return QStringLiteral("fullyCharged");
    // Match KDE BatteryControlModel: when a charge-stop threshold is active,
    // UPower commonly reports PendingCharge/NoCharge near the stop limit.
    if (pluggedIn && withinChargeThreshold(percent, chargeStopThreshold))
        return QStringLiteral("fullyCharged");
    if (upowerState == kUpowerStateUnknown || upowerState == kUpowerStateEmpty
        || upowerState == kUpowerStatePendingCharge
        || upowerState == kUpowerStatePendingDischarge) {
        return QStringLiteral("notCharging");
    }
    return QStringLiteral("unknown");
}

QVariantMap parseBatteryDevice(const QString &path, const QVariantMap &properties,
    bool pluggedIn, int chargeStopThreshold)
{
    uint typeValue = 0;
    validUInt(properties.value(QStringLiteral("Type")), &typeValue);
    const QString nativePath = unwrap(properties.value(QStringLiteral("NativePath"))).toString();
    const QString typeName = batteryTypeName(typeValue, nativePath);

    bool present = false;
    validBool(properties.value(QStringLiteral("IsPresent")), &present);
    bool powerSupply = false;
    validBool(properties.value(QStringLiteral("PowerSupply")), &powerSupply);

    int percent = -1;
    uint batteryLevel = 1;
    const bool hasLevel = validUInt(properties.value(QStringLiteral("BatteryLevel")), &batteryLevel);
    double rawPercentage = -1.0;
    if ((!hasLevel || batteryLevel != kUpowerLevelUnknown)
        && validDouble(properties.value(QStringLiteral("Percentage")), &rawPercentage)
        && rawPercentage >= 0.0 && rawPercentage <= 100.0) {
        percent = qRound(rawPercentage);
    }

    int healthPercent = -1;
    double rawCapacity = 0.0;
    if (validDouble(properties.value(QStringLiteral("Capacity")), &rawCapacity)
        && rawCapacity > 0.0) {
        healthPercent = qBound(1, qRound(rawCapacity), 100);
    }

    double energy = 0.0;
    if (!validDouble(properties.value(QStringLiteral("Energy")), &energy) || energy < 0.0)
        energy = 0.0;
    double energyFull = 0.0;
    if (!validDouble(properties.value(QStringLiteral("EnergyFull")), &energyFull) || energyFull < 0.0)
        energyFull = 0.0;

    uint rawState = kUpowerStateUnknown;
    const bool hasState = validUInt(properties.value(QStringLiteral("State")), &rawState);
    const QString chargeState = hasState
        ? normalizeChargeState(rawState, percent, pluggedIn, chargeStopThreshold)
        : QStringLiteral("unknown");

    QVariantMap entry;
    entry.insert(QStringLiteral("path"), path);
    entry.insert(QStringLiteral("type"), typeName);
    entry.insert(QStringLiteral("isPrimary"), typeValue == kUpowerTypeBattery);
    entry.insert(QStringLiteral("present"), present);
    entry.insert(QStringLiteral("powerSupply"), powerSupply);
    entry.insert(QStringLiteral("percent"), percent);
    entry.insert(QStringLiteral("percentKnown"), percent >= 0);
    entry.insert(QStringLiteral("healthPercent"), healthPercent);
    entry.insert(QStringLiteral("healthKnown"), healthPercent > 0);
    entry.insert(QStringLiteral("energy"), energy);
    entry.insert(QStringLiteral("energyFull"), energyFull);
    entry.insert(QStringLiteral("chargeState"), chargeState);
    entry.insert(QStringLiteral("vendor"), unwrap(properties.value(QStringLiteral("Vendor"))).toString().trimmed());
    entry.insert(QStringLiteral("model"), unwrap(properties.value(QStringLiteral("Model"))).toString().trimmed());
    entry.insert(QStringLiteral("timeToEmptySec"), validInt64(properties.value(QStringLiteral("TimeToEmpty"))));
    entry.insert(QStringLiteral("timeToFullSec"), validInt64(properties.value(QStringLiteral("TimeToFull"))));
    return entry;
}

QVariantMap summarizeDevices(const QMap<QString, QVariantMap> &rawDevices,
    bool upowerOnBatteryKnown, bool upowerOnBattery,
    bool powerSaveKnown, bool powerSaveActive,
    int chargeStopThreshold, qint64 powerDevilRemainingMsec)
{
    bool anyLinePowerOnline = false;
    bool hasLinePower = false;
    bool prelimDischarging = false;

    QStringList sortedPaths = rawDevices.keys();
    std::sort(sortedPaths.begin(), sortedPaths.end());

    for (const QString &path : sortedPaths) {
        if (path.endsWith(QStringLiteral("/DisplayDevice"))) continue;
        const QVariantMap &props = rawDevices.value(path);
        uint typeValue = 0;
        if (!validUInt(props.value(QStringLiteral("Type")), &typeValue)) continue;
        if (typeValue == kUpowerTypeLinePower) {
            hasLinePower = true;
            bool online = false;
            if (validBool(props.value(QStringLiteral("Online")), &online) && online)
                anyLinePowerOnline = true;
        } else if (typeValue == kUpowerTypeBattery) {
            bool present = false;
            uint rawState = 0;
            if (validBool(props.value(QStringLiteral("IsPresent")), &present) && present
                && validUInt(props.value(QStringLiteral("State")), &rawState)
                && rawState == kUpowerStateDischarging) {
                prelimDischarging = true;
            }
        }
    }

    bool pluggedIn = true;
    if (upowerOnBatteryKnown)
        pluggedIn = !upowerOnBattery;
    else if (powerSaveKnown)
        pluggedIn = !powerSaveActive;
    else if (hasLinePower)
        pluggedIn = anyLinePowerOnline;
    else
        pluggedIn = !prelimDischarging;

    int effectiveStopThreshold = chargeStopThreshold;
    if (effectiveStopThreshold < 0) {
        for (const QString &path : sortedPaths) {
            if (path.endsWith(QStringLiteral("/DisplayDevice"))) continue;
            const QVariantMap &props = rawDevices.value(path);
            uint typeValue = 0;
            bool enabled = false;
            uint stop = 0;
            if (validUInt(props.value(QStringLiteral("Type")), &typeValue)
                && typeValue == kUpowerTypeBattery
                && validBool(props.value(QStringLiteral("ChargeThresholdEnabled")), &enabled)
                && enabled
                && validUInt(props.value(QStringLiteral("ChargeStopThreshold")), &stop)
                && stop > 0 && stop <= 100) {
                effectiveStopThreshold = static_cast<int>(stop);
                break;
            }
        }
    }

    QVariantList primaryList;
    QVariantList peripheralList;

    bool hasInternalBatteries = false;
    bool hasCumulative = false;
    double totalEnergy = 0.0;
    double totalEnergyFull = 0.0;
    double sumPercentages = 0.0;
    int presentPrimaryCount = 0;
    int knownPercentageCount = 0;
    bool allFullyCharged = true;
    bool anyCharging = false;
    bool anyDischarging = false;
    bool anyNotCharging = false;
    bool anyUnknownState = false;
    int healthSum = 0;
    int healthCount = 0;
    qint64 singleRemainingMsec = -1;

    for (const QString &path : sortedPaths) {
        if (path.endsWith(QStringLiteral("/DisplayDevice"))) continue;
        const QVariantMap &props = rawDevices.value(path);
        uint typeValue = 0;
        if (!validUInt(props.value(QStringLiteral("Type")), &typeValue)) continue;
        if (typeValue == kUpowerTypeLinePower) continue;

        const QVariantMap entry = parseBatteryDevice(path, props, pluggedIn, effectiveStopThreshold);
        if (entry.value(QStringLiteral("isPrimary")).toBool()) {
            primaryList.append(entry);
            hasInternalBatteries = true;
            if (entry.value(QStringLiteral("present")).toBool()) {
                hasCumulative = true;
                ++presentPrimaryCount;
                totalEnergy += entry.value(QStringLiteral("energy")).toDouble();
                totalEnergyFull += entry.value(QStringLiteral("energyFull")).toDouble();
                if (entry.value(QStringLiteral("percentKnown")).toBool()) {
                    sumPercentages += entry.value(QStringLiteral("percent")).toInt();
                    ++knownPercentageCount;
                }
                if (entry.value(QStringLiteral("healthKnown")).toBool()) {
                    healthSum += entry.value(QStringLiteral("healthPercent")).toInt();
                    ++healthCount;
                }
                const QString state = entry.value(QStringLiteral("chargeState")).toString();
                allFullyCharged = allFullyCharged && state == QStringLiteral("fullyCharged");
                anyCharging = anyCharging || state == QStringLiteral("charging");
                anyDischarging = anyDischarging || state == QStringLiteral("discharging");
                anyNotCharging = anyNotCharging || state == QStringLiteral("notCharging");
                anyUnknownState = anyUnknownState || state == QStringLiteral("unknown");

                if (presentPrimaryCount == 1) {
                    if (state == QStringLiteral("discharging")
                        && entry.value(QStringLiteral("timeToEmptySec")).toLongLong() > 0) {
                        singleRemainingMsec = entry.value(QStringLiteral("timeToEmptySec")).toLongLong() * 1000;
                    } else if (state == QStringLiteral("charging")
                        && entry.value(QStringLiteral("timeToFullSec")).toLongLong() > 0) {
                        singleRemainingMsec = entry.value(QStringLiteral("timeToFullSec")).toLongLong() * 1000;
                    }
                } else {
                    singleRemainingMsec = -1;
                }
            }
        } else {
            peripheralList.append(entry);
        }
    }

    QVariantList batteries = primaryList;
    batteries.append(peripheralList);

    int percent = -1;
    QString chargeState = QStringLiteral("unknown");
    int healthPercent = -1;

    if (hasCumulative) {
        if (presentPrimaryCount == 1 && knownPercentageCount == 1)
            percent = qRound(sumPercentages);
        else if (totalEnergyFull > 0.0 && totalEnergy >= 0.0)
            percent = qBound(0, qRound(totalEnergy / totalEnergyFull * 100.0), 100);
        else if (knownPercentageCount == presentPrimaryCount && presentPrimaryCount > 0)
            percent = qRound(sumPercentages / static_cast<double>(presentPrimaryCount));

        if (allFullyCharged && !anyUnknownState)
            chargeState = QStringLiteral("fullyCharged");
        else if (anyCharging)
            chargeState = QStringLiteral("charging");
        else if (anyDischarging)
            chargeState = QStringLiteral("discharging");
        else if (anyNotCharging) {
            if (pluggedIn && withinChargeThreshold(percent, effectiveStopThreshold))
                chargeState = QStringLiteral("fullyCharged");
            else
                chargeState = QStringLiteral("notCharging");
        }

        if (healthCount > 0)
            healthPercent = qBound(1, qRound(static_cast<double>(healthSum) / static_cast<double>(healthCount)), 100);
    }

    qint64 remainingMsec = powerDevilRemainingMsec >= 0 ? powerDevilRemainingMsec : singleRemainingMsec;
    if (chargeState == QStringLiteral("fullyCharged") || !hasCumulative)
        remainingMsec = 0;

    QVariantMap summary;
    summary.insert(QStringLiteral("batteries"), batteries);
    summary.insert(QStringLiteral("hasBatteries"), !batteries.isEmpty());
    summary.insert(QStringLiteral("hasInternalBatteries"), hasInternalBatteries);
    summary.insert(QStringLiteral("hasCumulative"), hasCumulative);
    summary.insert(QStringLiteral("percent"), percent);
    summary.insert(QStringLiteral("percentKnown"), percent >= 0);
    summary.insert(QStringLiteral("pluggedIn"), pluggedIn);
    summary.insert(QStringLiteral("chargeState"), chargeState);
    summary.insert(QStringLiteral("healthPercent"), healthPercent);
    summary.insert(QStringLiteral("healthKnown"), healthPercent > 0);
    summary.insert(QStringLiteral("remainingMsec"), remainingMsec);
    summary.insert(QStringLiteral("chargeStopThreshold"), effectiveStopThreshold);
    return summary;
}

QVariantList parseRequestedInhibitions(const QVariant &value)
{
    QVariantList result;
    const QVariant unwrapped = unwrap(value);
    if (unwrapped.metaType().id() != qMetaTypeId<QDBusArgument>())
        return result;
    const QDBusArgument arrayArg = unwrapped.value<QDBusArgument>();
    if (arrayArg.currentType() != QDBusArgument::ArrayType)
        return result;
    arrayArg.beginArray();
    while (!arrayArg.atEnd()) {
        QString what;
        QString who;
        QString why;
        QString mode;
        uint flags = 0;
        arrayArg.beginStructure();
        arrayArg >> what >> who >> why >> mode >> flags;
        arrayArg.endStructure();
        QVariantMap item;
        item.insert(QStringLiteral("what"), what);
        item.insert(QStringLiteral("who"), who);
        item.insert(QStringLiteral("why"), why);
        item.insert(QStringLiteral("mode"), mode);
        item.insert(QStringLiteral("active"), (flags & kInhibitionActiveFlag) != 0);
        item.insert(QStringLiteral("allowed"), (flags & kInhibitionAllowedFlag) != 0);
        result.append(item);
    }
    arrayArg.endArray();
    return result;
}

QVariantList parseProfileHolds(const QVariant &value)
{
    QVariantList result;
    const QVariant unwrapped = unwrap(value);
    if (unwrapped.metaType().id() == qMetaTypeId<QDBusArgument>()) {
        const QDBusArgument arrayArg = unwrapped.value<QDBusArgument>();
        if (arrayArg.currentType() != QDBusArgument::ArrayType)
            return result;
        arrayArg.beginArray();
        while (!arrayArg.atEnd()) {
            QVariantMap raw;
            arrayArg >> raw;
            QVariantMap item;
            item.insert(QStringLiteral("applicationId"), raw.value(QStringLiteral("ApplicationId")).toString());
            item.insert(QStringLiteral("profile"), raw.value(QStringLiteral("Profile")).toString());
            item.insert(QStringLiteral("reason"), raw.value(QStringLiteral("Reason")).toString());
            result.append(item);
        }
        arrayArg.endArray();
        return result;
    }
    const QVariantList list = unwrapped.toList();
    for (const QVariant &entry : list) {
        const QVariantMap raw = entry.toMap();
        QVariantMap item;
        item.insert(QStringLiteral("applicationId"), raw.value(QStringLiteral("ApplicationId")).toString());
        item.insert(QStringLiteral("profile"), raw.value(QStringLiteral("Profile")).toString());
        item.insert(QStringLiteral("reason"), raw.value(QStringLiteral("Reason")).toString());
        result.append(item);
    }
    return result;
}

QString classifyDbusError(const QString &errorName)
{
    if (errorName.contains(QStringLiteral("ServiceUnknown"))
        || errorName.contains(QStringLiteral("NameHasNoOwner"))) {
        return QStringLiteral("unavailable");
    }
    if (errorName.contains(QStringLiteral("TimedOut"))
        || errorName.contains(QStringLiteral("NoReply"))) {
        return QStringLiteral("timeout");
    }
    if (errorName.contains(QStringLiteral("AccessDenied"))
        || errorName.contains(QStringLiteral("NotAuthorized"))
        || errorName.contains(QStringLiteral("InvalidArgs"))
        || errorName.contains(QStringLiteral("NotSupported"))) {
        return QStringLiteral("rejected");
    }
    return QStringLiteral("failed");
}

}
