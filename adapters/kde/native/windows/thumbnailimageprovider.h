// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QHash>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>

// Stores the latest bounded thumbnail frames for the QML scene. The backend
// process owns the capture and teardown; this provider only exposes the decoded
// image under a short opaque token and drops it when the view releases it.
class ThumbnailImageProvider : public QQuickImageProvider
{
    Q_OBJECT
public:
    ThumbnailImageProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
    void insert(const QString &token, const QImage &image);
    void remove(const QString &token);
    void clear();
private:
    QHash<QString, QImage> m_images;
    mutable QMutex m_mutex;
};
