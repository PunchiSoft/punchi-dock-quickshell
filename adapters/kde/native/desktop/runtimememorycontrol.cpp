// SPDX-License-Identifier: GPL-3.0-or-later
#include "runtimememorycontrol.h"

#include <QByteArray>
#include <QFile>
#include <QList>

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
    const bool wasPending = m_pending;
    m_pending = true;
    m_timer.setInterval(qBound(0, delayMs, kMaxTrimDelayMs));
    if (!m_busy)
        m_timer.start();
    if (!wasPending)
        emit pendingChanged();
}

void RuntimeMemoryControl::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    if (m_busy)
        m_timer.stop();
    else if (m_pending)
        m_timer.start();
    emit busyChanged();
}

void RuntimeMemoryControl::cancelTrim()
{
    if (!m_pending)
        return;
    m_timer.stop();
    m_pending = false;
    emit pendingChanged();
}

bool RuntimeMemoryControl::trimNow()
{
    if (m_busy)
        return false;
    cancelTrim();

#ifdef __GLIBC__
    // Return allocator pages that are already free. The live QML engine and
    // the process-wide pixmap cache keep managing their own objects.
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
