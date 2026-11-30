// SPDX-License-Identifier: GPL-3.0-or-later
#include "thumbnailimageprovider.h"
#include <QMutexLocker>

ThumbnailImageProvider::ThumbnailImageProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage ThumbnailImageProvider::requestImage(const QString &id, QSize *size,
    const QSize &requestedSize)
{
    QMutexLocker locker(&m_mutex);
    const QImage image = m_images.value(id);
    if (size) *size = image.size();
    if (image.isNull()) return image;
    return requestedSize.isValid() ? image.scaled(requestedSize,
        Qt::KeepAspectRatio, Qt::SmoothTransformation) : image;
}

void ThumbnailImageProvider::insert(const QString &token, const QImage &image)
{
    QMutexLocker locker(&m_mutex);
    m_images.insert(token, image);
}

void ThumbnailImageProvider::remove(const QString &token)
{
    QMutexLocker locker(&m_mutex);
    m_images.remove(token);
}

void ThumbnailImageProvider::clear()
{
    QMutexLocker locker(&m_mutex);
    m_images.clear();
}
