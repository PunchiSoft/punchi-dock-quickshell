// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QByteArray>
#include <QList>
#include <QPair>
#include <QString>

struct TrayPixmapData {
    int width = 0;
    int height = 0;
    QByteArray argbBytes;
};

namespace TrayParser {

QPair<QString, QString> splitServiceAndPath(const QString &registration);
bool isBuiltinPlasmaItem(const QString &itemId, const QString &title, const QString &service);
bool shouldDisplayStatus(const QString &status);
QString encodePixmapsToDataUri(const QList<TrayPixmapData> &pixmaps, int preferredSize = 24);
QString cleanDisplayText(const QString &raw, int maxLength = 128);

}
