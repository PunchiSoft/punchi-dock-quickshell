// SPDX-License-Identifier: GPL-3.0-or-later

#include "printercontrol.h"

#include <QFileInfo>
#include <QLibrary>
#include <QMetaObject>
#include <QPointer>
#include <QProcess>
#include <QStandardPaths>
#include <QThread>
#include <QVariantMap>

#include <atomic>
#include <cstdint>
#include <ctime>
#include <sys/socket.h>

namespace
{
constexpr const char *kCupsSocketPath = "/run/cups/cups.sock";
constexpr int kCupsPort = 631;
constexpr int kCupsConnectTimeoutMs = 1500;
constexpr int kHttpEncryptionIfRequested = 0;
constexpr int kCupsWhichJobsActive = 0;
constexpr int kMaxCupsDestsScanned = 128;
constexpr int kMaxCupsJobsScanned = 256;

// Stable CUPS 2.x ABI declarations (cups/cups.h).
struct PunchiCupsOption {
    char *name;
    char *value;
};

struct PunchiCupsDest {
    char *name;
    char *instance;
    int is_default;
    int num_options;
    PunchiCupsOption *options;
};

struct PunchiCupsJob {
    int id;
    const char *dest;
    const char *title;
    const char *user;
    const char *format;
    int state;
    int size;
    int priority;
    time_t completed_time;
    time_t creation_time;
    time_t processing_time;
};

using HttpConnect2Fn = void *(*)(const char *host, int port, void *addrlist,
                                 int family, int encryption, int blocking,
                                 int msec, int *cancel);
using HttpCloseFn = void (*)(void *http);
using CupsGetDests2Fn = int (*)(void *http, PunchiCupsDest **dests);
using CupsFreeDestsFn = void (*)(int num_dests, PunchiCupsDest *dests);
using CupsGetOptionFn = const char *(*)(const char *name, int num_options,
                                        PunchiCupsOption *options);
using CupsGetJobs2Fn = int (*)(void *http, PunchiCupsJob **jobs, const char *name,
                               int myjobs, int whichjobs);
using CupsFreeJobsFn = void (*)(int num_jobs, PunchiCupsJob *jobs);
using CupsCancelJob2Fn = int (*)(void *http, const char *name, int job_id, int purge);
using CupsLastErrorStringFn = const char *(*)();

struct CupsApi {
    QLibrary lib;
    HttpConnect2Fn httpConnect2 = nullptr;
    HttpCloseFn httpClose = nullptr;
    CupsGetDests2Fn getDests2 = nullptr;
    CupsFreeDestsFn freeDests = nullptr;
    CupsGetOptionFn getOption = nullptr;
    CupsGetJobs2Fn getJobs2 = nullptr;
    CupsFreeJobsFn freeJobs = nullptr;
    CupsCancelJob2Fn cancelJob2 = nullptr;
    CupsLastErrorStringFn lastErrorString = nullptr;
    bool loaded = false;

