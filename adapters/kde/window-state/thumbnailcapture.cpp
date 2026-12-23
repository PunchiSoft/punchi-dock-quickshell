// SPDX-License-Identifier: GPL-3.0-or-later
#include "thumbnailcapture.h"
#include "activationdecision.h"
#include "taskidentity.h"
#include <QBuffer>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusArgument>
#include <QDBusUnixFileDescriptor>
#include <QImage>
#include <QRegularExpression>
#include <QJsonArray>
#include <QJsonDocument>
#include <QElapsedTimer>
#include <QSet>
#include <climits>
#include <cmath>
#include <cerrno>
#include <poll.h>
#include <fcntl.h>
#include <unistd.h>

namespace {
constexpr int maximumLineBytes = 700000;
constexpr int maximumRawBytes = 64 * 1024 * 1024;

QJsonObject failed(const QJsonObject &request, const QString &status)
{
    QJsonObject reply{{QStringLiteral("version"), 1},
        {QStringLiteral("type"), QStringLiteral("thumbnail-result")},
        {QStringLiteral("requestId"), request.value(QStringLiteral("requestId")).toInt()},
        {QStringLiteral("desktopId"), request.value(QStringLiteral("desktopId")).toString()},
        {QStringLiteral("status"), status}};
    if (request.contains(QStringLiteral("winId")))
        reply.insert(QStringLiteral("winId"), request.value(QStringLiteral("winId")).toString().trimmed());
    return reply;
}

QString windowHandle(const QAbstractItemModel &model, const QModelIndex &index,
    const QHash<int, QByteArray> &roles)
{
    return primaryWindowHandle(model, index, roles);
}

QByteArray encodeBounded(QImage image, const QByteArray &format, int quality)
{
    QByteArray bytes;
    QBuffer buffer(&bytes);
    if (!buffer.open(QIODevice::WriteOnly)) return {};
    if (!image.save(&buffer, format.constData(), quality)) return {};
    buffer.close();
    return bytes;
}
}

ThumbnailCapturePlan prepareThumbnailRequest(QAbstractItemModel *model, bool available,
    const QJsonObject &request)
{
    ThumbnailCapturePlan plan;
    const auto numberValue = request.value(QStringLiteral("requestId"));
    const double number = numberValue.toDouble();
    const QString desktopId = normalizedApplicationId(
        request.value(QStringLiteral("desktopId")).toString());
    const bool hasWinId = request.contains(QStringLiteral("winId"));
    const QString winId = hasWinId ? request.value(QStringLiteral("winId")).toString().trimmed() : QString();
    const int maximumWidth = request.value(QStringLiteral("maxWidth")).toInt(640);
    const int maximumHeight = request.value(QStringLiteral("maxHeight")).toInt(400);
    if (request.value(QStringLiteral("type")).toString() != QLatin1String("thumbnail")
        || request.value(QStringLiteral("version")).toInt() != 1
        || !numberValue.isDouble() || !std::isfinite(number)
        || number < 1 || number > INT_MAX || std::floor(number) != number
        || desktopId.isEmpty() || maximumWidth < 64 || maximumWidth > 1024
        || maximumHeight < 64 || maximumHeight > 1024
        || (hasWinId && !isValidWindowHandle(winId)))
        return plan;

    plan.valid = true;
    plan.request = request;
    plan.maximumWidth = maximumWidth;
    plan.maximumHeight = maximumHeight;

    QJsonObject reply = failed(request, QStringLiteral("unavailable"));
    if (!available || !model) { plan.immediateReply = reply; return plan; }
    const auto roles = model->roleNames();
    if (!roles.values().contains("WinIdList")) { plan.immediateReply = reply; return plan; }

    // Per-window carousel captures must match the exact handle and owning app;
    // never substitute another window when the selected one disappears.
    const QModelIndex index = hasWinId
        ? exactApplicationWindow(*model, desktopId, winId)
        : applicationWindow(*model, desktopId);
    if (!index.isValid()) {
        reply.insert(QStringLiteral("status"), QStringLiteral("not-found"));
        plan.immediateReply = reply;
        return plan;
    }
    if (roles.key("IsExcludedFromCapture", -1) >= 0
        && model->data(index, roles.key("IsExcludedFromCapture", -1)).toBool()) {
        reply.insert(QStringLiteral("status"), QStringLiteral("protected"));
        plan.immediateReply = reply;
        return plan;
    }

    const QString handle = hasWinId ? winId : windowHandle(*model, index, roles);
    if (handle.isEmpty()) {
        reply.insert(QStringLiteral("status"), QStringLiteral("not-found"));
        plan.immediateReply = reply;
        return plan;
    }

    plan.handle = handle;
    return plan;
}

