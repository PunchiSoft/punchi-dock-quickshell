// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QAbstractItemModel>
#include <QRegularExpression>
#include <QUrl>
#include "../native/applications/desktopentry.h"

inline bool isValidWindowHandle(const QString &handle)
{
    static const QRegularExpression pattern(QStringLiteral("^[A-Za-z0-9_{}-]{8,128}$"));
    return !handle.isEmpty() && pattern.match(handle).hasMatch();
}

inline QString primaryWindowHandle(const QAbstractItemModel &model, const QModelIndex &index,
    const QHash<int, QByteArray> &roles)
{
    const int winIdsRole = roles.key("WinIdList", -1);
    if (winIdsRole < 0) return {};
    const QVariantList values = model.data(index, winIdsRole).toList();
    for (const QVariant &value : values) {
        const QString handle = value.toString().trimmed();
        if (isValidWindowHandle(handle)) return handle;
    }
    return {};
}

inline QString normalizedApplicationId(QString id)
{
    // Some packages install "<id>.desktop.desktop"; strip every trailing
    // suffix so a window's StartupWMClass still matches its catalogue row.
    while (id.endsWith(QLatin1String(".desktop"))) id.chop(8);
    return isValidDesktopId(id) ? id : QString();
}

QString resolvedTaskDesktopId(const QString &appId, const QUrl &launcher);

inline QStringList taskApplicationIds(const QAbstractItemModel &model, const QModelIndex &index,
                                     const QHash<int, QByteArray> &roles)
{
    QStringList ids;
    const QString rawId = model.data(index, roles.key("AppId", -1)).toString();
    const QUrl launcher = model.data(index, roles.key("LauncherUrlWithoutIcon", -1)).toUrl();
    const QString resolved = resolvedTaskDesktopId(rawId, launcher);
    if (!resolved.isEmpty()) return {resolved};
    const QString appId = normalizedApplicationId(rawId);
    if (!appId.isEmpty()) ids.append(appId);
    if (launcher.scheme() == QLatin1String("applications")
        || (launcher.isLocalFile() && launcher.fileName().endsWith(QLatin1String(".desktop")))) {
        const QString launcherId = normalizedApplicationId(launcher.fileName());
        if (!launcherId.isEmpty() && !ids.contains(launcherId)) ids.append(launcherId);
    }
    return ids;
}

inline QStringList plasmaWindowApplicationIds(const QString &rawAppId, const QString &resourceName = {})
{
    QStringList ids;
    const auto addCandidate = [&](const QString &value) {
        const QString trimmed = value.trimmed();
        if (trimmed.isEmpty()) return;
        const QString resolved = resolvedTaskDesktopId(trimmed, QUrl());
        if (!resolved.isEmpty() && !ids.contains(resolved)) ids.append(resolved);
        const QString normalized = normalizedApplicationId(trimmed);
        if (!normalized.isEmpty() && !ids.contains(normalized)) ids.append(normalized);
        if (!ids.contains(trimmed)) ids.append(trimmed);
    };
    addCandidate(rawAppId);
    if (resourceName != rawAppId) addCandidate(resourceName);
    return ids;
}