    bool ensureLoaded()
    {
        if (loaded) {
            return true;
        }
        lib.setFileName(QStringLiteral("libcups.so.2"));
        if (!lib.load()) {
            return false;
        }
        httpConnect2 = reinterpret_cast<HttpConnect2Fn>(lib.resolve("httpConnect2"));
        httpClose = reinterpret_cast<HttpCloseFn>(lib.resolve("httpClose"));
        getDests2 = reinterpret_cast<CupsGetDests2Fn>(lib.resolve("cupsGetDests2"));
        freeDests = reinterpret_cast<CupsFreeDestsFn>(lib.resolve("cupsFreeDests"));
        getOption = reinterpret_cast<CupsGetOptionFn>(lib.resolve("cupsGetOption"));
        getJobs2 = reinterpret_cast<CupsGetJobs2Fn>(lib.resolve("cupsGetJobs2"));
        freeJobs = reinterpret_cast<CupsFreeJobsFn>(lib.resolve("cupsFreeJobs"));
        cancelJob2 = reinterpret_cast<CupsCancelJob2Fn>(lib.resolve("cupsCancelJob2"));
        lastErrorString = reinterpret_cast<CupsLastErrorStringFn>(lib.resolve("cupsLastErrorString"));
        loaded = httpConnect2 && httpClose && getDests2 && freeDests
            && getOption && getJobs2 && freeJobs && cancelJob2 && lastErrorString;
        if (!loaded) {
            lib.unload();
        }
        return loaded;
    }
};

struct CupsSnapshot {
    bool available = false;
    QList<PrinterControl::PrinterRecord> printers;
    QList<PrinterControl::JobRecord> jobs;
    QString errorMessage;
};

CupsSnapshot queryCupsSnapshot(CupsApi &api)
{
    CupsSnapshot snap;
    if (!QFileInfo::exists(QString::fromLatin1(kCupsSocketPath))) {
        return snap;
    }
    if (!api.ensureLoaded()) {
        return snap;
    }
    void *http = api.httpConnect2(kCupsSocketPath, kCupsPort, nullptr,
                                  AF_UNSPEC, kHttpEncryptionIfRequested,
                                  1, kCupsConnectTimeoutMs, nullptr);
    if (!http) {
        return snap;
    }
    snap.available = true;

    PunchiCupsDest *dests = nullptr;
    const int numDests = api.getDests2(http, &dests);
    const int destLimit = qMin(qMax(0, numDests), kMaxCupsDestsScanned);
    for (int i = 0; i < destLimit; ++i) {
        const PunchiCupsDest &d = dests[i];
        // Skip duplicate option instances; keep the primary destination row.
        if (d.instance && d.instance[0] != '\0') {
            continue;
        }
        const QString name = d.name
            ? PrinterControl::sanitizeLabel(QString::fromUtf8(d.name), 128) : QString();
        if (!PrinterControl::isValidPrinterName(name)) {
            continue;
        }
        PrinterControl::PrinterRecord rec;
        rec.name = name;
        rec.isDefault = d.is_default != 0;
        const char *info = api.getOption("printer-info", d.num_options, d.options);
        const char *location = api.getOption("printer-location", d.num_options, d.options);
        const char *stateStr = api.getOption("printer-state", d.num_options, d.options);
        const char *reasons = api.getOption("printer-state-reasons", d.num_options, d.options);
        const char *accepting = api.getOption("printer-is-accepting-jobs", d.num_options, d.options);
        rec.info = info ? PrinterControl::sanitizeLabel(QString::fromUtf8(info), 160) : QString();
        rec.location = location ? PrinterControl::sanitizeLabel(QString::fromUtf8(location), 160) : QString();
        rec.stateReasons = reasons ? PrinterControl::sanitizeLabel(QString::fromUtf8(reasons), 200) : QString();
        if (rec.stateReasons == QLatin1String("none")) {
            rec.stateReasons.clear();
        }
        const int stateVal = stateStr ? QString::fromLatin1(stateStr).toInt() : 3;
        if (stateVal == 4) {
            rec.state = PrinterControl::PrinterState::Printing;
        } else if (stateVal == 5) {
            rec.state = PrinterControl::PrinterState::Stopped;
        } else {
            rec.state = PrinterControl::PrinterState::Idle;
        }
        rec.acceptingJobs = !accepting || QByteArray(accepting).compare("false", Qt::CaseInsensitive) != 0;
        snap.printers.append(rec);
    }
    if (numDests > 0 && dests) {
        api.freeDests(numDests, dests);
    }

    PunchiCupsJob *jobs = nullptr;
    const int numJobs = api.getJobs2(http, &jobs, nullptr, 0, kCupsWhichJobsActive);
    const int jobLimit = qMin(qMax(0, numJobs), kMaxCupsJobsScanned);
    for (int i = 0; i < jobLimit; ++i) {
        const PunchiCupsJob &j = jobs[i];
        if (j.id <= 0) {
            continue;
        }
        const QString dest = j.dest
            ? PrinterControl::sanitizeLabel(QString::fromUtf8(j.dest), 128) : QString();
        if (!PrinterControl::isValidPrinterName(dest)) {
            continue;
        }
        PrinterControl::JobRecord rec;
        rec.id = j.id;
        rec.printerName = dest;
        rec.title = j.title ? PrinterControl::sanitizeLabel(QString::fromUtf8(j.title), 160) : QString();
        rec.user = j.user ? PrinterControl::sanitizeLabel(QString::fromUtf8(j.user), 80) : QString();
        rec.sizeBytes = j.size > 0 ? static_cast<qint64>(j.size) * 1024 : 0;
        switch (j.state) {
        case 4: rec.state = PrinterControl::JobState::Held; break;
        case 5: rec.state = PrinterControl::JobState::Processing; break;
        case 6: rec.state = PrinterControl::JobState::Stopped; break;
        case 7: rec.state = PrinterControl::JobState::Canceled; break;
        case 8: rec.state = PrinterControl::JobState::Aborted; break;
        case 9: rec.state = PrinterControl::JobState::Completed; break;
        default: rec.state = PrinterControl::JobState::Pending; break;
        }
        snap.jobs.append(rec);
    }
    if (numJobs > 0 && jobs) {
        api.freeJobs(numJobs, jobs);
    }

    api.httpClose(http);
    return snap;
}
} // namespace

