import importlib.util
import os
from pathlib import Path
import subprocess

import pytest

SPEC = importlib.util.spec_from_file_location("datasystems_vpn", Path(__file__).parents[1] / "datasystems-vpn.py")
vpn = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(vpn)
UUID = "946f2c44-fbbf-4bf8-bdb9-91adc09316b6"


@pytest.fixture
def backend(monkeypatch, tmp_path):
    monkeypatch.setenv("XDG_RUNTIME_DIR", str(tmp_path))
    state = {"connection": "", "answer": "secret with spaces:and=punctuation\n", "response": 0,
             "commands": []}

    def run(args, **kwargs):
        if args[0] == "yad":
            return subprocess.CompletedProcess(args, state["response"], state["answer"], "")
        assert args[0] == "nmcli"
        if "connection.uuid,vpn.service-type" in args:
            return subprocess.CompletedProcess(args, 0, UUID + "\norg.freedesktop.NetworkManager.fortisslvpn\n", "")
        if "GENERAL.STATE" in args:
            return subprocess.CompletedProcess(args, 0, state["connection"], "")
        state["commands"].append((args, kwargs))
        if "up" in args:
            state["connection"] = "activated"
        if "down" in args:
            state["connection"] = ""
        return subprocess.CompletedProcess(args, 0, "", "")

    monkeypatch.setattr(vpn.subprocess, "run", run)
    return state


def test_password_is_only_transmitted_on_stdin_and_never_saved(backend):
    vpn.toggle()
    assert backend["connection"] == "activated"
    commands = backend["commands"]
    assert any("password-flags=2" in args for args, _ in commands)
    activation, options = next((args, kwargs) for args, kwargs in commands if "up" in args)
    assert activation[activation.index("passwd-file") + 1] == "/dev/stdin"
    assert options["input"] == "vpn.secrets.password:secret with spaces:and=punctuation\n"
    assert all("secret with spaces" not in str(args) for args, _ in commands)


@pytest.mark.parametrize("connection", ["", "activated"])
def test_canceled_dialog_preserves_connection(backend, connection):
    backend.update(connection=connection, response=1)
    vpn.toggle()
    assert backend["connection"] == connection
    assert backend["commands"] == []


@pytest.mark.parametrize("password", ["\n", "first\nsecond\n", "first\rsecond\n", "first\x00second\n"])
def test_rejects_password_file_injection_before_any_mutation(backend, password):
    backend["answer"] = password
    with pytest.raises(ValueError):
        vpn.toggle()
    assert backend["commands"] == []


def test_duplicate_toggle_does_not_open_another_dialog(backend, monkeypatch):
    fd = vpn.open_lock()
    vpn.fcntl.flock(fd, vpn.fcntl.LOCK_EX | vpn.fcntl.LOCK_NB)
    monkeypatch.setattr(vpn, "dialog", lambda *args: pytest.fail("duplicate dialog"))
    try:
        vpn.toggle()
        assert backend["commands"] == []
        assert vpn.status() == {"connected": False, "busy": True}
    finally:
        os.close(fd)


@pytest.mark.parametrize("state, connected, busy", [
    ("", False, False), ("activated", True, False),
    ("activating", False, True), ("deactivating", False, True),
])
def test_status_tracks_networkmanager_activation(backend, state, connected, busy):
    backend["connection"] = state
    assert vpn.status() == {"connected": connected, "busy": busy}


def test_confirmed_disconnect_only_deactivates_selected_uuid(backend):
    backend["connection"] = "activated"
    vpn.toggle()
    assert backend["connection"] == ""
    args, _ = backend["commands"][0]
    assert args == ["nmcli", "connection", "down", "uuid", UUID]


def test_activation_failure_does_not_disclose_password_or_leave_lock(backend, monkeypatch, capsys):
    original = vpn.subprocess.run

    def fail_activation(args, **kwargs):
        if "up" in args:
            raise subprocess.CalledProcessError(4, args, output="sensitive-password", stderr="sensitive-password")
        if args[0] == "notify-send":
            assert "sensitive-password" not in str(args)
            return subprocess.CompletedProcess(args, 0)
        return original(args, **kwargs)

    monkeypatch.setattr(vpn.subprocess, "run", fail_activation)
    monkeypatch.setattr(vpn.sys, "argv", ["datasystems-vpn.py", "toggle"])
    assert vpn.main() == 1
    captured = capsys.readouterr()
    assert "sensitive-password" not in captured.out + captured.err
    assert not vpn.locked()
