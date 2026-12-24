// SPDX-License-Identifier: GPL-3.0-or-later
#include "activationdecision.h"
#include <QDateTime>
#include <QMetaObject>
#include <climits>
#include <cmath>

namespace {
bool matchesApplicationId(const QStringList &taskIds, const QString &target)
{
    for (const QString &candidate : taskIds) {
        if (candidate.compare(target, Qt::CaseInsensitive) == 0) return true;
    }
    return false;
}

QString resolveApplicationId(const QString &raw)
{
    const QString id = normalizedApplicationId(raw);
    if (id.isEmpty()) return {};
    const QString resolved = resolvedTaskDesktopId(id, QUrl());
    return !resolved.isEmpty() ? resolved : id;
}

QList<QModelIndex> applicationWindows(const QAbstractItemModel &model, const QString &id)
{
    QList<QModelIndex> windows;
    const auto roles = model.roleNames();
    for (int row = 0; row < model.rowCount(); ++row) {
        const auto index = model.index(row, 0);
        if (model.data(index, roles.key("IsWindow", -1)).toBool()
            && !model.data(index, roles.key("SkipTaskbar", -1)).toBool()
            && !model.data(index, roles.key("IsGroupParent", -1)).toBool()
            && matchesApplicationId(taskApplicationIds(model, index, roles), id)) windows.append(index);
    }
    return windows;
}

bool applicationStarting(const QAbstractItemModel &model, const QString &id)
{
    const auto roles = model.roleNames();
    if (!roles.values().contains("IsStartup")) return false;
    for (int row = 0; row < model.rowCount(); ++row) {
        const auto index = model.index(row, 0);
        if (model.data(index, roles.key("IsStartup", -1)).toBool()
            && matchesApplicationId(taskApplicationIds(model, index, roles), id)) return true;
    }
    return false;
}
}

bool supportsWindowActivation(const QAbstractItemModel *model)
{
    if (!model || model->rowCount() > 4096) return false;
    const auto roles = model->roleNames().values();
    return roles.contains("IsWindow") && (roles.contains("AppId") || roles.contains("LauncherUrlWithoutIcon"))
        && model->metaObject()->indexOfMethod("requestActivate(QModelIndex)") >= 0;
}

QModelIndex applicationWindow(const QAbstractItemModel &model, const QString &desktopId)
{
    const QString id = resolveApplicationId(desktopId);
    if (id.isEmpty() || model.rowCount() > 4096) return {};
    const auto roles = model.roleNames();
    if (!roles.values().contains("IsWindow")) return {};
    QModelIndex best;
    qint64 lastActivated = LLONG_MIN;
    for (const auto &index : applicationWindows(model, id)) {
        // Prefer the active matching window so a click can minimize it.
        if (model.data(index, roles.key("IsActive", -1)).toBool()) return index;
        const auto stamp = model.data(index, roles.key("LastActivated", -1)).toDateTime();
        const qint64 time = stamp.isValid() ? stamp.toMSecsSinceEpoch() : LLONG_MIN;
        if (!best.isValid() || time > lastActivated) { best = index; lastActivated = time; }
    }
    return best;
}

QModelIndex exactApplicationWindow(const QAbstractItemModel &model, const QString &desktopId,
    const QString &winId, const QString &activity)
{
    const QString id = normalizedApplicationId(desktopId);
    const QString handle = winId.trimmed();
    if (id.isEmpty() || !isValidWindowHandle(handle) || model.rowCount() > 4096) return {};
    const auto roles = model.roleNames();
    const int windowRole = roles.key("IsWindow", -1);
    const int skipRole = roles.key("SkipTaskbar", -1);
    const int groupRole = roles.key("IsGroupParent", -1);
    const int winIdsRole = roles.key("WinIdList", -1);
    const int activitiesRole = roles.key("Activities", -1);
    if (windowRole < 0 || winIdsRole < 0) return {};
    if (!activity.isEmpty() && activitiesRole < 0) return {};
    for (int row = 0; row < model.rowCount(); ++row) {
        const auto index = model.index(row, 0);
        if (!model.data(index, windowRole).toBool()
            || (skipRole >= 0 && model.data(index, skipRole).toBool())
            || (groupRole >= 0 && model.data(index, groupRole).toBool())
            || !taskApplicationIds(model, index, roles).contains(id)) continue;
        if (!activity.isEmpty()) {
            const QStringList assigned = model.data(index, activitiesRole).toStringList();
            if (!assigned.isEmpty() && !assigned.contains(activity)) continue;
        }
        const QVariantList handles = model.data(index, winIdsRole).toList();
        for (const QVariant &candidate : handles) {
            if (candidate.toString().trimmed() == handle) return index;
        }
    }
    return {};
}

