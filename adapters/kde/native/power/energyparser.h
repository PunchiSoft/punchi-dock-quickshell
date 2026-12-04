// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QMap>
#include <QString>
#include <QVariant>
#include <QVariantList>
#include <QVariantMap>

// Pure parsing and aggregation of UPower device properties and PowerDevil
// policy metadata. Missing health, unknown percentages and unavailable providers
// remain explicit rather than fabricated.
namespace PunchiEnergy {

QString batteryTypeName(uint upowerType, const QString &nativePath = QString());

QString normalizeChargeState(uint upowerState, int percent, bool pluggedIn,
    int chargeStopThreshold);

QVariantMap parseBatteryDevice(const QString &path, const QVariantMap &properties,
    bool pluggedIn, int chargeStopThreshold);

QVariantMap summarizeDevices(const QMap<QString, QVariantMap> &rawDevices,
    bool upowerOnBatteryKnown, bool upowerOnBattery,
    bool powerSaveKnown, bool powerSaveActive,
    int chargeStopThreshold, qint64 powerDevilRemainingMsec);

QVariantList parseRequestedInhibitions(const QVariant &value);

QVariantList parseProfileHolds(const QVariant &value);

QVariantMap unwrapDbusMap(const QVariant &value);

QString classifyDbusError(const QString &errorName);

}
