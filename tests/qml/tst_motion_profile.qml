// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiMotion.js" as Motion

TestCase {
    name: "SharedMotionProfile"
    function test_nativeReferenceEnvelopesAreExactQtTypes(): void {
        compare(Motion.referenceOutQuad, Easing.OutQuad)
        compare(Motion.referenceInQuad, Easing.InQuad)
        compare(Motion.referenceOutCubic, Easing.OutCubic)
        compare(Motion.referenceInCubic, Easing.InCubic)
        compare(Motion.referenceInOutQuad, Easing.InOutQuad)
        compare(Motion.referenceInOutCubic, Easing.InOutCubic)
        compare(Motion.referenceOutBack, Easing.OutBack)
        compare(Motion.referenceOutElastic, Easing.OutElastic)
        compare(Motion.expansionElasticAmplitude,0.85)
        compare(Motion.expansionElasticPeriod,0.45)
        compare(Motion.capsuleElasticAmplitude,0.75)
        compare(Motion.capsuleElasticPeriod,0.45)
    }
    function test_sharedBezierGeometryRemainsValid(): void {
        for (const curve of [Motion.enter,Motion.exit,Motion.move,Motion.drawer,Motion.ease]) {
            compare(curve.length,6)
            for (const coordinate of curve) verify(Number.isFinite(coordinate))
            compare(curve[4],1)
            compare(curve[5],1)
        }
    }
}
