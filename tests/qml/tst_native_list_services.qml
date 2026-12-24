// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../modules/topbar"
import "../../services"
import "../../services/PunchiNativeLists.js" as PunchiNativeLists

// The list services must accept the sequences C++ adapters deliver, which are
// not JS arrays, as well as the arrays used by mocks.
TestCase {
    id: test
    name: "NativeListServices"
    when: windowShown
    width: 400
    height: 600

    Component {
        id: nativeProvider
        QtObject {
            property bool available: true
            property list<var> layouts: [{index: 0, badge: "US"}, {index: 1, badge: "LAT"}]
            property list<var> cameras: [{name: "Webcam"}]
            property list<var> activeApps: [{name: "Meet"}]
            property list<var> devices: [{id: "phone"}]
            property list<var> vaults: [{device: "vault"}]
            property list<var> printers: [{name: "Laser"}]
            property list<var> jobs: [{id: 7}]
            property list<var> searchResults: [{name: "Lima"}]
        }
    }
    Component { id: keyboardService; PunchiKeyboardLayoutService {} }
    Component { id: cameraService; PunchiCameraMonitorService {} }
    Component { id: connectService; PunchiKdeConnectService {} }
    Component { id: vaultService; PunchiPlasmaVaultService {} }
    Component { id: printerService; PunchiPrinterService {} }
    Component { id: weatherService; PunchiWeatherService {} }
    Component { id: keyboardView; PunchiTopBarKeyboardControl {} }
    Component { id: cameraView; PunchiTopBarCameraControl {} }
    Component { id: connectView; PunchiTopBarKdeConnectControl {} }
    Component { id: vaultView; PunchiTopBarVaultControl {} }
    Component { id: printerView; PunchiTopBarPrintersControl {} }

    function test_nativeListsReachTheViews_data(): var {
        return [
            {tag: "layouts", service: keyboardService, lists: ["layouts"]},
            {tag: "cameras", service: cameraService, lists: ["cameras", "activeApps"]},
            {tag: "devices", service: connectService, lists: ["devices"]},
            {tag: "vaults", service: vaultService, lists: ["vaults"]},
            {tag: "printers", service: printerService, lists: ["printers", "jobs"]},
            {tag: "weather", service: weatherService, lists: ["searchResults"]}
        ]
    }
    function test_nativeListsReachTheViews(data: var): void {
        const provider = createTemporaryObject(nativeProvider, test)
        const service = createTemporaryObject(data.service, test)
        for (const name of data.lists) {
            compare(service[name], [])
            verify(!Array.isArray(provider[name]), "the fixture must behave like C++")
        }
        service.provider = provider
        for (const name of data.lists) {
            // The balloons read these lists behind their own Array.isArray().
            verify(Array.isArray(service[name]), name)
            compare(service[name].length, provider[name].length)
            compare(service[name][0], provider[name][0])
        }
    }

    function test_balloonsShowTheirRows_data(): var {
        return [
            {tag: "keyboard", service: keyboardService, view: keyboardView,
                rows: ["topBarKeyboardLayoutRow-0", "topBarKeyboardLayoutRow-1"]},
            {tag: "camera", service: cameraService, view: cameraView,
                rows: ["topBarCameraRow-0", "topBarCameraApp-0"]},
            {tag: "connect", service: connectService, view: connectView,
                rows: ["topBarKdeConnectDevice-phone"]},
            {tag: "vault", service: vaultService, view: vaultView, rows: ["topBarVaultRow-0"]},
            {tag: "printers", service: printerService, view: printerView,
                rows: ["topBarPrinterRow-0", "topBarPrintJobRow-0"]}
        ]
    }
    function test_balloonsShowTheirRows(data: var): void {
        const provider = createTemporaryObject(nativeProvider, test)
        const service = createTemporaryObject(data.service, test, {provider: provider})
        const view = createTemporaryObject(data.view, test, {control: service, width: 360})
        for (const name of data.rows)
            verify(findChild(view, name) !== null, name)
    }
    function test_otherValuesAreEmptyLists(): void {
        for (const value of [undefined, null, "text", 3, {}])
            compare(PunchiNativeLists.toArray(value), [])
    }
}
