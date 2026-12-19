// SPDX-License-Identifier: GPL-3.0-or-later

#include <QtTest>

#include "desktop/printercontrol.h"

class PrinterControlTest : public QObject
{
    Q_OBJECT

private slots:
    void sanitizeAndValidatePrinterNames()
    {
        QCOMPARE(PrinterControl::sanitizeLabel(QStringLiteral("  HP\tLaser\nJet  ")), QStringLiteral("HP Laser Jet"));
        QCOMPARE(PrinterControl::sanitizeLabel(QString(300, QLatin1Char('A')), 40).size(), 40);
        QVERIFY(PrinterControl::isValidPrinterName(QStringLiteral("HP_LaserJet_400")));
        QVERIFY(!PrinterControl::isValidPrinterName(QString()));
        QVERIFY(!PrinterControl::isValidPrinterName(QStringLiteral("bad/name")));
        QVERIFY(!PrinterControl::isValidPrinterName(QStringLiteral("bad#name")));
        QVERIFY(!PrinterControl::isValidPrinterName(QStringLiteral("bad\nname")));
        QVERIFY(!PrinterControl::isValidPrinterName(QString(129, QLatin1Char('x'))));
    }

    void aggregatesPrintersJobsErrorsAndBounds()
    {
        PrinterControl control;
        QCOMPARE(control.available(), false);
        QCOMPARE(control.hasPrinters(), false);
        QCOMPARE(control.printing(), false);
        QCOMPARE(control.hasError(), false);

        QList<PrinterControl::PrinterRecord> printers;
        PrinterControl::PrinterRecord ready;
        ready.name = QStringLiteral("office-hp");
        ready.info = QStringLiteral("Office HP LaserJet");
        ready.location = QStringLiteral("Floor 2");
        ready.state = PrinterControl::PrinterState::Idle;
        ready.isDefault = true;
        ready.acceptingJobs = true;
        printers.append(ready);

        PrinterControl::PrinterRecord bad;
        bad.name = QStringLiteral("label-stopped");
        bad.state = PrinterControl::PrinterState::Stopped;
        bad.stateReasons = QStringLiteral("media-empty-error");
        bad.acceptingJobs = false;
        printers.append(bad);

        PrinterControl::PrinterRecord invalid;
        invalid.name = QStringLiteral("bad/path");
        printers.append(invalid);

        QList<PrinterControl::JobRecord> jobs;
        PrinterControl::JobRecord j1;
        j1.id = 42;
        j1.printerName = QStringLiteral("office-hp");
        j1.title = QStringLiteral("Invoice.pdf");
        j1.user = QStringLiteral("alice");
        j1.state = PrinterControl::JobState::Processing;
        j1.sizeBytes = 2048;
        jobs.append(j1);

        PrinterControl::JobRecord invalidJob;
        invalidJob.id = 0;
        invalidJob.printerName = QStringLiteral("office-hp");
        jobs.append(invalidJob);

        control.applySnapshot(true, printers, jobs);
        QCOMPARE(control.available(), true);
        QCOMPARE(control.printerCount(), 2);
        QCOMPARE(control.activeJobCount(), 1);
        QCOMPARE(control.printing(), true);
        QCOMPARE(control.hasError(), true);
        QCOMPARE(control.statusText(), QStringLiteral("1 active job"));

        const QVariantMap firstPrinter = control.printers().first().toMap();
        QCOMPARE(firstPrinter.value(QStringLiteral("displayName")).toString(), QStringLiteral("Office HP LaserJet"));
        QCOMPARE(firstPrinter.value(QStringLiteral("isDefault")).toBool(), true);
        QCOMPARE(firstPrinter.value(QStringLiteral("hasError")).toBool(), false);

        const QVariantMap secondPrinter = control.printers().at(1).toMap();
        QCOMPARE(secondPrinter.value(QStringLiteral("state")).toString(), QStringLiteral("stopped"));
        QCOMPARE(secondPrinter.value(QStringLiteral("hasError")).toBool(), true);

        const QVariantMap firstJob = control.jobs().first().toMap();
        QCOMPARE(firstJob.value(QStringLiteral("id")).toInt(), 42);
        QCOMPARE(firstJob.value(QStringLiteral("title")).toString(), QStringLiteral("Invoice.pdf"));
        QCOMPARE(firstJob.value(QStringLiteral("stateText")).toString(), QStringLiteral("Printing"));

        // Reject cancel for inactive control or untracked job IDs.
        QVERIFY(!control.cancelJob(QStringLiteral("office-hp"), 42));
        QVERIFY(!control.cancelJob(QStringLiteral("office-hp"), 999));
        QVERIFY(!control.cancelJob(QStringLiteral("bad/name"), 42));
        QVERIFY(!control.cancelJob(QStringLiteral("office-hp"), 0));
    }

    void detectsActionableErrorReasons()
    {
        QVERIFY(!PrinterControl::isActionableErrorReason(QString()));
        QVERIFY(!PrinterControl::isActionableErrorReason(QStringLiteral("none")));
        QVERIFY(!PrinterControl::isActionableErrorReason(QStringLiteral("connecting-to-device")));
        QVERIFY(PrinterControl::isActionableErrorReason(QStringLiteral("media-empty-warning")));
        QVERIFY(PrinterControl::isActionableErrorReason(QStringLiteral("toner-empty")));
        QVERIFY(PrinterControl::isActionableErrorReason(QStringLiteral("paused")));
        QVERIFY(PrinterControl::isActionableErrorReason(QStringLiteral("offline-report")));
    }

    void enforcesPrinterAndJobCaps()
    {
        QList<PrinterControl::PrinterRecord> printers;
        for (int i = 0; i < 40; ++i) {
            PrinterControl::PrinterRecord rec;
            rec.name = QStringLiteral("printer-%1").arg(i);
            printers.append(rec);
        }
        QList<PrinterControl::JobRecord> jobs;
        for (int i = 1; i <= 80; ++i) {
            PrinterControl::JobRecord rec;
            rec.id = i;
            rec.printerName = QStringLiteral("printer-0");
            jobs.append(rec);
        }

        PrinterControl control;
        control.applySnapshot(true, printers, jobs);
        QCOMPARE(control.printerCount(), 32);
        QCOMPARE(control.activeJobCount(), 64);
    }
};

QTEST_MAIN(PrinterControlTest)
#include "printer_control_test.moc"