class PrinterControl::Backend
{
public:
    explicit Backend(PrinterControl *owner)
        : m_owner(owner)
        , m_alive(std::make_shared<std::atomic_bool>(true))
    {
    }

    ~Backend()
    {
        stop();
    }

    void requestRefresh()
    {
        if (m_busy.exchange(true)) {
            return;
        }
        joinFinished();
        PrinterControl *ownerPtr = m_owner;
        std::shared_ptr<std::atomic_bool> alive = m_alive;
        m_thread.reset(QThread::create([this, ownerPtr, alive]() {
            CupsSnapshot snap = queryCupsSnapshot(m_api);
            if (alive->load(std::memory_order_acquire)) {
                QMetaObject::invokeMethod(ownerPtr, [ownerPtr, alive, snap = std::move(snap)]() {
                    if (alive->load(std::memory_order_acquire)) {
                        ownerPtr->applySnapshot(snap.available, snap.printers, snap.jobs, snap.errorMessage);
                    }
                }, Qt::QueuedConnection);
            }
            m_busy.store(false, std::memory_order_release);
        }));
        m_thread->start();
    }

    void requestCancelJob(const QString &printerName, int jobId)
    {
        if (m_busy.exchange(true)) {
            return;
        }
        joinFinished();
        PrinterControl *ownerPtr = m_owner;
        std::shared_ptr<std::atomic_bool> alive = m_alive;
        m_thread.reset(QThread::create([this, ownerPtr, alive, printerName, jobId]() {
            QString error;
            if (!QFileInfo::exists(QString::fromLatin1(kCupsSocketPath)) || !m_api.ensureLoaded()) {
                error = QStringLiteral("Printing service is unavailable.");
            } else {
                void *http = m_api.httpConnect2(kCupsSocketPath, kCupsPort, nullptr,
                                                AF_UNSPEC, kHttpEncryptionIfRequested,
                                                1, kCupsConnectTimeoutMs, nullptr);
                if (!http) {
                    error = QStringLiteral("Could not connect to CUPS.");
                } else {
                    const QByteArray destUtf8 = printerName.toUtf8();
                    const int status = m_api.cancelJob2(http, destUtf8.constData(), jobId, 0);
                    if (status >= 0x0400) {
                        const char *msg = m_api.lastErrorString();
                        error = msg ? PrinterControl::sanitizeLabel(QString::fromUtf8(msg), 160)
                                    : QStringLiteral("Failed to cancel print job.");
                    }
                    m_api.httpClose(http);
                }
            }
            CupsSnapshot snap = queryCupsSnapshot(m_api);
            if (!error.isEmpty()) {
                snap.errorMessage = error;
            }
            if (alive->load(std::memory_order_acquire)) {
                QMetaObject::invokeMethod(ownerPtr, [ownerPtr, alive, snap = std::move(snap)]() {
                    if (alive->load(std::memory_order_acquire)) {
                        ownerPtr->applySnapshot(snap.available, snap.printers, snap.jobs, snap.errorMessage);
                    }
                }, Qt::QueuedConnection);
            }
            m_busy.store(false, std::memory_order_release);
        }));
        m_thread->start();
    }

    void stop()
    {
        m_alive->store(false, std::memory_order_release);
        if (m_thread) {
            m_thread->wait();
            m_thread.reset();
        }
    }

private:
    void joinFinished()
    {
        if (m_thread) {
            m_thread->wait();
            m_thread.reset();
        }
    }

    PrinterControl *m_owner = nullptr;
    std::shared_ptr<std::atomic_bool> m_alive;
    CupsApi m_api;
    std::atomic_bool m_busy { false };
    std::unique_ptr<QThread> m_thread;
};

PrinterControl::PrinterControl(QObject *parent)
    : QObject(parent)
    , m_backend(std::make_unique<Backend>(this))
    , m_queueAppAvailable(!QStandardPaths::findExecutable(QStringLiteral("plasma-print-queue")).isEmpty())
    , m_settingsAvailable(!QStandardPaths::findExecutable(QStringLiteral("kcmshell6")).isEmpty())
{
    m_pollTimer.setSingleShot(false);
    connect(&m_pollTimer, &QTimer::timeout, this, &PrinterControl::refresh);
}

PrinterControl::~PrinterControl()
{
    m_pollTimer.stop();
    if (m_backend) {
        m_backend->stop();
    }
}

void PrinterControl::setActive(bool active)
{
    if (m_active == active) {
        return;
    }
    m_active = active;
    Q_EMIT activeChanged();
    updatePollingTimer();
    if (m_active) {
        refresh();
    }
}

