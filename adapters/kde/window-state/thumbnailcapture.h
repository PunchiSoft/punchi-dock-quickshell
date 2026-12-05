// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QAbstractItemModel>
#include <QJsonObject>
#include <QString>

// One bounded static window frame through KWin's ScreenShot2 D-Bus interface.
// The request names an application identity, never a window handle; the reply
// carries a bounded image token/body and a capability status.
struct ThumbnailCapturePlan {
    bool valid = false;
    QJsonObject immediateReply;
    QJsonObject request;
    QString handle;
    int maximumWidth = 640;
    int maximumHeight = 400;
};

ThumbnailCapturePlan prepareThumbnailRequest(QAbstractItemModel *model, bool available,
    const QJsonObject &request);
QJsonObject executeThumbnailCapture(const ThumbnailCapturePlan &plan);
QJsonObject thumbnailRequest(QAbstractItemModel *model, bool available,
    const QJsonObject &request);
