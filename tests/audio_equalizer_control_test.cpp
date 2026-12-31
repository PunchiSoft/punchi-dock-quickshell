// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest/QtTest>
#include "audioequalizercontrol.h"

class AudioEqualizerControlTest : public QObject
{
    Q_OBJECT

private slots:
    void virtualMachineMarkers()
    {
        QVERIFY(!AudioEqualizerControl::isVirtualMachineMarker(QString()));
        QVERIFY(!AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("none")));
        QVERIFY(!AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("ThinkPad X1 Carbon")));
        QVERIFY(AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("kvm")));
        QVERIFY(AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("QEMU Standard PC")));
        QVERIFY(AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("VMware Virtual Platform")));
        QVERIFY(AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("VirtualBox")));
        QVERIFY(AudioEqualizerControl::isVirtualMachineMarker(QStringLiteral("Microsoft Corporation Hyper-V")));
    }

    void externalEqDetection()
    {
        QVERIFY(AudioEqualizerControl::isExternalEqNodeName(QStringLiteral("easyeffects_sink")));
        QVERIFY(AudioEqualizerControl::isExternalEqNodeName(QStringLiteral("jamesdsp_sink")));
        QVERIFY(AudioEqualizerControl::isExternalEqNodeName(QStringLiteral("effect_input.eq6")));
        QVERIFY(!AudioEqualizerControl::isExternalEqNodeName(QStringLiteral("punchi.dashboard.eq.input")));
        QVERIFY(!AudioEqualizerControl::isExternalEqNodeName(QStringLiteral("alsa_output.pci-0000.analog-stereo")));
    }

    void analogProfileAloneDoesNotIdentifyThePort()
    {
        using Route = PunchiSoundDsp::RouteClass;
        const auto node = QStringLiteral("alsa_output.analog-stereo");
        QCOMPARE(AudioEqualizerControl::classifyRouteClass(node, "analog-stereo"), Route::Ambiguous);
        QCOMPARE(AudioEqualizerControl::classifyRouteClass(node, "analog-output-speaker"), Route::InternalSpeakers);
        QCOMPARE(AudioEqualizerControl::classifyRouteClass(node, "analog-output-headphones"), Route::WiredHeadphones);
    }

    void unsupportedOutputModes()
    {
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("alsa_output.pci-0000.analog-stereo"), 2, QStringLiteral("output:analog-stereo")), QString());
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("bluez_output.AA_BB.a2dp-sink"), 2, QStringLiteral("a2dp-sink")), QString());
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("bluez_output.AA_BB.headset-head-unit"), 1, QStringLiteral("headset-head-unit")), QStringLiteral("HFP/HSP"));
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("alsa_output.mono"), 1, QStringLiteral("output:mono")), QStringLiteral("Mono"));
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("alsa_output.surround51"), 6, QStringLiteral("output:analog-surround-51")), QStringLiteral("Surround"));
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("alsa_output.hdmi"), 2, QStringLiteral("output:iec958-stereo")), QStringLiteral("Passthrough"));
        QCOMPARE(AudioEqualizerControl::classifyUnsupportedOutputMode(
            QStringLiteral("auto_null"), 2, QString()), QStringLiteral("dummy"));
    }

    void conflictRemovalAndDummyOutput()
    {
        AudioEqualizerControl control;
        control.setRegistryNames({QStringLiteral("easyeffects_sink"), QStringLiteral("jamesdsp_sink")});
        QVERIFY(control.externalEqDetected());
        control.setRegistryNames({QStringLiteral("jamesdsp_sink")});
        QVERIFY(control.externalEqDetected());
        control.setRegistryNames({QStringLiteral("punchi.dashboard.eq.input")});
        QVERIFY(!control.externalEqDetected());
        control.setTargetOutput(QStringLiteral("auto_null"), QString(), 2, QString());
        QTRY_VERIFY(control.unavailableReason() != QStringLiteral("probing"));
        QVERIFY(!control.available());
        QVERIFY(!control.active());
        QVERIFY(!control.headroomVerified());
    }

    void gainClampingAndPreampMath()
    {
        QCOMPARE(AudioEqualizerControl::clampGainDb(20.0), 12.0);
        QCOMPARE(AudioEqualizerControl::clampGainDb(-20.0), -12.0);
        QCOMPARE(AudioEqualizerControl::clampGainDb(2.3), 2.5);
        QCOMPARE(AudioEqualizerControl::clampGainDb(std::numeric_limits<double>::quiet_NaN()), 0.0);

        const std::array<double, 6> flat { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
        QCOMPARE(AudioEqualizerControl::computePreampDb(flat), 0.0);
        QVERIFY(qAbs(AudioEqualizerControl::preampLinear(0.0) - 1.0) < 0.0001);

        const std::array<double, 6> powerful { 5.0, 3.5, 0.5, 1.5, 3.5, 4.5 };
        QCOMPARE(AudioEqualizerControl::computePreampDb(powerful), -6.0);
        QVERIFY(qAbs(AudioEqualizerControl::preampLinear(-6.0) - 0.501187) < 0.001);
    }

    void filterChainArgsSanitizeTarget()
    {
        const std::array<double, 6> powerful { 5.0, 3.5, 0.5, 1.5, 3.5, 4.5 };
        const QString args = AudioEqualizerControl::buildFilterChainArgs(
            QStringLiteral("alsa_output.\"injected\"\n"), powerful, 0.501187);
        QCOMPARE(args.count(QStringLiteral("\"Gain\" = 0.0")), 6);
        QVERIFY(args.contains(QStringLiteral("filter.smart = true")));
        QVERIFY(args.contains(QStringLiteral("node.passive = true")));
        QVERIFY(args.contains(QStringLiteral("node.virtual = true")));
        QVERIFY(args.contains(QStringLiteral("filter.smart.target = { node.name = \"alsa_output.injected\" }")));
        QVERIFY(args.contains(QStringLiteral("channelVolumes = [ 0.501187 0.501187 ]")));
    }
};

QTEST_MAIN(AudioEqualizerControlTest)
#include "audio_equalizer_control_test.moc"
