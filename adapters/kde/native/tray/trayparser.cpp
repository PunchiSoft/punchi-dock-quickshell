// SPDX-License-Identifier: GPL-3.0-or-later
#include "trayparser.h"
#include <QBuffer>
#include <QImage>
#include <QRegularExpression>
#include <QtEndian>
#include <algorithm>

namespace {
constexpr int kMaxIconDimension = 256;

const QStringList &builtinNeedles()
{
    static const QStringList needles = {
        QStringLiteral("org.kde.discovernotifier"),
        QStringLiteral("discovernotifier"),
        QStringLiteral("org.kde.plasma.networkmanagement"),
        QStringLiteral("plasma-nm"),
        QStringLiteral("org.kde.plasma.bluetooth"),
        QStringLiteral("bluedevil"),
        QStringLiteral("org.kde.plasma.volume"),
        QStringLiteral("kmix"),
        QStringLiteral("org.kde.plasma.battery"),
        QStringLiteral("powerdevil"),
        QStringLiteral("org.kde.klipper"),
        QStringLiteral("org.kde.plasma.notifications"),
        QStringLiteral("org.kde.plasma.brightness"),
        QStringLiteral("org.kde.plasma.keyboardlayout"),
        QStringLiteral("org.kde.plasma.printmanager"),
        QStringLiteral("punchi-dock-quickshell"),
        QStringLiteral("punchi-shell"),
    };
    return needles;
}
}

QPair<QString, QString> TrayParser::splitServiceAndPath(const QString &registration)
{
    const QString trimmed = registration.trimmed();
    if (trimmed.isEmpty())
        return {};
    if (trimmed.startsWith(QLatin1Char('/')))
        return {QString(), trimmed};
    const int slash = trimmed.indexOf(QLatin1Char('/'));
    if (slash < 0)
        return {trimmed, QStringLiteral("/StatusNotifierItem")};
    return {trimmed.left(slash), trimmed.mid(slash)};
}

bool TrayParser::isBuiltinPlasmaItem(const QString &itemId, const QString &title, const QString &service)
{
    const QString lowerId = itemId.toLower();
    const QString lowerTitle = title.toLower();
    const QString lowerService = service.toLower();
    for (const QString &needle : builtinNeedles()) {
        if (lowerId.contains(needle) || lowerTitle.contains(needle) || lowerService.contains(needle))
            return true;
    }
    return false;
}

bool TrayParser::shouldDisplayStatus(const QString &status)
{
    const QString lower = status.trimmed().toLower();
    return lower != QLatin1String("passive");
}

QString TrayParser::cleanDisplayText(const QString &raw, int maxLength)
{
    QString text = raw;
    static const QRegularExpression htmlTag(QStringLiteral("<[^>]*>"));
    text.replace(htmlTag, QStringLiteral(" "));
    text = text.simplified();
    if (maxLength > 0 && text.size() > maxLength)
        text = text.left(maxLength);
    return text;
}

QString TrayParser::encodePixmapsToDataUri(const QList<TrayPixmapData> &pixmaps, int preferredSize)
{
    const TrayPixmapData *best = nullptr;
    int bestDiff = 1000000;
    for (const TrayPixmapData &entry : pixmaps) {
        if (entry.width <= 0 || entry.height <= 0
            || entry.width > kMaxIconDimension || entry.height > kMaxIconDimension) {
            continue;
        }
        const qsizetype expectedBytes = static_cast<qsizetype>(entry.width) * entry.height * 4;
        if (entry.argbBytes.size() != expectedBytes)
            continue;
        const int diff = std::abs(entry.width - preferredSize);
        if (!best || diff < bestDiff) {
            best = &entry;
            bestDiff = diff;
        }
    }
    if (!best)
        return {};

    QImage img(best->width, best->height, QImage::Format_ARGB32);
    const uchar *src = reinterpret_cast<const uchar *>(best->argbBytes.constData());
    for (int y = 0; y < best->height; ++y) {
        auto *dstRow = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < best->width; ++x) {
            const qsizetype offset = (static_cast<qsizetype>(y) * best->width + x) * 4;
            dstRow[x] = qFromBigEndian<quint32>(src + offset);
        }
    }
    QByteArray pngBytes;
    QBuffer buffer(&pngBytes);
    if (!buffer.open(QIODevice::WriteOnly) || !img.save(&buffer, "PNG"))
        return {};
    return QStringLiteral("data:image/png;base64,") + QString::fromLatin1(pngBytes.toBase64());
}
