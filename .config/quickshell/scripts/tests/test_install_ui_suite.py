"""Offline regression tests for the local OpenShell theme installer."""

import os
import shutil
import subprocess
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_PATH = REPO_ROOT / "scripts" / "install-ui-suite.sh"
REGENERATOR = REPO_ROOT.parents[1] / ".local/bin/generate-all-themes.sh"
THEME_PROJECTS = ("openshell-gtk", "openshell-icons", "openshell-kvantum")


def configure_regeneration(home: Path, projects_dir: Path, environment: dict) -> None:
    scripts = home / ".config/quickshell/scripts"
    scripts.mkdir(parents=True)
    for name in ("theme-sources.sh", "theme-sync-lock.sh"):
        shutil.copyfile(SCRIPT_PATH.parent / name, scripts / name)
    environment.update(
        HOME=str(home),
        UI_THEME_PROJECTS_DIR=str(projects_dir),
        XDG_RUNTIME_DIR=str(home / "runtime"),
        QS_THEME_SYNC_LOCK_HELD="0",
    )


def write_source(projects_dir: Path, name: str, build_text: str) -> Path:
    project = projects_dir / name
    binary = project / "bin"
    binary.mkdir(parents=True)
    for script, body in (("build", build_text), ("install", "#!/bin/bash\nexec bin/build\n")):
        path = binary / script
        path.write_text(body)
        path.chmod(0o755)
    return project


def test_dry_run_lists_local_builds_without_network(tmp_path: Path) -> None:
    projects_dir = tmp_path / "projects"
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    marker = tmp_path / "git-called"
    git_stub = bin_dir / "git"
    git_stub.write_text(
        "#!/usr/bin/env bash\n"
        f"printf '%s\\n' \"$*\" >> '{marker}'\n"
        "exit 1\n"
    )
    git_stub.chmod(0o755)

    environment = os.environ.copy()
    environment["PATH"] = f"{bin_dir}{os.pathsep}{environment['PATH']}"
    result = subprocess.run(
        ["bash", str(SCRIPT_PATH), "--dry-run", "--projects-dir", str(projects_dir)],
        cwd=REPO_ROOT,
        env=environment,
        capture_output=True,
        text=True,
        timeout=30,
    )

    assert result.returncode == 0, result.stderr
    assert "git init" not in result.stdout
    assert "git clone" not in result.stdout
    for name in THEME_PROJECTS:
        assert f"{projects_dir}/{name}" in result.stdout
        assert "bin/install" in result.stdout
    assert "[dry-run] UI suite verification" in result.stdout
    assert not marker.exists(), "dry run invoked git"
    assert not projects_dir.exists(), "dry run created the projects directory"


def test_missing_source_stops_before_build(tmp_path: Path) -> None:
    projects_dir = tmp_path / "projects"
    write_source(projects_dir, "openshell-gtk", "#!/bin/bash\nexit 0\n")
    write_source(projects_dir, "openshell-icons", "#!/bin/bash\nexit 0\n")
    environment = os.environ.copy()
    configure_regeneration(tmp_path / "home", projects_dir, environment)

    for command in (
        ["bash", str(SCRIPT_PATH), "--projects-dir", str(projects_dir)],
        ["bash", str(REGENERATOR)],
    ):
        result = subprocess.run(command, env=environment, capture_output=True, text=True, timeout=10)
        assert result.returncode == 1, result.stderr
        assert "openshell-kvantum" in result.stderr
        assert "Missing theme source" in result.stderr
        assert "==>" not in result.stdout
        assert "Regenerating openshell" not in result.stdout


def test_regeneration_uses_custom_source_directory(tmp_path: Path) -> None:
    home = tmp_path / "home"
    projects_dir = tmp_path / "custom projects"
    environment = dict(os.environ)
    configure_regeneration(home, projects_dir, environment)
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    environment["PATH"] = f"{bin_dir}{os.pathsep}{environment['PATH']}"
    notifier = bin_dir / "notify-send"
    notifier.write_text("#!/bin/bash\nexit 0\n")
    notifier.chmod(0o755)
    for name in THEME_PROJECTS:
        write_source(
            projects_dir,
            name,
            "#!/bin/bash\nprintf '%s\\n' \"$PWD\" > generated\n",
        )

    result = subprocess.run(
        ["bash", str(REGENERATOR)], env=environment, capture_output=True, text=True, timeout=10
    )
    assert result.returncode == 0, result.stderr
    for name in THEME_PROJECTS:
        assert (projects_dir / name / "generated").read_text().strip() == str(projects_dir / name)
    assert not (home / "Projects").exists()
