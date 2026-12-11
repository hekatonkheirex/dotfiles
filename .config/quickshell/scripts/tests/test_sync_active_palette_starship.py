"""Offline regression test for sync-active-palette.sh --terminal-only.

The OpenShell palette conversion doubled the backslashes in the Starship heredoc,
so the generated TOML contained ``\\$username`` (an invalid TOML escape) instead
of ``$username\\``. This gate renders both modes in an isolated HOME, keeps the
prompt parseable by Starship, and pins the OpenShell color mapping.
"""

import json
import os
import shutil
import subprocess
import tomllib
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "sync-active-palette.sh"
MODULES = ("c", "lua", "nodejs", "perl", "php", "python", "ruby", "rust")
FORMAT_ITEMS = (
    "username",
    "hostname",
    "directory",
    "git_branch",
    "git_state",
    "git_status",
    "fill",
    "cmd_duration",
    "line_break",
    "python",
    "lua",
    "c",
    "rust",
    "perl",
    "php",
    "ruby",
)

COLORS = {
    "dark": {
        "bg": "#101010",
        "surface": "#111111",
        "raised": "#121212",
        "selection": "#131313",
        "rule": "#141414",
        "rule_strong": "#151515",
        "text": "#d0d0d0",
        "muted": "#a0a0a0",
        "faint": "#808080",
        "accent": "#0000ff",
        "on_accent": "#ffffff",
        "error": "#ff0000",
        "warning": "#ffff00",
        "success": "#00ff00",
    },
    "light": {
        "bg": "#fefefe",
        "surface": "#f0f0f0",
        "raised": "#e0e0e0",
        "selection": "#d0d0d0",
        "rule": "#c0c0c0",
        "rule_strong": "#b0b0b0",
        "text": "#202020",
        "muted": "#505050",
        "faint": "#707070",
        "accent": "#0000aa",
        "on_accent": "#ffffff",
        "error": "#aa0000",
        "warning": "#aa8800",
        "success": "#00aa00",
    },
}

# openshell-palette replaces accent/on_accent with the active Matugen primary.
CACHE_ACCENT = {
    "dark": ("#cc00cc", "#ffeeff"),
    "light": ("#880088", "#ffffff"),
}


def write_sources(home: Path, openshell_palette: Path) -> None:
    bin_dir = home / ".local/bin"
    bin_dir.mkdir(parents=True)
    local_palette = bin_dir / "openshell-palette"
    shutil.copyfile(openshell_palette, local_palette)
    local_palette.chmod(0o755)

    palette_dir = home / "Projects/openshell-gtk/src"
    palette_dir.mkdir(parents=True)
    for mode, colors in COLORS.items():
        body = "".join(
            f"@define-color m_{key} {value};\n" for key, value in colors.items()
        )
        (palette_dir / f"palette-{mode}.css").write_text(body)

    cache_dir = home / ".cache/matugen"
    cache_dir.mkdir(parents=True)
    cache = {
        "_seed": "starship-regression",
        "scheme-expressive": {
            mode: {"primary": accent, "on_primary": on_accent}
            for mode, (accent, on_accent) in CACHE_ACCENT.items()
        },
    }
    (cache_dir / "current_palette.json").write_text(json.dumps(cache))

    quickshell_config = home / ".config/quickshell"
    quickshell_config.mkdir(parents=True)
    (quickshell_config / "colorscheme").write_text("matugen\n")


def run_sync(home: Path, runtime: Path, mode: str) -> None:
    environment = os.environ.copy()
    environment.update(
        HOME=str(home),
        XDG_RUNTIME_DIR=str(runtime),
        XDG_STATE_HOME=str(home / ".local/state"),
        QS_THEME_SYNC_LOCK_HELD="1",
    )
    result = subprocess.run(
        ["bash", str(SCRIPT), "--terminal-only", mode],
        env=environment,
        capture_output=True,
        text=True,
        timeout=30,
    )
    assert result.returncode == 0, result.stderr


def starship_accepts(home: Path, config: Path) -> None:
    environment = os.environ.copy()
    environment.update(HOME=str(home), STARSHIP_CONFIG=str(config))
    result = subprocess.run(
        ["starship", "print-config"],
        env=environment,
        capture_output=True,
        text=True,
        timeout=30,
    )
    assert result.returncode == 0, result.stderr


def expected_format_block() -> list[str]:
    return [
        'format = """',
        *[f"${item}\\" for item in FORMAT_ITEMS],
        '$character"""',
    ]


def assert_rendered(home: Path, mode: str) -> str:
    path = home / f".config/starship/matugen-{mode}.toml"
    text = path.read_text()
    colors = COLORS[mode]
    accent = CACHE_ACCENT[mode][0]

    # A literal backslash-dollar is what Starship's parser rejects.
    assert "\\$" not in text, f"{mode}: generated TOML contains a backslash-dollar"
    assert str(home) not in text, f"{mode}: shell path leaked into the prompt"

    starship_accepts(home, path)

    lines = text.splitlines()
    start = lines.index('format = """')
    block = expected_format_block()
    assert lines[start : start + len(block)] == block, f"{mode}: format block changed"
    assert lines[start + len(block)] == "", f"{mode}: format block is not closed"

    config = tomllib.loads(text)
    assert config["format"] == "".join(f"${item}" for item in FORMAT_ITEMS) + "$character"

    assert config["directory"]["style"] == colors["text"]
    assert config["character"]["success_symbol"] == f"[❯]({accent})"
    assert config["character"]["error_symbol"] == f"[❯]({colors['error']})"
    assert config["character"]["vimcmd_symbol"] == f"[❮]({colors['muted']})"

    assert config["git_branch"]["format"] == "[$branch]($style)"
    assert config["git_branch"]["style"] == accent

    assert config["git_status"]["format"] == (
        "[[(*$conflicted$untracked$modified$staged$renamed$deleted)](218) "
        "($ahead_behind$stashed)]($style)"
    )
    assert config["git_status"]["style"] == colors["muted"]

    assert config["git_state"]["format"] == (
        "\\([$state( $progress_current/$progress_total)]($style)\\) "
    )
    assert config["git_state"]["style"] == colors["warning"]

    assert config["cmd_duration"]["format"] == " [$duration]($style) "
    assert config["cmd_duration"]["style"] == colors["faint"]

    assert config["time"]["format"] == "$time"
    assert config["time"]["disabled"] is False

    for module in MODULES:
        assert config[module]["style"] == accent, f"{mode}: {module} style"

    # write_starship_theme does not map bg/success in this prompt; make the
    # omission explicit so a future mapping change has to update this gate.
    assert colors["accent"] not in text, f"{mode}: palette fallback accent leaked"
    assert colors["bg"] not in text
    assert colors["success"] not in text

    return text


def test_generated_starship_prompts_are_valid_and_keep_openshell_mapping(tmp_path: Path) -> None:
    openshell_palette = shutil.which("openshell-palette")
    assert openshell_palette, "openshell-palette is required for this gate"
    assert shutil.which("starship"), "starship is required for this gate"
    assert shutil.which("jq"), "jq is required for this gate"

    home = tmp_path / "home"
    runtime = tmp_path / "runtime"
    runtime.mkdir(mode=0o700)
    write_sources(home, Path(openshell_palette))

    run_sync(home, runtime, "light")
    light = assert_rendered(home, "light")

    run_sync(home, runtime, "dark")
    dark = assert_rendered(home, "dark")

    assert dark != light, "both modes rendered the same palette"
