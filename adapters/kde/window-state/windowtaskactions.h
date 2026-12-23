// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "taskidentity.h"
#include <QAbstractItemModel>
#include <QJsonObject>
#include <QVariantList>

QJsonObject windowActionsSnapshot(const QAbstractItemModel *model, bool available,
    const QVariantList &desktopIds, const QStringList &desktopNames, const QVariant &currentDesktop);
QJsonArray windowGroupSnapshot(const QAbstractItemModel *model, const QString &desktopId,
    const QString &activity = {});
QJsonArray activitiesSnapshot(const QObject *activityInfo, bool available);
QJsonObject windowActionRequest(QAbstractItemModel *model, bool available,
    const QVariantList &desktopIds, const QJsonObject &request);