QJsonObject executeThumbnailCapture(const ThumbnailCapturePlan &plan)
{
    if (!plan.valid) return {};
    if (!plan.immediateReply.isEmpty()) return plan.immediateReply;

    QJsonObject reply = failed(plan.request, QStringLiteral("unavailable"));
    int descriptors[2];
    if (::pipe2(descriptors, O_CLOEXEC) != 0) {
        reply.insert(QStringLiteral("status"), QStringLiteral("capture-failed"));
        return reply;
    }
    QDBusUnixFileDescriptor writeDescriptor(descriptors[1]);
    QVariantMap options;
    options.insert(QStringLiteral("include-cursor"), false);
    options.insert(QStringLiteral("native-resolution"), false);
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
        QStringLiteral("/org/kde/KWin/ScreenShot2"),
        QStringLiteral("org.kde.KWin.ScreenShot2"), QStringLiteral("CaptureWindow"));
    call << plan.handle << options << QVariant::fromValue(writeDescriptor);
    const QDBusMessage response = QDBusConnection::sessionBus().call(call,
        QDBus::Block, 2500);
    ::close(descriptors[1]);
    if (response.type() != QDBusMessage::ReplyMessage || response.arguments().isEmpty()) {
        ::close(descriptors[0]);
        reply.insert(QStringLiteral("status"), QStringLiteral("capture-failed"));
        return reply;
    }
    const QVariantMap result = qdbus_cast<QVariantMap>(
        response.arguments().first().value<QDBusArgument>());
    const int width = result.value(QStringLiteral("width")).toInt();
    const int height = result.value(QStringLiteral("height")).toInt();
    const int stride = result.value(QStringLiteral("stride")).toInt();
    const int format = result.value(QStringLiteral("format")).toInt();
    const QString type = result.value(QStringLiteral("type")).toString();
    const qint64 expected = qint64(stride) * height;
    if (type != QLatin1String("raw") || width <= 0 || height <= 0
        || width > 16384 || height > 16384 || stride < width * 4
        || expected <= 0 || expected > maximumRawBytes) {
        ::close(descriptors[0]);
        reply.insert(QStringLiteral("status"), QStringLiteral("capture-failed"));
        return reply;
    }

    QByteArray raw;
    raw.reserve(int(expected));
    QElapsedTimer timer;
    timer.start();
    while (raw.size() < expected && timer.elapsed() < 2000) {
        pollfd descriptor{descriptors[0], POLLIN, 0};
        const int ready = ::poll(&descriptor, 1, 100);
        if (ready < 0) { if (errno == EINTR) continue; break; }
        if (ready == 0) continue;
        char buffer[65536];
        const ssize_t count = ::read(descriptors[0], buffer, sizeof(buffer));
        if (count == 0) break;
        if (count < 0) { if (errno == EINTR) continue; break; }
        raw.append(buffer, int(count));
    }
    ::close(descriptors[0]);
    if (raw.size() < expected) {
        reply.insert(QStringLiteral("status"), QStringLiteral("timeout"));
        return reply;
    }

    QImage image(reinterpret_cast<const uchar *>(raw.constData()), width, height,
        stride, static_cast<QImage::Format>(format));
    if (image.isNull() || image.format() == QImage::Format_Invalid) {
        reply.insert(QStringLiteral("status"), QStringLiteral("capture-failed"));
        return reply;
    }
    QImage bounded = image.copy();
    if (bounded.width() > plan.maximumWidth || bounded.height() > plan.maximumHeight)
        bounded = bounded.scaled(plan.maximumWidth, plan.maximumHeight,
            Qt::KeepAspectRatio, Qt::SmoothTransformation);

    // Keep the transport bounded. Prefer PNG for UI edges; fall back to a
    // quality JPEG and one smaller scale before reporting too-large.
    QByteArray body = encodeBounded(bounded, "PNG", -1);
    QByteArray bodyFormat = "png";
    if (body.isEmpty() || body.size() > maximumLineBytes) {
        body = encodeBounded(bounded, "JPEG", 86);
        bodyFormat = "jpeg";
    }
    if (body.isEmpty() || body.size() > maximumLineBytes) {
        bounded = bounded.scaled(qMax(1, bounded.width() * 2 / 3),
            qMax(1, bounded.height() * 2 / 3), Qt::KeepAspectRatio,
            Qt::SmoothTransformation);
        body = encodeBounded(bounded, "JPEG", 82);
        bodyFormat = "jpeg";
    }
    if (body.isEmpty() || body.size() > maximumLineBytes) {
        reply.insert(QStringLiteral("status"), QStringLiteral("too-large"));
        return reply;
    }

    reply.insert(QStringLiteral("status"), QStringLiteral("ok"));
    reply.insert(QStringLiteral("width"), bounded.width());
    reply.insert(QStringLiteral("height"), bounded.height());
    reply.insert(QStringLiteral("format"), QString::fromLatin1(bodyFormat));
    reply.insert(QStringLiteral("data"), QString::fromLatin1(body.toBase64()));
    return reply;
}

QJsonObject thumbnailRequest(QAbstractItemModel *model, bool available,
    const QJsonObject &request)
{
    return executeThumbnailCapture(prepareThumbnailRequest(model, available, request));
}
