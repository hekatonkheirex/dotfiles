"""Offline regression tests for the theme installer."""

import os
import shlex
import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_PATH = REPO_ROOT / "scripts" / "install-ui-suite.sh"
REGENERATOR = REPO_ROOT.parents[1] / ".local/bin/generate-all-themes.sh"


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

PINNED_SHAS = (
    "b60b828c9b6d746bc467c5859e959d0d4116cb53",
    "60e0ca248eaf5b965ec45d37976be52d3f22b5cf",
    "c9254e63f8f7d230fde2489c5ad641301ad7ecd6",
    "56464c507192ab9de17d0a4075bb7f21dcfaa1af",
)


def test_dry_run_lists_pinned_commits_without_network(tmp_path: Path) -> None:
    projects_dir = tmp_path / "projects"
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    marker = tmp_path / "git-called"

    # A failed-path git stub proves the dry run never reaches a real clone or
    # fetch, and therefore cannot touch the network.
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
        [
            "bash",
            str(SCRIPT_PATH),
            "--dry-run",
            "--projects-dir",
            str(projects_dir),
        ],
        cwd=REPO_ROOT,
        env=environment,
        capture_output=True,
        text=True,
        timeout=30,
    )

    assert result.returncode == 0, result.stderr
    assert "[dry-run] git init" in result.stdout
    assert "git clone" not in result.stdout
    for sha in PINNED_SHAS:
        assert sha in result.stdout
    assert not marker.exists(), "dry run invoked git"
    assert not projects_dir.exists(), "dry run created the projects directory"


@pytest.mark.parametrize("state", ["wrong-head", "staged", "unstaged", "untracked"])
def test_rejects_existing_checkout_before_build(tmp_path: Path, state: str) -> None:
    projects_dir = tmp_path / "projects"
    checkout = projects_dir / "material3-expressive-shared"
    checkout.mkdir(parents=True)
    real_git = shutil.which("git")
    assert real_git is not None
    environment = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}

    def git(*args: str) -> str:
        return subprocess.check_output(
            [real_git, "-C", str(checkout), *args],
            text=True,
            env=environment,
        )

    git("init", "--quiet")
    source = checkout / "source.py"
    source.write_text("print('original')\n")
    git("add", "source.py")
    git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "fixture")
    if state in ("staged", "unstaged"):
        source.write_text("print('local edit')\n")
        if state == "staged":
            git("add", "source.py")
    if state == "untracked":
        (checkout / "local.py").write_text("print('local file')\n")
    head = git("rev-parse", "HEAD")
    changes = git("status", "--porcelain=v1")

    # Substitute only the upstream commit lookup for dirty cases, check real
    # Git status, and block network commands.
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    git_shim = bin_dir / "git"
    git_shim.write_text(
        "#!/usr/bin/env bash\n"
        "if [[ \"$3\" == rev-parse && \"$4\" == --verify && \"$5\" == HEAD ]]; then\n"
        f"  printf '%s\\n' {shlex.quote(head.strip() if state == 'wrong-head' else PINNED_SHAS[0])}\n"
        "elif [[ \"$4\" == status ]]; then\n"
        f"  exec {shlex.quote(real_git)} \"$@\"\n"
        "else\n"
        "  exit 99\n"
        "fi\n"
    )
    git_shim.chmod(0o755)
    environment["PATH"] = f"{bin_dir}{os.pathsep}{environment['PATH']}"
    configure_regeneration(tmp_path / "home", projects_dir, environment)
    for command in (
        ["bash", str(SCRIPT_PATH), "--projects-dir", str(projects_dir)],
        ["bash", str(REGENERATOR)],
    ):
        result = subprocess.run(command, env=environment, capture_output=True, text=True, timeout=10)
        assert result.returncode == 1, result.stderr
        assert ("expected pinned commit" if state == "wrong-head" else "has local changes") in result.stderr
        assert str(checkout) in result.stderr
        assert "==> Material 3" not in result.stdout
        assert "Regenerating all" not in result.stdout
    assert git("rev-parse", "HEAD") == head
    assert git("status", "--porcelain=v1") == changes


def test_regeneration_uses_custom_source_directory(tmp_path: Path) -> None:
    home = tmp_path / "home"
    projects_dir = tmp_path / "custom projects"
    env = dict(os.environ)
    configure_regeneration(home, projects_dir, env)
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    env["PATH"] = f"{bin_dir}{os.pathsep}{env['PATH']}"
    repos = ["shared", "theme", "icons", "kvantum"]
    for repo in repos:
        checkout = projects_dir / f"material3-expressive-{repo}"
        (checkout / ".git").mkdir(parents=True)
        if repo != "shared":
            (checkout / "generate.py").write_text(
                "from pathlib import Path\nPath('generated').write_text(Path.cwd().name)\n"
            )
    git_shim = bin_dir / "git"
    pins = "\n".join(
        f"  */material3-expressive-{repo}) echo {sha} ;;"
        for repo, sha in zip(repos, PINNED_SHAS)
    )
    git_shim.write_text(
        "#!/bin/bash\n"
        "[[ \"$4\" == status ]] && exit 0\n"
        "[[ \"$3\" == rev-parse ]] || exit 99\n"
        f"case \"$2\" in\n{pins}\n  *) exit 99 ;;\nesac\n"
    )
    git_shim.chmod(0o755)
    notifier = bin_dir / "notify-send"
    notifier.write_text("#!/bin/bash\nexit 0\n")
    notifier.chmod(0o755)

    result = subprocess.run(
        ["bash", str(REGENERATOR)], env=env, capture_output=True, text=True, timeout=10
    )
    assert result.returncode == 0, result.stderr
    for repo in repos[1:]:
        name = f"material3-expressive-{repo}"
        assert (projects_dir / name / "generated").read_text() == name
    assert not (home / "Projects").exists()
