// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <qqmlintegration.h>

#include <memory>

// Passive CUPS/IPP monitor and bounded job-cancel client for the top-panel
// Printers indicator. Loads libcups.so.2 dynamically at runtime (no build-time
// cups-devel dependency), queries /run/cups/cups.sock off the UI thread only
// while active, and delegates configuration and queue browsing to KDE's
// kcm_printer_manager and plasma-print-queue tools.
class PrinterControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool detailActive READ detailActive WRITE setDetailActive NOTIFY detailActiveChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool hasPrinters READ hasPrinters NOTIFY stateChanged)
    Q_PROPERTY(bool printing READ printing NOTIFY stateChanged)
    Q_PROPERTY(bool hasError READ hasError NOTIFY stateChanged)
    Q_PROPERTY(int printerCount READ printerCount NOTIFY stateChanged)
    Q_PROPERTY(int activeJobCount READ activeJobCount NOTIFY stateChanged)
    Q_PROPERTY(bool queueAppAvailable READ queueAppAvailable CONSTANT)
    Q_PROPERTY(bool settingsAvailable READ settingsAvailable CONSTANT)
    Q_PROPERTY(QVariantList printers READ printers NOTIFY stateChanged)
    Q_PROPERTY(QVariantList jobs READ jobs NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
public:
    enum class PrinterState {
        Idle = 3,
        Printing = 4,
        Stopped = 5
    };

    enum class JobState {
        Pending = 3,
        Held = 4,
        Processing = 5,
        Stopped = 6,
        Canceled = 7,
        Aborted = 8,
        Completed = 9
    };

    struct PrinterRecord {
        QString name;
        QString info;
        QString location;
        QString stateReasons;
        PrinterState state = PrinterState::Idle;
        bool isDefault = false;
        bool acceptingJobs = true;
    };

    struct JobRecord {
        int id = 0;
        QString printerName;
        QString title;
        QString user;
        JobState state = JobState::Pending;
        qint64 sizeBytes = 0;
    };

    explicit PrinterControl(QObject *parent = nullptr);
    ~PrinterControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool detailActive() const { return m_detailActive; }
    void setDetailActive(bool active);
    bool available() const { return m_available; }
    bool hasPrinters() const { return !m_printers.isEmpty(); }
    bool printing() const { return m_activeJobCount > 0 || m_anyPrinterProcessing; }
    bool hasError() const { return m_hasError; }
    int printerCount() const { return static_cast<int>(m_printers.size()); }
    int activeJobCount() const { return m_activeJobCount; }
    bool queueAppAvailable() const { return m_queueAppAvailable; }
    bool settingsAvailable() const { return m_settingsAvailable; }
    QVariantList printers() const { return m_printers; }
    QVariantList jobs() const { return m_jobs; }
    QString statusText() const { return m_statusText; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool cancelJob(const QString &printerName, int jobId);
    Q_INVOKABLE bool openQueue() const;
    Q_INVOKABLE bool openSettings() const;

    // Pure helpers shared by the CUPS worker and deterministic unit tests.
    static QString sanitizeLabel(const QString &raw, int maxLen = 160);
    static bool isValidPrinterName(const QString &name);
    static bool isActionableErrorReason(const QString &reasons);

    void applySnapshot(bool available,
                       const QList<PrinterRecord> &printers,
                       const QList<JobRecord> &jobs,
                       const QString &errorMessage = QString());

signals:
    void activeChanged();
    void detailActiveChanged();
    void stateChanged();

private:
    static constexpr int kMaxPrinters = 32;
    static constexpr int kMaxJobs = 64;
    static constexpr int kIdlePollIntervalMs = 15000;
    static constexpr int kDetailPollIntervalMs = 3000;

    static QString printerStateKey(PrinterState state);
    static QString printerStateText(PrinterState state, bool acceptingJobs);
    static QString jobStateKey(JobState state);
    static QString jobStateText(JobState state);

    void updatePollingTimer();
    bool hasTrackedJob(const QString &printerName, int jobId) const;

    class Backend;
    std::unique_ptr<Backend> m_backend;
    QTimer m_pollTimer;
    bool m_active = false;
    bool m_detailActive = false;
    bool m_available = false;
    bool m_anyPrinterProcessing = false;
    bool m_hasError = false;
    int m_activeJobCount = 0;
    bool m_queueAppAvailable = false;
    bool m_settingsAvailable = false;
    QVariantList m_printers;
    QVariantList m_jobs;
    QList<JobRecord> m_jobRecords;
    QString m_statusText;
    QString m_lastError;
};
