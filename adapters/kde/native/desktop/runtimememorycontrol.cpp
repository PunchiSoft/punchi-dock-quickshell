// SPDX-License-Identifier: GPL-3.0-or-later
#include "runtimememorycontrol.h"

#include <QByteArray>
#include <QFile>
#include <QList>
#include <QPixmapCache>
#include <QQmlEngine>

#ifdef Q_OS_LINUX
#include <unistd.h>
#endif

#ifdef __GLIBC__
#include <malloc.h>
#endif

namespace {
constexpr int kMaxTrimDelayMs = 30000;
} // namespace

RuntimeMemoryControl::RuntimeMemoryControl(QObject *parent)
    : QObject(parent)
{
    m_timer.setSingleShot(true);
    connect(&m_timer, &QTimer::timeout, this, &RuntimeMemoryControl::trimNow);
}

void RuntimeMemoryControl::scheduleTrim(int delayMs)
{
    const int boundedDelay = qBound(0, delayMs, kMaxTrimDelayMs);
    const bool wasPending = m_timer.isActive();
    m_timer.start(boundedDelay);
    if (!wasPending && m_timer.isActive())
        emit pendingChanged();
}

void RuntimeMemoryControl::cancelTrim()
{
    if (!m_timer.isActive())
        return;
    m_timer.stop();
    emit pendingChanged();
}

bool RuntimeMemoryControl::trimNow()
{
    if (m_timer.isActive()) {
        m_timer.stop();
        emit pendingChanged();
    }

    QPixmapCache::clear();

    if (QQmlEngine *engine = qmlEngine(this)) {
        engine->collectGarbage();
        engine->trimComponentCache();
    }

#ifdef __GLIBC__
    malloc_trim(0);
#endif

    m_lastRssBytes = currentRssBytes();
    ++m_trimCount;
    emit trimCountChanged();
    emit trimmed();
    return true;
}

qint64 RuntimeMemoryControl::currentRssBytes() const
{
#ifdef Q_OS_LINUX
    QFile file(QStringLiteral("/proc/self/statm"));
    if (!file.open(QIODevice::ReadOnly))
        return 0;
    const QList<QByteArray> fields = file.read(128).trimmed().split(' ');
    if (fields.size() < 2)
        return 0;
    bool ok = false;
    const qint64 pages = fields.at(1).toLongLong(&ok);
    const long pageSize = sysconf(_SC_PAGESIZE);
    if (!ok || pages <= 0 || pageSize <= 0)
        return 0;
    return pages * static_cast<qint64>(pageSize);
#else
    return 0;
#endif
}
