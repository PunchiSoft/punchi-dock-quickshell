// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QByteArray>
#include <QImage>
#include <QList>
#include <QPair>
#include <QString>
#include <QVariant>

struct TrayPixmapData {
    int width = 0;
    int height = 0;
    QByteArray argbBytes;
};

namespace TrayParser {

struct PixmapCache {
    QByteArray fingerprint;
    QImage image;
    QString source;
};

inline constexpr int maxPixmapDimension = 256;
inline constexpr int maxPixmapEntries = 16;

bool isValidPixmap(int width, int height, qsizetype byteCount);

QPair<QString, QString> splitServiceAndPath(const QString &registration);
bool isDiscoverNotifierItem(const QString &itemId);
bool isBuiltinPlasmaItem(const QString &itemId, const QString &title, const QString &service);
bool shouldDisplayStatus(const QString &status);
QString encodePixmapsToDataUri(const QList<TrayPixmapData> &pixmaps, int preferredSize = 64, PixmapCache *cache = nullptr);
QString encodePngBytesToDataUri(const QByteArray &pngBytes);
QString sanitizeIconSource(const QString &raw);
QString cleanDisplayText(const QString &raw, int maxLength = 128);
QString unescapeMenuMnemonic(const QString &raw, int maxLength = 128);
QString formatMenuShortcut(const QVariant &rawShortcut);

}
