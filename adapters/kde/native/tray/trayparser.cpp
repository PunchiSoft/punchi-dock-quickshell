// SPDX-License-Identifier: GPL-3.0-or-later
#include "trayparser.h"
#include <QBuffer>
#include <QDBusArgument>
#include <QImage>
#include <QRegularExpression>
#include <QtEndian>
#include <algorithm>

namespace {
constexpr int kMaxIconDimension = 256;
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
        || img.width() > kMaxIconDimension || img.height() > kMaxIconDimension) {
        return {};
    }
    return QStringLiteral("data:image/png;base64,") + QString::fromLatin1(pngBytes.toBase64());
}

QString TrayParser::encodePixmapsToDataUri(const QList<TrayPixmapData> &pixmaps, int preferredSize)
{
    const TrayPixmapData *best = nullptr;
    for (const TrayPixmapData &entry : pixmaps) {
        if (entry.width <= 0 || entry.height <= 0
            || entry.width > kMaxIconDimension || entry.height > kMaxIconDimension) {
            continue;
        }
        const qsizetype expectedBytes = static_cast<qsizetype>(entry.width) * entry.height * 4;
        if (entry.argbBytes.size() != expectedBytes)
            continue;
        if (!best) {
            best = &entry;
            continue;
        }
        const bool entryGe = entry.width >= preferredSize;
        const bool bestGe = best->width >= preferredSize;
        if (entryGe && !bestGe) {
            best = &entry;
        } else if (entryGe && bestGe) {
            if (entry.width < best->width)
                best = &entry;
        } else if (!entryGe && !bestGe) {
            if (entry.width > best->width)
                best = &entry;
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