void PrinterControl::setDetailActive(bool active)
{
    if (m_detailActive == active) {
        return;
    }
    m_detailActive = active;
    Q_EMIT detailActiveChanged();
    updatePollingTimer();
    if (m_detailActive && m_active) {
        refresh();
    }
}

void PrinterControl::updatePollingTimer()
{
    if (!m_active) {
        m_pollTimer.stop();
        return;
    }
    m_pollTimer.setInterval(m_detailActive ? kDetailPollIntervalMs : kIdlePollIntervalMs);
    if (!m_pollTimer.isActive()) {
        m_pollTimer.start();
    }
}

void PrinterControl::refresh()
{
    if (!m_active || !m_backend) {
        return;
    }
    m_backend->requestRefresh();
}

bool PrinterControl::hasTrackedJob(const QString &printerName, int jobId) const
{
    for (const JobRecord &job : m_jobRecords) {
        if (job.id == jobId && job.printerName == printerName) {
            return true;
        }
    }
    return false;
}

bool PrinterControl::cancelJob(const QString &printerName, int jobId)
{
    if (!m_active || !m_backend || jobId <= 0 || !isValidPrinterName(printerName)) {
        return false;
    }
    if (!hasTrackedJob(printerName, jobId)) {
        return false;
    }
    m_backend->requestCancelJob(printerName, jobId);
    return true;
}

bool PrinterControl::openQueue() const
{
    const QString exe = QStandardPaths::findExecutable(QStringLiteral("plasma-print-queue"));
    if (exe.isEmpty()) {
        return false;
    }
    return QProcess::startDetached(exe, {});
}

bool PrinterControl::openSettings() const
{
    const QString exe = QStandardPaths::findExecutable(QStringLiteral("kcmshell6"));
    if (exe.isEmpty()) {
        return false;
    }
    return QProcess::startDetached(exe, { QStringLiteral("kcm_printer_manager") });
}

QString PrinterControl::sanitizeLabel(const QString &raw, int maxLen)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (ch.category() == QChar::Other_Control) {
            out.append(QLatin1Char(' '));
        } else {
            out.append(ch);
        }
        if (out.size() >= maxLen) {
            break;
        }
    }
    return out.trimmed();
}

bool PrinterControl::isValidPrinterName(const QString &name)
{
    if (name.isEmpty() || name.size() > 128) {
        return false;
    }
    for (const QChar ch : name) {
        if (ch.category() == QChar::Other_Control || ch == QLatin1Char('/') || ch == QLatin1Char('#')) {
            return false;
        }
    }
    return true;
}

