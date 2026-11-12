#!/usr/bin/env python3
"""Terminal-free DATASYSTEMS VPN control through NetworkManager."""

import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys

PROFILE = "DATASYSTEMS-VPN"


def nmcli(*args, **kwargs):
    return subprocess.run(
        ["nmcli", *args], capture_output=True, text=True,
        timeout=kwargs.pop("timeout", 10), check=True, env={**os.environ, "LC_ALL": "C"}, **kwargs,
    ).stdout.strip()


def profile_uuid():
    fields = nmcli("-g", "connection.uuid,vpn.service-type", "connection", "show", "id", PROFILE).splitlines()
    if len(fields) != 2 or fields[1] != "org.freedesktop.NetworkManager.fortisslvpn":
        raise ValueError(f"Configure a FortiSSLVPN profile named {PROFILE}")
    return fields[0]


def connection_state(uuid):
    return nmcli("-g", "GENERAL.STATE", "connection", "show", "uuid", uuid)


def open_lock():
    directory = Path(os.environ["XDG_RUNTIME_DIR"])
    if directory.stat().st_uid != os.getuid():
        raise ValueError("XDG_RUNTIME_DIR does not belong to this user")
    return os.open(directory / "datasystems-vpn.lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)


def locked():
    fd = open_lock()
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return False
    except BlockingIOError:
        return True
    finally:
        os.close(fd)


def status():
    state = connection_state(profile_uuid())
    return {"connected": state == "activated",
            "busy": locked() or state in ("activating", "deactivating")}


def dialog(*args):
    return subprocess.run(
        ["yad", "--title=DATASYSTEMS VPN", "--center", "--width=420", "--fixed", *args],
        capture_output=True, text=True, check=False,
    )


def toggle():
    fd = open_lock()
    try:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 0
        uuid = profile_uuid()
        state = connection_state(uuid)
        if state in ("activating", "deactivating"):
            return 0
        if state == "activated":
            answer = dialog("--image=dialog-question", "--text=Disconnect DATASYSTEMS VPN? This interrupts connections through the VPN.",
                            "--button=Cancel:1", "--button=Disconnect:0")
            if answer.returncode == 0:
                nmcli("connection", "down", "uuid", uuid, timeout=30)
            return 0
        answer = dialog("--entry", "--hide-text", "--entry-label=VPN password",
                        "--text=Connect to DATASYSTEMS VPN. Your password will not be saved.",
                        "--button=Cancel:1", "--button=Connect:0")
        if answer.returncode != 0:
            return 0
        password = answer.stdout.removesuffix("\n")
        if not password or any(char in password for char in "\r\n\x00"):
            raise ValueError("Enter a non-empty, single-line VPN password")
        # NOT_SAVED: NetworkManager must not persist the supplied secret.
        nmcli("connection", "modify", "uuid", uuid, "+vpn.data", "password-flags=2")
        nmcli("--wait", "90", "connection", "up", "uuid", uuid,
              "passwd-file", "/dev/stdin", input="vpn.secrets.password:" + password + "\n", timeout=100)
        return 0
    finally:
        os.close(fd)


def main():
    action = sys.argv[1] if len(sys.argv) == 2 else ""
    try:
        if action == "status":
            print(json.dumps(status()))
            return 0
        if action == "toggle":
            return toggle()
        raise ValueError("Usage: datasystems-vpn.py status | toggle")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        # Never display captured subprocess output: it can contain credentials.
        message = str(error) if not isinstance(error, subprocess.SubprocessError) else "NetworkManager could not complete the VPN operation."
        print(f"DATASYSTEMS VPN: {message}", file=sys.stderr)
        if action == "status":
            print(json.dumps({"connected": False, "busy": False}))
        else:
            subprocess.run(["notify-send", "-u", "normal", "DATASYSTEMS VPN", message], check=False)
        return 1


if __name__ == "__main__":
    sys.exit(main())
