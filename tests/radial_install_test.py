#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Phase 3 tests: Punchi Radial install, update, foreign-collision, rollback, and safe uninstall."""

from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run_install_helper(script_body: str, env: dict[str, str]) -> subprocess.CompletedProcess[str]:
    full = (
        "set -euo pipefail\n"
        f'punchi_project_root="{ROOT}"\n'
        f'punchi_setup_script_dir="{ROOT}/scripts-user"\n'
        f'source "{ROOT}/scripts-user/lib/setup-common.sh"\n'
        f'source "{ROOT}/scripts-user/lib/setup-install.sh"\n'
        "trap punchi_setup_cleanup EXIT\n"
        + script_body
    )
    return subprocess.run(["bash", "-c", full], env=env, capture_output=True, text=True, timeout=30)


def make_env(tmp: Path, build_dir: Path) -> dict[str, str]:
    for sub in ("config", "data", "state", "runtime"):
        (tmp / sub).mkdir(mode=0o700, exist_ok=True)
    env = os.environ.copy()
    env.update({
        "HOME": str(tmp),
        "DBUS_SESSION_BUS_ADDRESS": f"unix:path={tmp}/no-bus",
        "XDG_CACHE_HOME": str(tmp / "cache"),
        "XDG_CONFIG_HOME": str(tmp / "config"),
        "XDG_DATA_HOME": str(tmp / "data"),
        "XDG_DATA_DIRS": str(tmp / "data"),
        "XDG_STATE_HOME": str(tmp / "state"),
        "XDG_RUNTIME_DIR": str(tmp / "runtime"),
        "PUNCHI_BUILD_DIR": str(build_dir),
        "NO_COLOR": "1",
        "TERM": "dumb",
    })
    return env


def write_kde_default(data_root: Path) -> None:
    pkg = data_root / "kwin" / "tabbox" / "thumbnail_grid"
    (pkg / "contents" / "ui").mkdir(parents=True, exist_ok=True)
    (pkg / "metadata.json").write_text(json.dumps({
        "KPackageStructure": "KWin/WindowSwitcher",
        "KPlugin": {"Id": "thumbnail_grid", "Name": "Thumbnail Grid", "Authors": [{"Name": "KDE", "Email": "dev@kde.org"}]},
    }), encoding="utf-8")
    (pkg / "contents" / "ui" / "main.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")