QJsonObject activateWindowRequest(QAbstractItemModel *model, bool available, const QJsonObject &request)
{
    const double number = request.value(QStringLiteral("requestId")).toDouble();
    if (!request.value(QStringLiteral("requestId")).isDouble() || !std::isfinite(number)
        || number < 1 || number > INT_MAX || std::floor(number) != number) return {};
    const QString id = normalizedApplicationId(request.value(QStringLiteral("desktopId")).toString());
    const QString winId = request.value(QStringLiteral("winId")).toString().trimmed();
    const QString type = request.value(QStringLiteral("type")).toString();
    const bool newInstance = type == QLatin1String("new-instance");
    const bool activateSpecific = type == QLatin1String("activate-window");
    const bool strict = request.value(QStringLiteral("strict")).toBool();
    QString status = QStringLiteral("rejected");
    if (request.value(QStringLiteral("version")).toInt() == 1 && activateSpecific && strict) {
        if (id.isEmpty() || !isValidWindowHandle(winId)) status = QStringLiteral("rejected");
        else if (!available || !supportsWindowActivation(model)) status = QStringLiteral("unavailable");
        else {
            const QModelIndex index = exactApplicationWindow(*model, id, winId);
            if (!index.isValid()) status = QStringLiteral("not-found");
            else {
                status = model->metaObject()->indexOfMethod("requestActivate(QModelIndex)") >= 0
                    && QMetaObject::invokeMethod(model, "requestActivate", Qt::DirectConnection, Q_ARG(QModelIndex, index))
                    ? QStringLiteral("activated") : QStringLiteral("unavailable");
            }
        }
    } else if (request.value(QStringLiteral("version")).toInt() == 1 && activateSpecific && (!winId.isEmpty() || !id.isEmpty())) {
        if (!available || !supportsWindowActivation(model)) status = QStringLiteral("unavailable");
        else {
            QModelIndex index;
            if (!winId.isEmpty()) {
                const auto roles = model->roleNames();
                const int winIdsRole = roles.key("WinIdList", -1);
                const int windowRole = roles.key("IsWindow", -1);
                if (winIdsRole >= 0 && windowRole >= 0) {
                    for (int row = 0; row < model->rowCount(); ++row) {
                        const auto candidate = model->index(row, 0);
                        if (!model->data(candidate, windowRole).toBool()) continue;
                        if (model->data(candidate, winIdsRole).toList().contains(winId)) {
                            index = candidate;
                            break;
                        }
                    }
                }
            }
            if (!index.isValid() && !id.isEmpty())
                index = applicationWindow(*model, id);
            if (!index.isValid()) status = QStringLiteral("not-found");
            else {
                status = model->metaObject()->indexOfMethod("requestActivate(QModelIndex)") >= 0
                    && QMetaObject::invokeMethod(model, "requestActivate", Qt::DirectConnection, Q_ARG(QModelIndex, index))
                    ? QStringLiteral("activated") : QStringLiteral("unavailable");
            }
        }
    } else if (request.value(QStringLiteral("version")).toInt() == 1
        && (type == QLatin1String("activate") || newInstance) && !id.isEmpty()) {
        if (!available || !supportsWindowActivation(model)) status = QStringLiteral("unavailable");
        else {
            auto index = applicationWindow(*model, id);
            const QString resolvedId = resolveApplicationId(id);
            if (!index.isValid()) status = !newInstance && applicationStarting(*model, resolvedId)
                ? QStringLiteral("starting") : QStringLiteral("not-found");
            else {
                const auto roles = model->roleNames();
                const auto windows = applicationWindows(*model, resolvedId);
                const bool active = model->data(index, roles.key("IsActive", -1)).toBool()
                    && !model->data(index, roles.key("IsMinimized", -1)).toBool();
                // Native indices are selected afresh; no IDs or cycle cache leave KDE.
                if (!newInstance && active && windows.size() > 1)
                    index = windows.at((windows.indexOf(index) + 1) % windows.size());
                const bool minimize = !newInstance && windows.size() == 1 && active
                    && !model->data(index, roles.key("IsMinimized", -1)).toBool()
                    && model->data(index, roles.key("IsMinimizable", -1)).toBool();
                const char *method = newInstance ? "requestNewInstance" : minimize ? "requestToggleMinimized" : "requestActivate";
                const char *signature = newInstance ? "requestNewInstance(QModelIndex)"
                    : minimize ? "requestToggleMinimized(QModelIndex)" : "requestActivate(QModelIndex)";
                status = model->metaObject()->indexOfMethod(signature) >= 0
                    && QMetaObject::invokeMethod(model, method, Qt::DirectConnection,
                    Q_ARG(QModelIndex, index))
                    ? (newInstance ? QStringLiteral("new-instance")
                        : minimize ? QStringLiteral("minimized") : QStringLiteral("activated"))
                    : QStringLiteral("unavailable");
            }
        }
    }
    QJsonObject reply{{QStringLiteral("version"), 1},
        {QStringLiteral("type"), activateSpecific
            ? QStringLiteral("preview-activation-result")
            : QStringLiteral("activation-result")},
        {QStringLiteral("requestId"), int(number)}, {QStringLiteral("desktopId"), id}, {QStringLiteral("status"), status}};
    if (activateSpecific && strict) {
        reply.insert(QStringLiteral("strict"), true);
        if (!winId.isEmpty()) reply.insert(QStringLiteral("winId"), winId);
    }
    return reply;
}
