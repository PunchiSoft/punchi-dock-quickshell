#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Phase 1 package structure, fallback, KCM safety, and broken-root probes for Punchi Radial."""

from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PKG = ROOT / "kwin" / "punchi_radial"
UI_DIR = PKG / "contents" / "ui"


def run_qml_test(qml_text: str, extra_files: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    with tempfile.TemporaryDirectory(prefix="punchi-radial-pkg-") as td:
        tmp = Path(td)
        # Copy the real package UI files into an isolated temp directory.
        ui_copy = tmp / "ui"
        shutil.copytree(UI_DIR, ui_copy)
        if extra_files:
            for rel, content in extra_files.items():
                target = tmp / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(content, encoding="utf-8")
        # Provide a lightweight KWin mock import so main.qml can be probed offscreen
        # outside a live KWin compositor.
        kwin_mock = tmp / "imports" / "org" / "kde" / "kwin"
        kwin_mock.mkdir(parents=True)
        (kwin_mock / "qmldir").write_text("module org.kde.kwin\nTabBoxSwitcher 1.0 TabBoxSwitcher.qml\n", encoding="utf-8")
        (kwin_mock / "TabBoxSwitcher.qml").write_text(
            "import QtQuick\n"
            "QtObject {\n"
            "    default property Item item\n"
            "    property var model: null\n"
            "    property rect screenGeometry: Qt.rect(0, 0, 1280, 720)\n"
            "    property bool visible: false\n"
            "    property bool allDesktops: false\n"
            "    property int currentIndex: 0\n"
            "    property bool noModifierGrab: false\n"
            "    property bool automaticallyHide: true\n"
            "    property bool compositing: true\n"
            "}\n",
            encoding="utf-8",
        )
        tst = tmp / "tst_radial_pkg.qml"
        tst.write_text(qml_text, encoding="utf-8")
        env = dict(os.environ)
        env["QT_QPA_PLATFORM"] = "offscreen"
        env.update(HOME=td, XDG_CONFIG_HOME=str(tmp / "config"), XDG_DATA_HOME=str(tmp / "data"),
                   XDG_CACHE_HOME=str(tmp / "cache"), XDG_STATE_HOME=str(tmp / "state"),
                   XDG_RUNTIME_DIR=td, DBUS_SESSION_BUS_ADDRESS=f"unix:path={tmp}/no-bus",
                   QT_QPA_PLATFORMTHEME="generic", QT_QUICK_BACKEND="software")
        qml_runner = shutil.which("qmltestrunner-qt6") or shutil.which("qmltestrunner")
        assert qml_runner, "qmltestrunner-qt6 not found"
        return subprocess.run(
            [qml_runner, "-import", str(tmp / "imports"), "-input", str(tst)],
            env=env,
            capture_output=True,
            text=True,
            timeout=25,
        )


def test_metadata_and_isolation() -> None:
    meta_path = PKG / "metadata.json"
    assert meta_path.is_file(), "missing metadata.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    assert meta.get("KPackageStructure") == "KWin/WindowSwitcher"
    plugin = meta.get("KPlugin", {})
    assert plugin.get("Id") == "punchi_radial"
    assert plugin.get("Name") == "Punchi Radial"
    assert plugin.get("License") == "GPL-3.0-or-later"
    # Installed KWin package must never import Punchi.Kde, Quickshell, or parent checkout paths.
    for src in sorted(UI_DIR.rglob("*")):
        if src.suffix not in (".qml", ".js"):
            continue
        text = src.read_text(encoding="utf-8")
        assert "Punchi.Kde" not in text, f"forbidden Punchi.Kde import in {src}"
        assert "Quickshell" not in text, f"forbidden Quickshell import in {src}"
        assert '"../' not in text and "'../" not in text, f"forbidden parent path import in {src}"
    # Verify standalone QML child surfaces pass qmllint cleanly.
    qmllint = shutil.which("qmllint-qt6") or shutil.which("qmllint")
    if qmllint:
        child_qmls = [
            str(UI_DIR / name)
            for name in ("RadialCloseButton.qml", "RadialPageLayer.qml", "RadialSurface.qml", "RadialFallback.qml", "RadialSectorMotion.qml")
        ]
        lint_res = subprocess.run([qmllint, "--max-warnings", "0", *child_qmls], capture_output=True, text=True, timeout=25)
        assert lint_res.returncode == 0, f"qmllint failed on radial child QML:\n{lint_res.stdout}{lint_res.stderr}"


def test_normal_empty_kcm_and_child_failures() -> None:
    extra = {
        "ui/BrokenSyntaxChild.qml": "import QtQuick\nItem { property int x: ??? }\n",
        "ui/MissingImportChild.qml": "import NonExistent.Punchi.Missing 9.9\nItem {}\n",
        "ui/BrokenRoot.qml": "import QtQuick\nItem { broken syntax ((( \n",
    }
    qml = r'''import QtQuick
import QtTest
import "ui" as RadialPkg
import "ui/RadialPreferences.js" as RadialPreferences

Item {
    id: root
    width: 640
    height: 480

TestCase {
    id: test
    name: "RadialPackageRecovery"
    when: windowShown

    function makeModel(rows, withMethods): var {
        const listModel = Qt.createQmlObject('import QtQuick; ListModel {}', this)
        for (const r of rows)
            listModel.append(r)
        if (!withMethods)
            return listModel
        // Wrap in a QtObject exposing rowCount/activate/close like KWin ClientModel.
        const wrapper = Qt.createQmlObject(`
            import QtQuick
            QtObject {
                property var inner: null
                property var activated: []
                property var closed: []
                function rowCount() { return inner ? inner.count : 0 }
                function activate(i) { activated.push(i) }
                function close(i) { closed.push(i) }
            }
        `, this)
        wrapper.inner = listModel
        return wrapper
    }

    function test_preferencesValidationRejectsMalformedAndFuture(): void {
        const defaults = RadialPreferences.normalizePreferences(null)
        compare(defaults.size, "normal")
        compare(defaults.capacity, 8)
        compare(defaults.hoverAnimation, "radialHop")
        const future = RadialPreferences.normalizePreferences({ version: 99, size: "small", capacity: 6 })
        compare(future.size, "normal")
        compare(future.capacity, 8)
        const invalid = RadialPreferences.normalizePreferences({ version: 1, size: "giant", capacity: 99, hoverAnimation: "spin", showDots: "bogus" })
        compare(invalid.size, "normal")
        compare(invalid.capacity, 8)
        compare(invalid.hoverAnimation, "radialHop")
        compare(invalid.showPageDots, true)
    }

    function test_normalHostLoadAndKcmExampleModelSafety(): void {
        const comp = Qt.createComponent("ui/main.qml")
        compare(comp.status, Component.Ready, comp.errorString())
        // KCM ExampleModel has no activate() or close() methods.
        const kcmModel = makeModel([{ caption: "Dolphin", icon: "system-file-manager", minimized: false, closeable: true }], false)
        const host = comp.createObject(this, { model: kcmModel, visible: false })
        verify(host !== null)
        compare(host.modelRowCount(), 1)
        compare(host.canCloseWindows(), false)
        // Must be total no-ops without TypeError.
        host.activateWindow(0)
        host.closeWindow(0)
        host.activateWindow(-1)
        host.activateWindow(99)
        host.destroy()
        kcmModel.destroy()
    }

    // Mirror the host's Instantiator lifetime without opening a Plasma
    // window on the offscreen platform.
    Instantiator {
        id: switcher
        active: false
        property var windows: null
        delegate: RadialPkg.RadialSurface {
            model: switcher.windows
            currentIndex: 0
            reducedMotion: true
        }
    }

    function test_closeWithActivePage(): void {
        failOnWarning(/.*updateSlotMetadata.*/)
        const model = makeModel([{ caption: "Window", windowId: "1", closeable: true }], false)
        switcher.windows = model
        for (let i = 0; i < 3; ++i) {
            switcher.active = true
            tryVerify(() => switcher.object && switcher.object.activeDelegateCount === 1)
            const surface = switcher.object
            switcher.active = false
            tryVerify(() => !Qt.isQtObject(surface))
        }
        switcher.windows = null
        model.destroy()
    }

    function test_guardedModelCallsWithKWinMethods(): void {
        const comp = Qt.createComponent("ui/main.qml")
        compare(comp.status, Component.Ready, comp.errorString())
        const kwinModel = makeModel([{ caption: "Konsole", icon: "utilities-terminal", minimized: false, closeable: true }], true)
        const host = comp.createObject(this, { model: kwinModel, visible: false })
        verify(host !== null)
        compare(host.canCloseWindows(), true)
        host.activateWindow(0)
        host.closeWindow(0)
        host.activateWindow(5)
        host.closeWindow(-1)
        compare(kwinModel.activated, [0])
        compare(kwinModel.closed, [0])
        host.destroy()
        kwinModel.destroy()
    }

    function test_fallbackHandlesEmptyModelAndKeyboardNavigation(): void {
        const emptyModel = makeModel([], false)
        const fbComp = Qt.createComponent("ui/RadialFallback.qml")
        compare(fbComp.status, Component.Ready, fbComp.errorString())
        const emptyFb = createTemporaryObject(fbComp, root, {
            model: emptyModel, currentIndex: 0
        })
        verify(emptyFb !== null)
        const emptyLabel = findChild(emptyFb, "punchiRadialFallbackEmpty")
        verify(emptyLabel !== null && emptyLabel.visible)
        // Keys on empty model must not crash or divide by zero.
        emptyFb.forceActiveFocus()
        keyClick(Qt.Key_Down)
        keyClick(Qt.Key_Return)

        const fullModel = makeModel([
            { caption: "One", icon: "", minimized: false },
            { caption: "Two", icon: "missing-icon-name", minimized: true }
        ], false)
        const fb = createTemporaryObject(fbComp, root, {
            model: fullModel, currentIndex: 0
        })
        verify(fb !== null)
        const idxEvents = []
        const actEvents = []
        fb.indexRequested.connect(i => idxEvents.push(i))
        fb.activationRequested.connect(i => actEvents.push(i))
        fb.forceActiveFocus()
        keyClick(Qt.Key_Down)
        compare(idxEvents, [1])
        keyClick(Qt.Key_Return)
        compare(actEvents, [0])
    }

    function test_childFailurePathsTriggerFallback(): void {
        for (const badSource of ["ui/MissingSurface.qml", "ui/BrokenSyntaxChild.qml", "ui/MissingImportChild.qml"]) {
            const harness = Qt.createQmlObject(`
                import QtQuick
                Item {
                    width: 400; height: 300
                    property alias surfaceLoader: sl
                    property alias fallbackLoader: fl
                    Loader { id: sl; source: "${badSource}" }
                    Loader { id: fl; active: sl.status === Loader.Error || sl.item === null; source: "ui/RadialFallback.qml" }
                }
            `, this)
            verify(harness !== null)
            compare(harness.surfaceLoader.status, Loader.Error, "expected error for " + badSource)
            compare(harness.fallbackLoader.status, Loader.Ready, "fallback must load for " + badSource)
            verify(harness.fallbackLoader.item !== null)
            harness.destroy()
        }
    }

    function test_brokenRootDetectedExternallyBeforeActivation(): void {
        const broken = Qt.createComponent("ui/BrokenRoot.qml")
        compare(broken.status, Component.Error)
        verify(broken.errorString().length > 0)
    }
}
}
'''
    res = run_qml_test(qml, extra)
    if res.returncode != 0:
        print(res.stdout)
        print(res.stderr, file=sys.stderr)
        raise SystemExit(res.returncode)
    print(res.stdout.strip())


def test_decoration_parser_and_close_button_fallback() -> None:
    good_svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">'
        '<g id="active-center"><circle cx="8" cy="8" r="6"/></g>'
        '<g id="hover-center"><circle cx="8" cy="8" r="6"/></g>'
        '<g id="pressed-center"><circle cx="8" cy="8" r="6"/></g>'
        '</svg>\n'
    )
    bad_svg = '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><g id="other"/></svg>\n'
    extra = {
        "ui/good_close.svg": good_svg,
        "ui/bad_close.svg": bad_svg,
        "ui/mock_kwinrc": (
            "[org.kde.kdecoration2]\n"
            "library=org.kde.kwin.aurorae.v2\n"
            "theme=__aurorae__svg__TestTheme\n"
        ),
    }
    qml = r'''import QtQuick
import QtCore
import QtTest
import "ui" as RadialPkg
import "ui/RadialDecoration.js" as RadialDecoration

Item {
    width: 200; height: 200
    Settings {
        id: decSettings
        location: Qt.resolvedUrl("ui/mock_kwinrc")
        category: "org.kde.kdecoration2"
    }
    RadialPkg.RadialCloseButton {
        id: closeBtn
        width: 24; height: 24
        tooltipText: "Close window"
    }
    TestCase {
        name: "RadialDecorationCheck"
        when: windowShown

        function test_parseAuroraeThemeNameAndBounds(): void {
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.kwin.aurorae.v2", "__aurorae__svg__MacTahoe-Dark"), "MacTahoe-Dark")
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.kwin.aurorae", "__aurorae__svg__WhiteSur"), "WhiteSur")
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.breeze", "__aurorae__svg__MacTahoe-Dark"), "")
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.kwin.aurorae.v2", "Breeze"), "")
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.kwin.aurorae.v2", "__aurorae__svg__../evil"), "")
            compare(RadialDecoration.parseAuroraeThemeName("org.kde.kwin.aurorae.v2", "__aurorae__svg__a/b"), "")
            compare(RadialDecoration.clampButtonDimension(24, 16), 24)
            compare(RadialDecoration.clampButtonDimension(2, 16), 8)
            compare(RadialDecoration.clampButtonDimension(200, 16), 64)
            compare(RadialDecoration.clampButtonDimension("bad", 16), 16)
            compare(RadialDecoration.urlToLocalPath("file:///tmp/my%20theme/close.svg"), "/tmp/my theme/close.svg")
            compare(RadialDecoration.urlToLocalPath(""), "")
        }

        function test_readonlyKwinrcRead(): void {
            decSettings.sync()
            compare(String(decSettings.value("library", "")), "org.kde.kwin.aurorae.v2")
            compare(String(decSettings.value("theme", "")), "__aurorae__svg__TestTheme")
        }

        function test_closeButtonDecorationAndFallback(): void {
            const goodPath = RadialDecoration.urlToLocalPath(Qt.resolvedUrl("ui/good_close.svg"))
            const badPath = RadialDecoration.urlToLocalPath(Qt.resolvedUrl("ui/bad_close.svg"))
            closeBtn.decorationImagePath = ""
            compare(closeBtn.usingDecoration, false)
            closeBtn.decorationImagePath = goodPath
            compare(closeBtn.usingDecoration, true)
            closeBtn.decorationImagePath = badPath
            compare(closeBtn.usingDecoration, false)
            closeBtn.decorationImagePath = "/nonexistent/punchi/close.svg"
            compare(closeBtn.usingDecoration, false)
        }
    }
}
'''
    res = run_qml_test(qml, extra)
    if res.returncode != 0:
        print(res.stdout)
        print(res.stderr, file=sys.stderr)
        raise SystemExit(res.returncode)
    print(res.stdout.strip())


def main() -> int:
    test_metadata_and_isolation()
    test_normal_empty_kcm_and_child_failures()
    test_decoration_parser_and_close_button_fallback()
    print("Radial package Phase 1 checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
