// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QAbstractItemModel>
#include <QJsonObject>

// One bounded static window frame through KWin's ScreenShot2 D-Bus interface.
// The request names an application identity, never a window handle; the reply
// carries a bounded image token/body and a capability status.
QJsonObject thumbnailRequest(QAbstractItemModel *model, bool available,
    const QJsonObject &request);
