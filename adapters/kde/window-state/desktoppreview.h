// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QAbstractItemModel>
#include <QJsonArray>
#include <QJsonObject>
#include <QRect>
#include <algorithm>
#include "taskidentity.h"

inline QJsonArray desktopPreviewWindows(const QAbstractItemModel &model, const QString &activity)
{
    constexpr int maxWindows = 128;
    const auto roles = model.roleNames();
    const int geometry = roles.key("Geometry", -1);
    const int desktops = roles.key("VirtualDesktops", -1);
    const int pinned = roles.key("IsOnAllVirtualDesktops", -1);
    const int z = roles.key("StackingOrder", -1);
    const int activities = roles.key("Activities", -1);
    const int window = roles.key("IsWindow", -1);
    if (geometry < 0 || desktops < 0 || pinned < 0 || window < 0
        || (activities < 0 && !activity.isEmpty()))
        return {};

    const int active = roles.key("IsActive", -1);
    const int minimized = roles.key("IsMinimized", -1);
    const int skipTaskbar = roles.key("SkipTaskbar", -1);
    const int protectedWindow = roles.key("IsExcludedFromCapture", -1);
    const int winIdsRole = roles.key("WinIdList", -1);
    QList<QPair<int, QJsonObject>> ordered;
    for (int row = 0; row < model.rowCount() && ordered.size() < maxWindows; ++row) {
        const auto index = model.index(row, 0);
        if (!index.data(window).toBool()
            || index.data(skipTaskbar).toBool() || index.data(protectedWindow).toBool())
            continue;
        const bool isMinimized = minimized >= 0 && index.data(minimized).toBool();
        const QStringList assignedActivities = index.data(activities).toStringList();
        if (!activity.isEmpty() && !assignedActivities.isEmpty()
            && !assignedActivities.contains(activity))
            continue;
        const QRect rect = index.data(geometry).toRect();
        if (!isMinimized && (rect.isEmpty() || rect.x() < -100000 || rect.x() > 100000 || rect.y() < -100000
            || rect.y() > 100000 || rect.width() > 32768 || rect.height() > 32768))
            continue;
        const bool onAll = index.data(pinned).toBool();
        const QVariantList assignedDesktops = index.data(desktops).toList();
        if (assignedDesktops.size() > 128)
            continue;
        QJsonArray ids;
        for (const QVariant &value : assignedDesktops) {
            const QString id = value.toString();
            if (!id.isEmpty() && id.size() <= 128)
                ids.append(id);
        }
        if (!onAll && ids.isEmpty())
            continue;
        QString winId;
        if (winIdsRole >= 0) {
            const QVariantList winIds = index.data(winIdsRole).toList();
            for (const QVariant &v : winIds) {
                const QString candidate = v.toString();
                if (!candidate.isEmpty() && candidate.size() <= 128) {
                    winId = candidate;
                    break;
                }
            }
        }
        const QString title = index.data(Qt::DisplayRole).toString().trimmed().left(160);
        const QStringList appIds = taskApplicationIds(model, index, roles);
        const QString appId = appIds.isEmpty() ? QString() : appIds.first();
        ordered.append({index.data(z).toInt(), {
            {QStringLiteral("desktops"), ids}, {QStringLiteral("pinned"), onAll},
            {QStringLiteral("minimized"), isMinimized},
            {QStringLiteral("active"), !isMinimized && active >= 0 && index.data(active).toBool()},
            {QStringLiteral("title"), title},
            {QStringLiteral("appId"), appId},
            {QStringLiteral("winId"), winId},
            {QStringLiteral("x"), rect.x()}, {QStringLiteral("y"), rect.y()},
            {QStringLiteral("width"), rect.width()}, {QStringLiteral("height"), rect.height()},
        }});
    }
    std::stable_sort(ordered.begin(), ordered.end(), [](const auto &left, const auto &right) {
        return left.first < right.first;
    });
    QJsonArray windows;
    for (const auto &entry : ordered)
        windows.append(entry.second);
    return windows;
}
