// SPDX-License-Identifier: GPL-3.0-or-later
#include <QSignalSpy>
#include <QtTest>

#include "adapters/kde/native/desktop/cameramonitorcontrol.h"

class CameraMonitorControlTest : public QObject
{
    Q_OBJECT
private slots:
    void classifiesMediaClassesAndFiltersScreenCapture()
    {
        QVERIFY(CameraMonitorControl::isCameraMediaClass(QStringLiteral("Video/Source"), QString()));
        QVERIFY(CameraMonitorControl::isCameraMediaClass(QStringLiteral("Video/Source"), QStringLiteral("Camera")));
        QVERIFY(!CameraMonitorControl::isCameraMediaClass(QStringLiteral("Video/Source"), QStringLiteral("Screen")));
        QVERIFY(!CameraMonitorControl::isCameraMediaClass(QStringLiteral("Audio/Source"), QString()));
        QVERIFY(!CameraMonitorControl::isCameraMediaClass(QStringLiteral("Video/Sink"), QString()));

        QVERIFY(CameraMonitorControl::isVideoInputClientClass(QStringLiteral("Stream/Input/Video"), QString()));
        QVERIFY(CameraMonitorControl::isVideoInputClientClass(QStringLiteral("Stream/Input/Video"), QStringLiteral("Camera")));
        QVERIFY(!CameraMonitorControl::isVideoInputClientClass(QStringLiteral("Stream/Input/Video"), QStringLiteral("Screen")));
        QVERIFY(!CameraMonitorControl::isVideoInputClientClass(QStringLiteral("Stream/Input/Audio"), QString()));

        QCOMPARE(CameraMonitorControl::sanitizeLabel(QStringLiteral("  Web\ncam\t1  ")), QStringLiteral("Webcam1"));
        QCOMPARE(CameraMonitorControl::sanitizeLabel(QString(200, QLatin1Char('x')), 64).size(), 64);
    }

    void aggregatesCamerasActiveAppsAndBoundsSnapshot()
    {
        CameraMonitorControl control;
        QCOMPARE(control.active(), false);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.hasCameras(), false);
        QCOMPARE(control.inUse(), false);

        QSignalSpy spy(&control, &CameraMonitorControl::stateChanged);

        // Connected with no cameras.
        control.applySnapshot(true, {});
        QCOMPARE(control.available(), true);
        QCOMPARE(control.hasCameras(), false);
        QCOMPARE(control.inUse(), false);
        QCOMPARE(control.statusText(), QStringLiteral("No cameras detected"));
        QCOMPARE(spy.count(), 1);

        // Connected with an idle camera.
        CameraMonitorControl::NodeRecord cam1;
        cam1.id = 64;
        cam1.isCameraSource = true;
        cam1.description = QStringLiteral("Integrated Camera");
        cam1.state = CameraMonitorControl::NodeState::Suspended;

        control.applySnapshot(true, {cam1});
        QCOMPARE(control.hasCameras(), true);
        QCOMPARE(control.cameraCount(), 1);
        QCOMPARE(control.inUse(), false);
        QCOMPARE(control.statusText(), QStringLiteral("Integrated Camera · Idle"));

        // Camera enters Running with duplicate running Firefox client nodes and one idle client.
        cam1.state = CameraMonitorControl::NodeState::Running;
        CameraMonitorControl::NodeRecord client1;
        client1.id = 101;
        client1.isVideoClient = true;
        client1.appName = QStringLiteral("Firefox");
        client1.state = CameraMonitorControl::NodeState::Running;

        CameraMonitorControl::NodeRecord client2;
        client2.id = 102;
        client2.isVideoClient = true;
        client2.appName = QStringLiteral("Firefox");
        client2.state = CameraMonitorControl::NodeState::Running;

        CameraMonitorControl::NodeRecord idleClient;
        idleClient.id = 103;
        idleClient.isVideoClient = true;
        idleClient.appName = QStringLiteral("OBS Studio");
        idleClient.state = CameraMonitorControl::NodeState::Suspended;

        control.applySnapshot(true, {cam1, client1, client2, idleClient});
        QCOMPARE(control.inUse(), true);
        QCOMPARE(control.activeCameraCount(), 1);
        QCOMPARE(control.statusText(), QStringLiteral("Integrated Camera in use"));
        QCOMPARE(control.activeApps().size(), 1);
        QCOMPARE(control.activeApps().first().toMap().value(QStringLiteral("name")).toString(),
            QStringLiteral("Firefox"));

        // Second running camera switches status text to plural count.
        CameraMonitorControl::NodeRecord cam2;
        cam2.id = 70;
        cam2.isCameraSource = true;
        cam2.description = QStringLiteral("USB Webcam");
        cam2.state = CameraMonitorControl::NodeState::Running;

        control.applySnapshot(true, {cam1, cam2, client1});
        QCOMPARE(control.cameraCount(), 2);
        QCOMPARE(control.activeCameraCount(), 2);
        QCOMPARE(control.statusText(), QStringLiteral("2 cameras in use"));

        // Oversized node list stays bounded at 32 entries.
        QList<CameraMonitorControl::NodeRecord> many;
        for (std::uint32_t i = 0; i < 40; ++i) {
            CameraMonitorControl::NodeRecord rec;
            rec.id = i + 1;
            rec.isCameraSource = true;
            rec.name = QStringLiteral("cam-%1").arg(i);
            rec.state = CameraMonitorControl::NodeState::Idle;
            many.append(rec);
        }
        control.applySnapshot(true, many);
        QCOMPARE(control.cameraCount(), 32);

        // Disconnecting clears everything cleanly.
        control.applySnapshot(false, {});
        QCOMPARE(control.available(), false);
        QCOMPARE(control.cameraCount(), 0);
        QCOMPARE(control.inUse(), false);
        QCOMPARE(control.statusText(), QStringLiteral("Camera monitor unavailable"));
    }

    void deactivatesCleanlyEvenWithoutPipeWireDaemon()
    {
        qputenv("PIPEWIRE_REMOTE", QByteArrayLiteral("nonexistent-punchi-test-socket"));
        CameraMonitorControl control;
        for (int cycle = 0; cycle < 3; ++cycle) {
            control.setActive(true);
            QCOMPARE(control.active(), true);
            control.setActive(false);
            QCOMPARE(control.active(), false);
            QCOMPARE(control.available(), false);
            QCOMPARE(control.inUse(), false);
        }
    }
};

QTEST_MAIN(CameraMonitorControlTest)
#include "camera_monitor_control_test.moc"
