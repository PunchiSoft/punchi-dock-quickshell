// SPDX-License-Identifier: GPL-3.0-or-later
#include "filedragsource.h"
#include <KUrlMimeData>
#include <QDrag>
#include <QGuiApplication>
#include <QIcon>
#include <QMimeData>
#include <QPointer>
#include <QTimer>

FileDragSource::FileDragSource(QObject *parent) : QObject(parent) {}

void FileDragSource::start(const QUrl &url, const QString &iconName)
{
    if (m_dragging || !url.isLocalFile()) return;
    m_dragging = true;
    // Leave the pointer handler before the nested loop.
    QTimer::singleShot(0, this, [this, url, iconName] {
        // The compositor only accepts a drag while its button is held.
        if (!(QGuiApplication::mouseButtons() & Qt::LeftButton)) {
            m_dragging = false;
            return;
        }
        constexpr int size = 48;
        auto *mime = new QMimeData;
        KUrlMimeData::setUrls({url}, {url}, mime);
        KUrlMimeData::exportUrlsToPortal(mime);
        // The popup that owns this object may go away during the nested loop,
        // so the drag belongs to the application.
        const QPointer<FileDragSource> alive(this);
        auto *drag = new QDrag(qGuiApp);
        drag->setMimeData(mime);
        drag->setPixmap(QIcon::fromTheme(iconName, QIcon::fromTheme(QStringLiteral("unknown")))
            .pixmap(QSize(size, size), qGuiApp->devicePixelRatio()));
        drag->setHotSpot(QPoint(size / 2, size / 2));
        drag->exec(Qt::CopyAction | Qt::MoveAction | Qt::LinkAction, Qt::CopyAction);
        if (alive) m_dragging = false;
    });
}