bool PrinterControl::isActionableErrorReason(const QString &reasons)
{
    if (reasons.isEmpty() || reasons == QLatin1String("none")) {
        return false;
    }
    return reasons.contains(QLatin1String("error"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("jam"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("offline"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("paused"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("media-empty"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("toner-empty"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("door-open"), Qt::CaseInsensitive)
        || reasons.contains(QLatin1String("marker-supply-empty"), Qt::CaseInsensitive);
}

QString PrinterControl::printerStateKey(PrinterState state)
{
    switch (state) {
    case PrinterState::Printing: return QStringLiteral("printing");
    case PrinterState::Stopped: return QStringLiteral("stopped");
    case PrinterState::Idle:
    default: return QStringLiteral("idle");
    }
}

QString PrinterControl::printerStateText(PrinterState state, bool acceptingJobs)
{
    if (state == PrinterState::Stopped) {
        return QStringLiteral("Stopped");
    }
    if (!acceptingJobs) {
        return QStringLiteral("Paused");
    }
    if (state == PrinterState::Printing) {
        return QStringLiteral("Printing");
    }
    return QStringLiteral("Idle");
}

QString PrinterControl::jobStateKey(JobState state)
{
    switch (state) {
    case JobState::Held: return QStringLiteral("held");
    case JobState::Processing: return QStringLiteral("processing");
    case JobState::Stopped: return QStringLiteral("stopped");
    case JobState::Canceled: return QStringLiteral("canceled");
    case JobState::Aborted: return QStringLiteral("aborted");
    case JobState::Completed: return QStringLiteral("completed");
    case JobState::Pending:
    default: return QStringLiteral("pending");
    }
}

QString PrinterControl::jobStateText(JobState state)
{
    switch (state) {
    case JobState::Held: return QStringLiteral("Held");
    case JobState::Processing: return QStringLiteral("Printing");
    case JobState::Stopped: return QStringLiteral("Stopped");
    case JobState::Canceled: return QStringLiteral("Canceled");
    case JobState::Aborted: return QStringLiteral("Aborted");
    case JobState::Completed: return QStringLiteral("Completed");
    case JobState::Pending:
    default: return QStringLiteral("Pending");
    }
}

void PrinterControl::applySnapshot(bool available,
                                   const QList<PrinterRecord> &printers,
                                   const QList<JobRecord> &jobs,
                                   const QString &errorMessage)
{
    QVariantList nextPrinters;
    bool anyProcessing = false;
    bool hasError = false;
    for (const PrinterRecord &p : printers) {
        if (nextPrinters.size() >= kMaxPrinters) {
            break;
        }
        const QString name = sanitizeLabel(p.name, 128);
        if (!isValidPrinterName(name)) {
            continue;
        }
        const QString info = sanitizeLabel(p.info, 160);
        const QString location = sanitizeLabel(p.location, 160);
        const QString reasons = sanitizeLabel(p.stateReasons, 200);
        const bool isStopped = p.state == PrinterState::Stopped;
        const bool isProcessing = p.state == PrinterState::Printing;
        const bool printerError = isStopped || isActionableErrorReason(reasons);
        anyProcessing = anyProcessing || isProcessing;
        hasError = hasError || printerError;

        QVariantMap row;
        row.insert(QStringLiteral("name"), name);
        row.insert(QStringLiteral("displayName"), info.isEmpty() ? name : info);
        row.insert(QStringLiteral("location"), location);
        row.insert(QStringLiteral("state"), printerStateKey(p.state));
        row.insert(QStringLiteral("stateText"), printerStateText(p.state, p.acceptingJobs));
        row.insert(QStringLiteral("stateReasons"), reasons);
        row.insert(QStringLiteral("isDefault"), p.isDefault);
        row.insert(QStringLiteral("acceptingJobs"), p.acceptingJobs);
        row.insert(QStringLiteral("hasError"), printerError);
        nextPrinters.append(row);
    }

    QVariantList nextJobs;
    QList<JobRecord> trackedJobs;
    for (const JobRecord &j : jobs) {
        if (nextJobs.size() >= kMaxJobs) {
            break;
        }
        const QString dest = sanitizeLabel(j.printerName, 128);
        if (j.id <= 0 || !isValidPrinterName(dest)) {
            continue;
        }
        const QString title = sanitizeLabel(j.title, 160);
        const QString user = sanitizeLabel(j.user, 80);
        JobRecord clean = j;
        clean.printerName = dest;
        clean.title = title;
        clean.user = user;
        trackedJobs.append(clean);

        QVariantMap row;
        row.insert(QStringLiteral("id"), j.id);
        row.insert(QStringLiteral("printerName"), dest);
        row.insert(QStringLiteral("title"), title.isEmpty() ? QStringLiteral("Print job #%1").arg(j.id) : title);
        row.insert(QStringLiteral("user"), user);
        row.insert(QStringLiteral("state"), jobStateKey(j.state));
        row.insert(QStringLiteral("stateText"), jobStateText(j.state));
        row.insert(QStringLiteral("sizeBytes"), qMax<qint64>(0, j.sizeBytes));
        nextJobs.append(row);
    }

    const int nextActiveJobs = static_cast<int>(nextJobs.size());
    QString nextStatus;
    if (!available) {
        nextStatus = QStringLiteral("CUPS unavailable");
    } else if (nextActiveJobs > 0) {
        nextStatus = nextActiveJobs == 1
            ? QStringLiteral("1 active job")
            : QStringLiteral("%1 active jobs").arg(nextActiveJobs);
    } else if (hasError) {
        nextStatus = QStringLiteral("Printer attention");
    } else if (nextPrinters.isEmpty()) {
        nextStatus = QStringLiteral("No printers");
    } else {
        nextStatus = nextPrinters.size() == 1
            ? QStringLiteral("1 printer ready")
            : QStringLiteral("%1 printers ready").arg(nextPrinters.size());
    }

    const QString nextError = sanitizeLabel(errorMessage, 160);
    if (m_available == available
        && m_printers == nextPrinters
        && m_jobs == nextJobs
        && m_anyPrinterProcessing == anyProcessing
        && m_hasError == hasError
        && m_activeJobCount == nextActiveJobs
        && m_statusText == nextStatus
        && m_lastError == nextError) {
        return;
    }

    m_available = available;
    m_printers = nextPrinters;
    m_jobs = nextJobs;
    m_jobRecords = trackedJobs;
    m_anyPrinterProcessing = anyProcessing;
    m_hasError = hasError;
    m_activeJobCount = nextActiveJobs;
    m_statusText = nextStatus;
    m_lastError = nextError;
    Q_EMIT stateChanged();
}
