// SPDX-License-Identifier: GPL-3.0-or-later
#include "trayparser.h"
#include <QBuffer>
#include <QCryptographicHash>
#include <QDBusArgument>
#include <QImage>
#include <QRegularExpression>
#include <QtEndian>
#include <algorithm>

namespace {
constexpr int kMaxTrayPixmapOutput = 64;
constexpr qsizetype kMaxPngIconBytes = 262144;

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

bool TrayParser::isDiscoverNotifierItem(const QString &itemId)
{
    const QString lowerId = itemId.trimmed().toLower();
    return lowerId == QLatin1String("org.kde.discovernotifier")
        || lowerId.endsWith(QLatin1String("_org.kde.discovernotifier"));
}

bool TrayParser::isBuiltinPlasmaItem(const QString &itemId, const QString &title, const QString &service)
{
    if (isDiscoverNotifierItem(itemId))
        return false;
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

QString TrayParser::unescapeMenuMnemonic(const QString &raw, int maxLength)
{
    QString out;
    out.reserve(raw.size());
    for (int i = 0; i < raw.size(); ++i) {
        if (raw.at(i) == QLatin1Char('_')) {
            if (i + 1 < raw.size() && raw.at(i + 1) == QLatin1Char('_')) {
                out.append(QLatin1Char('_'));
                ++i;
            }
            continue;
        }
        out.append(raw.at(i));
    }
    return cleanDisplayText(out, maxLength);
}

QString TrayParser::formatMenuShortcut(const QVariant &rawShortcut)
{
    QStringList chord;
    if (rawShortcut.canConvert<QDBusArgument>()) {
        const QDBusArgument outer = rawShortcut.value<QDBusArgument>();
        if (outer.currentType() == QDBusArgument::ArrayType) {
            outer.beginArray();
            if (!outer.atEnd()) {
                if (outer.currentType() == QDBusArgument::ArrayType) {
                    outer.beginArray();
                    while (!outer.atEnd()) {
                        QString token;
                        outer >> token;
                        if (!token.isEmpty())
                            chord.append(token);
                    }
                    outer.endArray();
                } else {
                    while (!outer.atEnd()) {
                        QString token;
                        outer >> token;
                        if (!token.isEmpty())
                            chord.append(token);
                    }
                }
            }
            while (!outer.atEnd()) {
                QVariant skip;
                outer >> skip;
            }
            outer.endArray();
        }
    } else if (rawShortcut.canConvert<QStringList>()) {
        chord = rawShortcut.toStringList();
    }
    if (chord.isEmpty())
        return {};
    for (QString &part : chord) {
        const QString lower = part.toLower();
        if (lower == QLatin1String("control") || lower == QLatin1String("ctrl"))
            part = QStringLiteral("Ctrl");
        else if (lower == QLatin1String("shift"))
            part = QStringLiteral("Shift");
        else if (lower == QLatin1String("alt"))
            part = QStringLiteral("Alt");
        else if (lower == QLatin1String("super") || lower == QLatin1String("meta"))
            part = QStringLiteral("Meta");
        else if (part.size() == 1)
            part = part.toUpper();
    }
    return chord.join(QLatin1Char('+'));
}

QString TrayParser::encodePngBytesToDataUri(const QByteArray &pngBytes)
{
    if (pngBytes.isEmpty() || pngBytes.size() > kMaxPngIconBytes)
        return {};
    QImage img = QImage::fromData(pngBytes, "PNG");
    if (img.isNull() || img.width() <= 0 || img.height() <= 0
        || img.width() > TrayParser::maxPixmapDimension || img.height() > TrayParser::maxPixmapDimension) {
        return {};
    }
    return QStringLiteral("data:image/png;base64,") + QString::fromLatin1(pngBytes.toBase64());
}

bool TrayParser::isValidPixmap(int width, int height, qsizetype byteCount)
{
    return width > 0 && height > 0 && width <= maxPixmapDimension && height <= maxPixmapDimension
        && byteCount == static_cast<qsizetype>(width) * height * 4;
}

QString TrayParser::encodePixmapsToDataUri(const QList<TrayPixmapData> &pixmaps,
                                         int preferredSize, PixmapCache *cache)
{
    const TrayPixmapData *best = nullptr;
    int bestSize = 0;
    for (const TrayPixmapData &entry : pixmaps) {
        if (!isValidPixmap(entry.width, entry.height, entry.argbBytes.size()))
            continue;
        const int size = std::max(entry.width, entry.height);
        if (!best || (bestSize < preferredSize && size > bestSize)
            || (size >= preferredSize && size < bestSize)) {
            best = &entry;
            bestSize = size;
        }
    }
    if (!best) {
        if (cache)
            *cache = {};
        return {};
    }

    QByteArray fingerprint;
    if (cache) {
        QCryptographicHash hash(QCryptographicHash::Sha256);
        const char dimensions[] = {static_cast<char>(best->width - 1), static_cast<char>(best->height - 1)};
        hash.addData(QByteArrayView(dimensions, sizeof(dimensions)));
        hash.addData(best->argbBytes);
        fingerprint = hash.result();
        if (fingerprint == cache->fingerprint)
            return cache->source;
    }

    QImage img(best->width, best->height, QImage::Format_ARGB32);
    if (img.isNull())
        return {};
    const uchar *src = reinterpret_cast<const uchar *>(best->argbBytes.constData());
    for (int y = 0; y < best->height; ++y) {
        auto *dstRow = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < best->width; ++x) {
            const qsizetype offset = (static_cast<qsizetype>(y) * best->width + x) * 4;
            dstRow[x] = qFromBigEndian<quint32>(src + offset);
        }
    }
    if (bestSize > kMaxTrayPixmapOutput)
        img = img.scaled(kMaxTrayPixmapOutput, kMaxTrayPixmapOutput, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (cache && img == cache->image) {
        cache->fingerprint = std::move(fingerprint);
        return cache->source;
    }

    QByteArray pngBytes;
    QBuffer buffer(&pngBytes);
    if (!buffer.open(QIODevice::WriteOnly) || !img.save(&buffer, "PNG"))
        return {};
    const QString source = QStringLiteral("data:image/png;base64,") + QString::fromLatin1(pngBytes.toBase64());
    if (cache)
        *cache = {std::move(fingerprint), std::move(img), source};
    return source;
}
