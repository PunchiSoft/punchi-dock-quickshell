// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QAbstractItemModel>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSet>
#include <QUrl>
#include <QRect>
#include <QBuffer>
#include <QCryptographicHash>
#include <QDateTime>
#include <QIcon>
#include <QImage>
#include <QMap>
#include <QVariantMap>
#include "taskidentity.h"

inline QStringList runningDesktopIds(const QAbstractItemModel &model)
{
    QSet<QString> ids;
    const auto roles = model.roleNames();
    const int isWindow = roles.key("IsWindow", -1);
    const int skipTaskbar = roles.key("SkipTaskbar", -1);
    for (int row = 0; row < model.rowCount(); ++row) {
        const auto index = model.index(row, 0);
        if (!model.data(index, isWindow).toBool()
            || model.data(index, skipTaskbar).toBool()) continue;
        for (const auto &id : taskApplicationIds(model, index, roles)) ids.insert(id);
    }
    QStringList sorted = ids.values();
    sorted.sort();
    return sorted;
}

// Preserve task-level application presentation when KDE has no visible
// desktop entry for a window (for example, an applet configuration dialog).
// Window titles and per-window identifiers intentionally stay out of this
// app-level snapshot.
inline QByteArray encodeAppIconPng(const QIcon &icon)
{
    if (icon.isNull()) return {};
    QSize chosen(128, 128);
    const auto sizes = icon.availableSizes();
    if (!sizes.isEmpty()) {
        // Prefer the smallest size >= 128 (clean downscale), otherwise the
        // largest available size (never miss a 256px/512px window icon).
        QSize bestLarge;
        QSize bestFallback;
        for (const QSize &candidate : sizes) {
            if (candidate.width() <= 0 || candidate.height() <= 0) continue;
            const int maxSide = qMax(candidate.width(), candidate.height());
            if (maxSide >= 128) {
                if (!bestLarge.isValid() || maxSide < qMax(bestLarge.width(), bestLarge.height()))
                    bestLarge = candidate;
            } else if (!bestFallback.isValid()
                    || maxSide > qMax(bestFallback.width(), bestFallback.height())) {
                bestFallback = candidate;
            }
        }
        chosen = bestLarge.isValid() ? bestLarge
            : (bestFallback.isValid() ? bestFallback : QSize(128, 128));
    }
    QImage image = icon.pixmap(chosen).toImage();
    if (image.isNull() || image.width() <= 0 || image.height() <= 0) return {};
    if (image.width() > 128 || image.height() > 128)
        image = image.scaled(128, 128, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    QByteArray png;
    QBuffer buffer(&png);
    if (!buffer.open(QIODevice::WriteOnly) || !image.save(&buffer, "PNG")) return {};
    if (png.size() <= 65536) return png;
    QImage smaller = image.scaled(64, 64, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    png.clear();
    buffer.close();
    if (!buffer.open(QIODevice::WriteOnly) || !smaller.save(&buffer, "PNG")) return {};
    return png.size() <= 65536 ? png : QByteArray();
}

inline QJsonArray runningApplicationEntries(const QAbstractItemModel &model,
    QMap<QString, QByteArray> *iconPayloads = nullptr)
{
    QMap<QString, QJsonObject> applications;
    QMap<QString, QByteArray> candidatePayloads;
    QMap<QString, int> minimizedCounts;
    QMap<QString, int> windowCounts;
    const auto roles = model.roleNames();
    const int isWindow = roles.key("IsWindow", -1);
    const int skipTaskbar = roles.key("SkipTaskbar", -1);
    const int appName = roles.key("AppName", -1);
    const int isMinimized = roles.key("IsMinimized", -1);
    const int decoration = Qt::DecorationRole;
    for (int row = 0; row < model.rowCount(); ++row) {
        const auto index = model.index(row, 0);
        if (!model.data(index, isWindow).toBool() || model.data(index, skipTaskbar).toBool()) continue;
        QString name = appName >= 0 ? model.data(index, appName).toString().trimmed() : QString();
        name = name.left(128);
        QString iconName;
        QString iconToken;
        if (decoration >= 0) {
            const QIcon icon = model.data(index, decoration).value<QIcon>();
            iconName = icon.name().left(128);
            if (iconName.isEmpty() && iconPayloads && !icon.isNull()) {
                const QByteArray png = encodeAppIconPng(icon);
                if (!png.isEmpty()) {
                    const QString token = QStringLiteral("icon-")
                        + QString::fromLatin1(QCryptographicHash::hash(png,
                            QCryptographicHash::Sha256).toHex().left(16));
                    if (!candidatePayloads.contains(token) && candidatePayloads.size() < 256)
                        candidatePayloads.insert(token, png);
                    if (candidatePayloads.contains(token))
                        iconToken = token;
                }
            }
        }
        const bool minimized = isMinimized >= 0 && model.data(index, isMinimized).toBool();
        for (const auto &id : taskApplicationIds(model, index, roles)) {
            if (applications.size() >= 256 && !applications.contains(id)) continue;
            auto entry = applications.value(id);
            entry.insert(QStringLiteral("desktopId"), id);
            if (entry.value(QStringLiteral("name")).toString().isEmpty() && !name.isEmpty())
                entry.insert(QStringLiteral("name"), name);
            if (entry.value(QStringLiteral("iconName")).toString().isEmpty() && !iconName.isEmpty())
                entry.insert(QStringLiteral("iconName"), iconName);
            if (entry.value(QStringLiteral("iconToken")).toString().isEmpty() && !iconToken.isEmpty())
                entry.insert(QStringLiteral("iconToken"), iconToken);
            applications.insert(id, entry);
            if (windowCounts.value(id) < 4096) ++windowCounts[id];
            if (minimized && minimizedCounts.value(id) < 4096) ++minimizedCounts[id];
        }
    }
    // Emit only tokens actually referenced by the final application entries so
    // the sender never marks an unreferenced sibling window's icon as sent (A10).
    for (auto it = applications.begin(); it != applications.end(); ++it) {
        it.value().insert(QStringLiteral("minimizedCount"), minimizedCounts.value(it.key()));
        it.value().insert(QStringLiteral("windowCount"), windowCounts.value(it.key()));
        if (!iconPayloads) continue;
        const QString chosenToken = it.value().value(QStringLiteral("iconToken")).toString();
        if (chosenToken.isEmpty()) continue;
        if (iconPayloads->contains(chosenToken)) continue;
        if (iconPayloads->size() < 128 && candidatePayloads.contains(chosenToken)) {
            iconPayloads->insert(chosenToken, candidatePayloads.value(chosenToken));
        } else {
            it.value().remove(QStringLiteral("iconToken"));
        }
    }
    QJsonArray result;
    for (auto entry : applications) {
        if (entry.value(QStringLiteral("name")).toString().isEmpty())
            entry.insert(QStringLiteral("name"), entry.value(QStringLiteral("desktopId")));
        if (entry.value(QStringLiteral("iconName")).toString().isEmpty())
            entry.insert(QStringLiteral("iconName"), QStringLiteral("application-x-executable"));
        result.append(entry);
    }
    return result;
}

inline QJsonObject windowVisibilitySnapshot(const QAbstractItemModel *model, bool available, bool showingDesktop)
{
    QJsonArray rectangles;
    QJsonArray fullscreenRectangles;
    QString activeWindowToken;
    bool ready = available && model && model->rowCount() <= 512;
    if (ready) {
        const auto roles = model->roleNames();
        const int geometry = roles.key("Geometry", -1);
        const int isWindow = roles.key("IsWindow", -1);
        const int isActive = roles.key("IsActive", -1);
        const int lastActivated = roles.key("LastActivated", -1);
        const int winIdList = roles.key("WinIdList", -1);
        ready = geometry >= 0 && isWindow >= 0;
        for (int row = 0; ready && row < model->rowCount(); ++row) {
            const auto index = model->index(row, 0);
            if (!model->data(index, isWindow).toBool()) continue;
            if (model->data(index, roles.key("SkipTaskbar", -1)).toBool()) continue;
            if (model->data(index, roles.key("IsMinimized", -1)).toBool()
                || model->data(index, roles.key("IsHidden", -1)).toBool()) continue;
            const QRect rect = model->data(index, geometry).toRect();
            if (rect.isEmpty()) { ready = false; break; }
            const auto rectangle = QJsonArray{rect.x(), rect.y(), rect.width(), rect.height()};
            rectangles.append(rectangle);
            const int fullscreen = roles.key("IsFullScreen", -1);
            if (fullscreen >= 0 && model->data(index, fullscreen).toBool())
                fullscreenRectangles.append(rectangle);
            if (activeWindowToken.isEmpty() && isActive >= 0 && model->data(index, isActive).toBool()) {
                QStringList parts = taskApplicationIds(*model, index, roles);
                if (winIdList >= 0) {
                    const QStringList ids = model->data(index, winIdList).toStringList();
                    if (!ids.isEmpty()) parts.append(ids.first());
                }
                if (lastActivated >= 0) {
                    const auto stamp = model->data(index, lastActivated).toDateTime();
                    if (stamp.isValid()) parts.append(QString::number(stamp.toMSecsSinceEpoch()));
                }
                if (parts.isEmpty()) parts.append(QStringLiteral("row:%1").arg(row));
                activeWindowToken = parts.join(QLatin1Char('|')).left(256);
            }
        }
    }
    return {{QStringLiteral("available"), ready},
        {QStringLiteral("showingDesktop"), ready && showingDesktop},
        {QStringLiteral("rectangles"), ready ? rectangles : QJsonArray()},
        {QStringLiteral("fullscreenRectangles"),
            ready ? fullscreenRectangles : QJsonArray()},
        {QStringLiteral("activeWindowToken"), ready ? activeWindowToken : QString()}};
}

inline QByteArray windowStateSnapshot(bool available, const QStringList &ids = {},
    const QJsonObject &visibility = {}, const QJsonArray &applications = {},
    const QStringList &currentDesktopIds = {}, const QJsonArray &activities = {})
{
    QJsonObject object{{QStringLiteral("version"), 1},
        {QStringLiteral("available"), available},
        {QStringLiteral("desktopIds"), QJsonArray::fromStringList(available ? ids : QStringList())}};
    if (available) {
        object.insert(QStringLiteral("applications"), applications);
        object.insert(QStringLiteral("currentDesktopIds"),
            QJsonArray::fromStringList(currentDesktopIds));
        object.insert(QStringLiteral("activities"), activities);
    }
    if (!visibility.isEmpty()) object.insert(QStringLiteral("visibility"), visibility);
    return QJsonDocument(object).toJson(QJsonDocument::Compact) + '\n';
}
