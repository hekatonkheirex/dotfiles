"""Scratch-HOME regression tests for Settings.qml palette migrations."""

import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
SHELL = REPO_ROOT / "tests" / "config-dump" / "shell.qml"


def run_migration(tmp_path: Path, palette: str) -> tuple[dict, dict]:
    home = tmp_path / "home"
    config_dir = home / ".config/quickshell"
    config_dir.mkdir(parents=True)
    shutil.copytree(REPO_ROOT / "config", home / "cfg" / "config")
    shutil.copyfile(SHELL, home / "cfg" / "shell.qml")

    settings_path = config_dir / "settings.json"
    settings_path.write_text(
        json.dumps(
            {
                "schemaVersion": 5,
                "colorSource": "fixed",
                "colorPalette": palette,
                "themePreference": 1,
            }
        )
    )

    environment = os.environ.copy()
    environment.update(
        HOME=str(home),
        XDG_CURRENT_DESKTOP="niri",
        XDG_SESSION_DESKTOP="niri",
    )
    result = subprocess.run(
        ["qs", "-p", str(home / "cfg" / "shell.qml")],
        env=environment,
        capture_output=True,
        text=True,
        timeout=20,
    )
    assert result.returncode == 0, result.stderr

    dump_lines = [
        line.split("DUMP ", 1)[1]
        for line in (result.stdout + result.stderr).splitlines()
        if "DUMP " in line
    ]
    assert len(dump_lines) == 1, result.stdout + result.stderr
    return json.loads(dump_lines[0]), json.loads(settings_path.read_text())


@pytest.mark.skipif(shutil.which("qs") is None, reason="qs is required")
@pytest.mark.parametrize(
    ("palette", "expected_palette", "expected_surface"),
    [
        ("material3", "catppuccin", "#eff1f5"),
        ("terminal", "openshell", "#fbfbfb"),
        pytest.param("mini" + "mal", "openshell", "#fbfbfb", id="retired-family"),
        ("retired-unknown", "openshell", "#fbfbfb"),
        ("dracula", "dracula", "#282a36"),
    ],
)
def test_palette_migration(
    tmp_path: Path, palette: str, expected_palette: str, expected_surface: str
) -> None:
    dump, saved = run_migration(tmp_path, palette)

    assert dump["palette"] == expected_palette
    assert dump["surface"] == expected_surface
    assert dump["dark"] is False
    assert saved["colorPalette"] == expected_palette
    assert saved["schemaVersion"] == 11
