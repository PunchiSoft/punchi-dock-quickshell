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
    control.scheduleTrim(30);
    control.scheduleTrim(45);
    QVERIFY(control.pending());

    QTRY_COMPARE(trimmedSpy.count(), 1);
    QCOMPARE(control.trimCount(), 1);
    QVERIFY(!control.pending());
#ifdef Q_OS_LINUX
    QVERIFY(control.currentRssBytes() > 0);
    QVERIFY(control.lastRssBytes() > 0);
#endif
}

void RuntimeMemoryControlTest::trimsInsideQmlEngineContext()
{
    qmlRegisterType<RuntimeMemoryControl>("Punchi.Test", 1, 0, "RuntimeMemoryControl");
    QQmlEngine engine;
    QQmlComponent component(&engine);
    component.setData(
        "import QtQml\n"
        "import Punchi.Test 1.0\n"
        "RuntimeMemoryControl {}\n",
        QUrl());
    QTRY_COMPARE(component.status(), QQmlComponent::Ready);

    std::unique_ptr<QObject> instance(component.create());
    auto *control = qobject_cast<RuntimeMemoryControl *>(instance.get());
    QVERIFY(control != nullptr);
    QCOMPARE(qmlEngine(control), &engine);
    QVERIFY(control->trimNow());
    QCOMPARE(control->trimCount(), 1);
}

QTEST_MAIN(RuntimeMemoryControlTest)
#include "runtime_memory_control_test.moc"
