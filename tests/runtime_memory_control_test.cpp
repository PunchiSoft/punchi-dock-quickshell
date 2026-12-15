// SPDX-License-Identifier: GPL-3.0-or-later
#include "desktop/runtimememorycontrol.h"

#include <QQmlComponent>
#include <QQmlEngine>
#include <QSignalSpy>
#include <QTest>
#include <memory>

class RuntimeMemoryControlTest : public QObject
{
    Q_OBJECT

private slots:
    void coalescesScheduledTrimsAndSupportsCancel();
    void defersAndCoalescesWhileBusy();
    void trimsInsideQmlEngineContext();
};

void RuntimeMemoryControlTest::coalescesScheduledTrimsAndSupportsCancel()
{
    RuntimeMemoryControl control;
    QCOMPARE(control.pending(), false);
    QCOMPARE(control.trimCount(), 0);
    QCOMPARE(control.lastRssBytes(), 0);

    control.scheduleTrim(5000);
    QVERIFY(control.pending());
    control.cancelTrim();
    QVERIFY(!control.pending());
    QCOMPARE(control.trimCount(), 0);

    QSignalSpy trimmedSpy(&control, &RuntimeMemoryControl::trimmed);
    QSignalSpy pendingSpy(&control, &RuntimeMemoryControl::pendingChanged);
    control.scheduleTrim(30);
    control.scheduleTrim(45);
    QVERIFY(control.pending());

    QTRY_COMPARE(trimmedSpy.count(), 1);
    QCOMPARE(control.trimCount(), 1);
    QVERIFY(!control.pending());
    QCOMPARE(pendingSpy.count(), 2);
#ifdef Q_OS_LINUX
    QVERIFY(control.currentRssBytes() > 0);
    QVERIFY(control.lastRssBytes() > 0);
#endif
}

void RuntimeMemoryControlTest::defersAndCoalescesWhileBusy()
{
    RuntimeMemoryControl control;
    control.scheduleTrim(0);
    control.setBusy(true);
    control.scheduleTrim(0);
    QVERIFY(control.pending());
    QVERIFY(!control.trimNow());
    QCoreApplication::processEvents();
    QCOMPARE(control.trimCount(), 0);

    control.setBusy(false);
    QTRY_COMPARE(control.trimCount(), 1);
    QVERIFY(!control.pending());

    control.setBusy(true);
    control.scheduleTrim(0);
    control.cancelTrim();
    control.setBusy(false);
    QCoreApplication::processEvents();
    QCOMPARE(control.trimCount(), 1);
}

void RuntimeMemoryControlTest::trimsInsideQmlEngineContext()
{
    qmlRegisterType<RuntimeMemoryControl>("Punchi.Test", 1, 0, "RuntimeMemoryControl");
    QQmlEngine engine;
    QQmlComponent component(&engine);
    component.setData(
        "import QtQml\n"
        "import Punchi.Test 1.0\n"
        "RuntimeMemoryControl { readonly property bool observedPending: pending }\n",
        QUrl());
    QTRY_COMPARE(component.status(), QQmlComponent::Ready);

    std::unique_ptr<QObject> instance(component.create());
    auto *control = qobject_cast<RuntimeMemoryControl *>(instance.get());
    QVERIFY(control != nullptr);
    QCOMPARE(qmlEngine(control), &engine);
    control->scheduleTrim(20);
    QCOMPARE(instance->property("observedPending").toBool(), true);
    QTRY_COMPARE(control->trimCount(), 1);
    QCOMPARE(instance->property("observedPending").toBool(), false);
    QVERIFY(control->trimNow());
    QCOMPARE(control->trimCount(), 2);
}

QTEST_MAIN(RuntimeMemoryControlTest)
#include "runtime_memory_control_test.moc"
