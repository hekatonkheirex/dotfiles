#!/usr/bin/env python3
import json, os, re, shlex, shutil, tempfile
from pathlib import Path

XDG_DATA_HOME = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share"))
XDG_DATA_DIRS = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")

APP_DIRS = [
    XDG_DATA_HOME / "applications",
    *(Path(d) / "applications" for d in XDG_DATA_DIRS),
]

if os.environ.get("XDG_RUNTIME_DIR"):
    CACHE_DIR = Path(os.environ["XDG_RUNTIME_DIR"]) / "quickshell"
else:
    CACHE_DIR = Path.home() / ".cache" / "quickshell" / "runtime"
CACHE_PATH = CACHE_DIR / "app-cache.json"

ICON_DIRS = []
for d in [XDG_DATA_HOME, *(Path(p) for p in XDG_DATA_DIRS)]:
    icon_dir = d / "icons"
    if icon_dir.exists():
        for themedir in icon_dir.iterdir():
            icondir = themedir / "apps"
            if icondir.exists():
                ICON_DIRS.append(icondir)
    hicolor = d / "icons" / "hicolor"
    if hicolor.exists():
        for szdir in hicolor.iterdir():
            icondir = szdir / "apps"
            if icondir.exists():
                ICON_DIRS.append(icondir)
ICON_DIRS.append(Path("/usr/share/pixmaps"))

def parse_desktop(path):
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except Exception:
        return None
    entry = {}
    section = None
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        if section != "Desktop Entry":
            continue
        m = re.match(r"^([A-Za-z-]+)\[(.+)\]=(.*)", line)
        if m:
            key, lang, val = m.groups()
            if lang.startswith("en"):
                if key not in entry:
                    entry[key] = val.strip()
            continue
        m = re.match(r"^([A-Za-z-]+)=(.*)", line)
        if m:
            key, val = m.groups()
            if key not in entry:
                entry[key] = val.strip()
    return entry

from functools import lru_cache

@lru_cache(maxsize=512)
def resolve_icon(icon_name):
    if not icon_name or icon_name.startswith("/"):
        return icon_name or ""
    for d in ICON_DIRS:
        for ext in (".png", ".svg", ".xpm", ".webp"):
            p = d / f"{icon_name}{ext}"
            if p.exists():
                return str(p)
    return ""

def get_apps_mtime_sum():
    """Fingerprint desktop files, not just directory entries."""
    fingerprint = []
    for appdir in APP_DIRS:
        if not appdir.is_dir():
            continue
        for path in sorted(appdir.rglob("*.desktop")):
            try:
                stat = path.stat()
                fingerprint.append([str(path), stat.st_mtime_ns, stat.st_size])
            except OSError:
                continue
    return fingerprint

CACHE_VERSION = 5

FIELD_CODE_RE = re.compile(r"%[fFuUdDnNickvm]")


def parse_exec(exec_cmd):
    """Parse a desktop Exec value without invoking a shell."""
    cleaned = FIELD_CODE_RE.sub("", exec_cmd).strip()
    if not cleaned:
        return []
    try:
        return [token for token in shlex.split(cleaned, comments=False, posix=True) if token]
    except ValueError:
        return []

def load_cache(fingerprint):
    if CACHE_PATH.exists():
        try:
            with open(CACHE_PATH, "r", encoding="utf-8") as f:
                data = json.load(f)
                if data.get("fingerprint") == fingerprint and data.get("version") == CACHE_VERSION:
                    return data.get("apps")
        except Exception:
            pass
    return None

def save_cache(fingerprint, apps):
    temporary_path = None
    try:
        CACHE_DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
        if CACHE_DIR.stat().st_mode & 0o777 != 0o700:
            os.chmod(CACHE_DIR, 0o700)
        fd, temporary_path = tempfile.mkstemp(prefix="app-cache.", dir=CACHE_DIR)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump({"fingerprint": fingerprint, "version": CACHE_VERSION, "apps": apps}, f)
            f.flush()
            os.fsync(f.fileno())
        os.chmod(temporary_path, 0o600)
        os.replace(temporary_path, CACHE_PATH)
    except Exception:
        if temporary_path:
            try:
                os.unlink(temporary_path)
            except OSError:
                pass


def scan_apps():
    apps = []
    # Freedesktop precedence is per desktop-file ID: the first entry wins,
    # including Hidden=true tombstones in the user data directory.
    seen_ids = set()
    for appdir in APP_DIRS:
        if not appdir.is_dir():
            continue
        for f in sorted(appdir.rglob("*.desktop")):
            desktop_id = f.relative_to(appdir).as_posix().replace("/", "-")
            if desktop_id in seen_ids:
                continue
            seen_ids.add(desktop_id)
            entry = parse_desktop(f)
            if not entry:
                continue
            if entry.get("Hidden", "false").lower() in ("true", "1"):
                continue
            if entry.get("NoDisplay", "false").lower() in ("true", "1"):
                continue
            name = entry.get("Name", f.stem)
            exec_cmd = entry.get("Exec", "")
            if not exec_cmd:
                continue
            argv = parse_exec(exec_cmd)
            if not argv:
                continue
            icon_name = entry.get("Icon", "")
            apps.append({
                "name": name,
                "exec": exec_cmd,
                "argv": argv,
                "try_exec": entry.get("TryExec", ""),
                "icon": resolve_icon(icon_name),
                "comment": entry.get("Comment", ""),
                "generic_name": entry.get("GenericName", ""),
                "keywords": entry.get("Keywords", ""),
                "categories": entry.get("Categories", ""),
                "terminal": entry.get("Terminal", "false").lower() == "true",
            })
    apps.sort(key=lambda a: a["name"].lower())
    return apps


def main():
    fingerprint = get_apps_mtime_sum()
    apps = load_cache(fingerprint)
    if apps is None:
        apps = scan_apps()
        save_cache(fingerprint, apps)

    # Uninstalling an executable need not change its leftover desktop file.
    # Keep unavailable entries in the cache so reinstalls are picked up too.
    print(json.dumps([
        app for app in apps
        if shutil.which(app["argv"][0])
        and (not app["try_exec"] or shutil.which(app["try_exec"]))
    ]))

if __name__ == "__main__":
    main()
