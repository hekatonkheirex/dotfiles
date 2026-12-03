"""Gate: install-ui-suite.sh dry-run is pinned and does no network work."""

import os
import subprocess
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_PATH = REPO_ROOT / "scripts" / "install-ui-suite.sh"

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
