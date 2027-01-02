// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include "audiodeviceobserver.h"

class AudioDeviceObserverTest : public QObject
{
    Q_OBJECT
private slots:
    void classifiesTransports()
    {
        QCOMPARE(AudioDeviceObserver::classifyTransport("headphones", "pci", "analog-output-headphones", "alsa_card.pci-0000_06_00.6"), QStringLiteral("jack"));
        QCOMPARE(AudioDeviceObserver::classifyTransport("speaker", "pci", "analog-output-speaker", "alsa_card.pci-0000_06_00.6"), QStringLiteral("speaker"));
        QCOMPARE(AudioDeviceObserver::classifyTransport("hdmi", "pci", "hdmi-output-0", "alsa_card.pci-0000_01_00.1"), QStringLiteral("hdmi"));
        QCOMPARE(AudioDeviceObserver::classifyTransport("unknown", "usb", "analog-output", "alsa_card.usb-Sample-00"), QStringLiteral("usb"));
        QCOMPARE(AudioDeviceObserver::classifyTransport("", "bluetooth", "headphone-output", "bluez_card.XX_XX"), QStringLiteral("bluetooth"));
    }

    void buildsFriendlyAndStableIdentity()
    {
        AudioDeviceObserver::RouteRecord hdmi;
        hdmi.deviceName = QStringLiteral("alsa_card.pci-0000_01_00.1");
        hdmi.routeName = QStringLiteral("hdmi-output-0");
        hdmi.portType = QStringLiteral("hdmi");
        hdmi.deviceBus = QStringLiteral("pci");
        hdmi.productName = QStringLiteral("LG FULL HD");
        hdmi.routeDescription = QStringLiteral("HDMI / DisplayPort");

        QCOMPARE(AudioDeviceObserver::friendlyLabelFor(hdmi), QStringLiteral("LG FULL HD"));
        QCOMPARE(AudioDeviceObserver::connectorLabelFor(hdmi), QStringLiteral("HDMI / DisplayPort"));
        QCOMPARE(AudioDeviceObserver::stableIdentityKey(hdmi.deviceName, hdmi.routeName),
            QStringLiteral("alsa_card.pci-0000_01_00.1::hdmi-output-0"));
        QVERIFY(AudioDeviceObserver::stableIdentityKey(QString(), QStringLiteral("port")).isEmpty());
    }

    void parsesMetadataAndFiltersVirtual()
    {
        QCOMPARE(AudioDeviceObserver::extractMetadataNodeName(
            QStringLiteral("{\"name\":\"alsa_output.pci-0000_06_00.6.analog-stereo\"}")),
            QStringLiteral("alsa_output.pci-0000_06_00.6.analog-stereo"));
        QVERIFY(AudioDeviceObserver::extractMetadataNodeName(
            QStringLiteral("{\"name\":\"punchi.sound.dsp.abc.input\"}")).isEmpty());
        QVERIFY(AudioDeviceObserver::extractMetadataNodeName(QStringLiteral("{not-json")).isEmpty());

        AudioDeviceObserver::RouteRecord dsp;
        dsp.deviceName = QStringLiteral("punchi.sound.dsp.123");
        dsp.routeName = QStringLiteral("out");
        QVERIFY(!AudioDeviceObserver::isPhysicalRouteCandidate(dsp));
    }

    void appliesSnapshotWithGeneration()
    {
        AudioDeviceObserver observer;
        const quint64 initialGen = observer.generation();

        AudioDeviceObserver::RouteRecord hp;
        hp.deviceId = 45;
        hp.routeIndex = 3;
        hp.deviceName = QStringLiteral("alsa_card.pci-0000_06_00.6");
        hp.routeName = QStringLiteral("analog-output-headphones");
        hp.routeDescription = QStringLiteral("Headphones");
        hp.portType = QStringLiteral("headphones");
        hp.deviceBus = QStringLiteral("pci");
        hp.availability = QStringLiteral("yes");
        hp.active = true;

        observer.applySnapshot(true, {hp}, QStringLiteral("alsa_output.pci-0000_06_00.6.analog-stereo"), true);

        QVERIFY(observer.available());
        QCOMPARE(observer.generation(), initialGen + 1);
        QCOMPARE(observer.routes().size(), 1);
        const QVariantMap map = observer.routes().first().toMap();
        QCOMPARE(map.value("transport").toString(), QStringLiteral("jack"));
        QCOMPARE(map.value("available").toBool(), true);
        QCOMPARE(map.value("handsFree").toBool(), false);
    }

    void filtersRoutesByActiveProfileAndClassifiesHandsFree()
    {
        QVERIFY(AudioDeviceObserver::routeMatchesActiveProfile(131073, {131073, 131074}));
        QVERIFY(!AudioDeviceObserver::routeMatchesActiveProfile(131073, {196864}));
        QVERIFY(AudioDeviceObserver::routeMatchesActiveProfile(-1, {196864}));
        QVERIFY(AudioDeviceObserver::routeMatchesActiveProfile(131073, {}));

        QVERIFY(AudioDeviceObserver::isHandsFreeRoute(
            QStringLiteral("headphone-hf-output"), QStringLiteral("Handsfree"),
            QStringLiteral("audio-headset-bluetooth")));
        QVERIFY(AudioDeviceObserver::isHandsFreeRoute(
            QStringLiteral("headset-output"), QStringLiteral("headset-head-unit"), QString()));
        QVERIFY(!AudioDeviceObserver::isHandsFreeRoute(
            QStringLiteral("headphone-output"), QStringLiteral("Headphone"),
            QStringLiteral("audio-headphones-bluetooth")));

        AudioDeviceObserver observer;
        AudioDeviceObserver::RouteRecord hfp;
        hfp.deviceId = 71;
        hfp.routeIndex = 2;
        hfp.deviceName = QStringLiteral("bluez_card.test");
        hfp.routeName = QStringLiteral("headphone-hf-output");
        hfp.routeDescription = QStringLiteral("Handsfree");
        hfp.deviceBus = QStringLiteral("bluetooth");
        hfp.iconName = QStringLiteral("audio-headset-bluetooth");
        hfp.availability = QStringLiteral("yes");
        hfp.active = true;
        observer.applySnapshot(true, {hfp}, QStringLiteral("bluez_output.test.1"), true);
        QCOMPARE(observer.routes().size(), 1);
        const QVariantMap map = observer.routes().first().toMap();
        QCOMPARE(map.value("transport").toString(), QStringLiteral("bluetooth"));
        QCOMPARE(map.value("handsFree").toBool(), true);

        AudioDeviceObserver::RouteRecord usbHeadset;
        usbHeadset.deviceId = 72;
        usbHeadset.routeIndex = 1;
        usbHeadset.deviceName = QStringLiteral("alsa_card.usb-Sample-00");
        usbHeadset.routeName = QStringLiteral("headset-output");
        usbHeadset.deviceBus = QStringLiteral("usb");
        usbHeadset.availability = QStringLiteral("yes");
        usbHeadset.active = true;
        observer.applySnapshot(true, {usbHeadset}, QStringLiteral("alsa_output.usb-Sample-00"), true);
        QCOMPARE(observer.routes().size(), 1);
        const QVariantMap usbMap = observer.routes().first().toMap();
        QCOMPARE(usbMap.value("transport").toString(), QStringLiteral("usb"));
        QCOMPARE(usbMap.value("handsFree").toBool(), false);
    }
};

QTEST_MAIN(AudioDeviceObserverTest)
#include "audio_device_observer_test.moc"