def main() -> int:
    build_dir = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else (ROOT / "build" / "dev")
    backend = build_dir / "punchi-window-state"
    assert backend.is_file(), f"missing backend binary: {backend}"

    with tempfile.TemporaryDirectory(prefix="punchi-radial-install-test-") as td:
        tmp = Path(td)
        env = make_env(tmp, build_dir)
        data_home = tmp / "data"
        cfg_home = tmp / "config"
        state_home = tmp / "state"
        dest = data_home / "kwin" / "tabbox" / "punchi_radial"
        write_kde_default(data_home)

        # 1. Fresh install creates package + marker, never touches kwinrc.
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode == 0, r.stdout + r.stderr
        assert (dest / "metadata.json").is_file()
        assert (dest / "contents/ui/main.qml").is_file()
        assert (dest / ".punchi-radial-install").is_file()
        assert not (cfg_home / "kwinrc").exists()

        # 2. Update replaces cleanly without leaving backup dirs behind.
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode == 0, r.stdout + r.stderr
        leftovers = [p for p in (data_home / "kwin/tabbox").iterdir() if ".punchi_radial." in p.name]
        assert not leftovers, f"stale staging/backup left behind: {leftovers}"

        # Corruption during staging must not displace the working package.
        installed = dest / "contents/ui/RadialDecoration.js"
        before = installed.read_bytes()
        r = run_install_helper("""
cp() {
    command cp "$@" || return 1
    printf 'broken' > "${!#}/contents/ui/RadialDecoration.js"
}
punchi_install_radial_switcher "0.2.0-beta.1"
""", env)
        assert r.returncode != 0 and "RadialDecoration.js" in r.stderr, r.stdout + r.stderr
        assert installed.read_bytes() == before
        assert not (cfg_home / "kwinrc").exists()

        # 3. Uninstall while disabled removes package cleanly and is idempotent.
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode == 0, r.stdout + r.stderr
        assert not dest.exists()
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode == 0, r.stdout + r.stderr

        # 4. Foreign unmarked directory collision is rejected and preserved.
        dest.mkdir(parents=True)
        (dest / "foreign.txt").write_text("keep me\n", encoding="utf-8")
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode != 0
        assert (dest / "foreign.txt").is_file()
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode == 0
        assert (dest / "foreign.txt").is_file()
        (dest / "foreign.txt").unlink()
        dest.rmdir()

        # 5. Symlink destination is rejected.
        real_other = tmp / "other"
        real_other.mkdir()
        dest.symlink_to(real_other)
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode != 0
        assert dest.is_symlink()
        dest.unlink()

        # 6. Active owned main switcher -> uninstall restores kwinrc and removes package.
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode == 0, r.stdout + r.stderr
        (cfg_home / "kwinrc").write_text("[TabBox]\nLayoutName=punchi_radial\n", encoding="utf-8")
        rec_dir = state_home / "punchi-dock-quickshell"
        rec_dir.mkdir(parents=True, exist_ok=True)
        (rec_dir / "radial-switcher-ownership.json").write_text(json.dumps({
            "version": 1,
            "scope": "kwin-tabbox-main",
            "original": {"present": True, "value": "thumbnail_grid"},
            "written": {"present": True, "value": "punchi_radial"},
        }), encoding="utf-8")
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode == 0, r.stdout + r.stderr
        assert not dest.exists()
        assert "LayoutName=thumbnail_grid" in (cfg_home / "kwinrc").read_text(encoding="utf-8")

        # Missing helper after a failed reload: the on-disk layout already
        # changed, but uninstall must retain the package until recovery.
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode == 0, r.stdout + r.stderr
        recovery = rec_dir / "radial-switcher-ownership.json"
        recovery.write_text(json.dumps({
            "version": 1,
            "scope": "kwin-tabbox-main",
            "original": {"present": True, "value": "thumbnail_grid"},
            "written": {"present": True, "value": "punchi_radial"},
            "pending": {"present": True, "value": "thumbnail_grid"},
        }), encoding="utf-8")
        r = run_install_helper("punchi_window_state_backend() { return 1; }\npunchi_uninstall_radial_switcher", env)
        assert r.returncode != 0 and recovery.exists() and dest.is_dir()
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode == 0 and not recovery.exists() and not dest.exists()

        # 7. TabBoxAlternative referencing punchi_radial -> uninstall blocks and preserves package!
        r = run_install_helper('punchi_install_radial_switcher "0.2.0-beta.1"', env)
        assert r.returncode == 0, r.stdout + r.stderr
        (cfg_home / "kwinrc").write_text(
            "[TabBox]\nLayoutName=thumbnail_grid\n\n[TabBoxAlternative]\nLayoutName=punchi_radial\n",
            encoding="utf-8",
        )
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode != 0
        assert dest.is_dir(), "package must be preserved while TabBoxAlternative references it"
        assert "LayoutName=punchi_radial" in (cfg_home / "kwinrc").read_text(encoding="utf-8")

        # 8. External unowned main reference -> uninstall blocks and preserves package!
        (cfg_home / "kwinrc").write_text("[TabBox]\nLayoutName=punchi_radial\n", encoding="utf-8")
        r = run_install_helper("punchi_uninstall_radial_switcher", env)
        assert r.returncode != 0
        assert dest.is_dir(), "package must be preserved when main TabBox is unowned"

        # 9. R02: punchi_validate_radial_source rejects broken QML syntax, missing child, and wrong root.
        import shutil
        good_copy = tmp / "good_radial"
        shutil.copytree(ROOT / "kwin" / "punchi_radial", good_copy)
        r = run_install_helper(f'punchi_validate_radial_source "{good_copy}"', env)
        assert r.returncode == 0, f"positive control failed: {r.stdout}{r.stderr}"

        root_file = good_copy / "contents/ui/main.qml"
        valid_root = root_file.read_text(encoding="utf-8")
        for invalid in (
            "import Nonexistent.Punchi.Module 1.0\n" + valid_root,
            "import QtQuick\nimport org.kde.kwin as KWin\n// KWin.TabBoxSwitcher\nItem {}",
            "import org.kde.kwin as KWin\nKWin.TabBoxSwitcher { property int x: ??? }",
        ):
            root_file.write_text(invalid, encoding="utf-8")
            r = run_install_helper(f'punchi_validate_radial_source "{good_copy}"', env)
            assert r.returncode != 0, f"accepted invalid root: {invalid[:64]}"
        root_file.write_text(valid_root, encoding="utf-8")

        broken_syntax = tmp / "broken_syntax_radial"
        shutil.copytree(ROOT / "kwin" / "punchi_radial", broken_syntax)
        (broken_syntax / "contents/ui/main.qml").write_text(
            "import org.kde.kwin as KWin\nKWin.TabBoxSwitcher { broken syntax ((( \n",
            encoding="utf-8",
        )
        r = run_install_helper(f'punchi_validate_radial_source "{broken_syntax}"', env)
        assert r.returncode != 0, "broken main.qml syntax must be rejected"

        missing_fallback = tmp / "missing_fallback_radial"
        shutil.copytree(ROOT / "kwin" / "punchi_radial", missing_fallback)
        (missing_fallback / "contents/ui/RadialFallback.qml").unlink()
        r = run_install_helper(f'punchi_validate_radial_source "{missing_fallback}"', env)
        assert r.returncode != 0, "missing RadialFallback.qml must be rejected"

        wrong_root = tmp / "wrong_root_radial"
        shutil.copytree(ROOT / "kwin" / "punchi_radial", wrong_root)
        (wrong_root / "contents/ui/main.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
        r = run_install_helper(f'punchi_validate_radial_source "{wrong_root}"', env)
        assert r.returncode != 0, "main.qml without TabBoxSwitcher must be rejected"

        # 10. R03: punchi_uninstall_local stops before removing install_root when Radial uninstall is blocked.
        install_root = data_home / "punchi-dock-quickshell"
        install_root.mkdir(parents=True, exist_ok=True)
        (install_root / ".punchi-dock-quickshell-install").write_text("format=1\n", encoding="utf-8")
        (install_root / "keep-recovery-helper").write_text("ok\n", encoding="utf-8")
        (cfg_home / "kwinrc").write_text(
            "[TabBox]\nLayoutName=thumbnail_grid\n\n[TabBoxAlternative]\nLayoutName=punchi_radial\n",
            encoding="utf-8",
        )
        r = run_install_helper("punchi_uninstall_local 0 0 0", env)
        assert r.returncode != 0, "uninstall_local must fail when Radial is still referenced"
        assert (install_root / "keep-recovery-helper").is_file(), (
            "install_root must be preserved so recovery helper stays available"
        )
        assert dest.is_dir(), "Radial package must stay installed when uninstall_local aborts"

    print("Radial Phase 3 install/update/rollback/uninstall checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
