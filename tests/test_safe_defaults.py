"""0.2.1 safety fixes (issue #6): the EC keyboard is only used when the EC
says it has one, and uwctl writes nothing the user hasn't asked for."""

import json
import threading

import pytest

from uwctl import constants as C
from uwctl.controller import Controller
from uwctl.daemon import Daemon
from uwctl.ec import MockEC, default_mock_registers
from uwctl.keyboard import ECKeyboard, open_keyboard, usb_keyboard_controllers
from uwctl.state import StateStore, validate

from conftest import wait_for_daemon


def medion_gm7mx() -> MockEC:
    """Register values from the MEDION ERAZER Beast X10 (GM7Mx) in issue #6:
    no RGB-keyboard bit, but brightness bits set in KBD_STATUS, and the
    keyboard is really an ITE 8291 on USB."""
    m = default_mock_registers()
    m[C.SUPPORT_1] = 0xE0
    m[C.SUPPORT_2] = 0xF0
    m[C.KBD_STATUS] = 0xA0
    return MockEC(preset=m)


def add_usb(fake_sys, port, vid, pid):
    fake_sys.add(f"bus/usb/devices/{port}/idVendor", vid + "\n")
    fake_sys.add(f"bus/usb/devices/{port}/idProduct", pid + "\n")


# ------------------------------------------------------------ keyboard probe
def test_ec_keyboard_needs_rgb_bit(fake_sys):
    ec = medion_gm7mx()
    assert not ECKeyboard.probe(ec)
    assert open_keyboard(ec) is None


def test_ec_keyboard_found_with_rgb_bit(fake_sys, mock_ec):
    assert mock_ec.read(C.SUPPORT_2) & C.RGB_KEYBOARD
    kb = open_keyboard(mock_ec)
    assert isinstance(kb, ECKeyboard) and kb.is_rgb


def test_usb_keyboard_controller_wins_over_ec(fake_sys, mock_ec):
    add_usb(fake_sys, "1-5", "048d", "ce00")      # ITE 8291 per-key keyboard
    assert usb_keyboard_controllers() == ["048d:ce00"]
    assert open_keyboard(mock_ec) is None


def test_ite_lightbar_does_not_hide_ec_keyboard(fake_sys, mock_ec):
    add_usb(fake_sys, "1-6", "048d", "6010")      # ITE 8291 lightbar
    assert usb_keyboard_controllers() == []
    assert isinstance(open_keyboard(mock_ec), ECKeyboard)


def test_forced_ec_backend_skips_checks(fake_sys):
    ec = medion_gm7mx()
    add_usb(fake_sys, "1-5", "048d", "ce00")
    assert isinstance(open_keyboard(ec, prefer="ec"), ECKeyboard)


# ------------------------------------------------- change nothing until asked
def test_fresh_install_writes_nothing(state_path, mock_ec):
    ctl = Controller(StateStore(state_path), ec=mock_ec)
    assert ctl.apply() == {}
    assert mock_ec.writes == []


def test_fresh_daemon_writes_nothing(tmp_path, state_path, fake_sys):
    ec = medion_gm7mx()
    before = dict(ec.mem)
    sock = str(tmp_path / "uwctl.sock")
    d = Daemon(Controller(StateStore(state_path), ec=ec), sock, group="no-such-group-xyz",
               sessions_dir=str(tmp_path / "no-sessions"))
    t = threading.Thread(target=d.run, daemon=True)
    t.start()
    try:
        wait_for_daemon(sock)
        from uwctl.client import Client
        c = Client(sock)
        assert c.call("apply")["errors"] == {}
        c.call("status")
        c.call("capabilities")
    finally:
        d.stop.set()
        t.join(timeout=5)
    d.ctl.release_fans()
    assert ec.writes == [] and ec.mem == before


def test_only_sections_the_user_set_are_applied(state_path, mock_ec):
    ctl = Controller(StateStore(state_path), ec=mock_ec)
    ctl.update({"fans": {"mode": "max"}})
    assert mock_ec.mem[C.MANUAL_FAN_CTRL] & C.FAN_MODE_BOOST
    mock_ec.mem[C.MANUAL_FAN_CTRL] &= ~C.FAN_MODE_BOOST   # firmware reset at reboot
    mock_ec.writes.clear()

    ctl = Controller(StateStore(state_path), ec=mock_ec)
    ctl.apply()
    written = {addr for addr, _ in mock_ec.writes}
    assert written == {C.MANUAL_FAN_CTRL}                 # fans only, no keyboard
    assert mock_ec.mem[C.MANUAL_FAN_CTRL] & C.FAN_MODE_BOOST
    assert json.load(open(state_path))["managed"] == ["fans"]


def test_choosing_a_keyboard_backend_writes_no_colours(state_path, mock_ec):
    ctl = Controller(StateStore(state_path), ec=mock_ec)
    ctl.update({"keyboard": {"backend": "ec"}})
    assert mock_ec.writes == []
    assert not ctl.store.is_managed("keyboard")
    ctl.update({"keyboard": {"colors": ["#ff0000"]}})
    assert ctl.store.is_managed("keyboard") and mock_ec.mem[C.RGB_RED] == 50


def test_state_from_0_2_0_keeps_what_was_set(state_path):
    old = validate({"keyboard": {"colors": ["#ff2d55"]}, "fans": {"mode": "custom"}})
    with open(state_path, "w") as fh:
        json.dump(old, fh)                       # 0.2.0 files have no "managed"
    st = StateStore(state_path)
    assert st.managed == {"keyboard", "fans"}
    assert st.state["keyboard"]["colors"] == ["#ff2d55"]


@pytest.mark.parametrize("managed", [[], ["fans", "bogus"]])
def test_managed_list_round_trip(state_path, managed):
    with open(state_path, "w") as fh:
        json.dump({**validate({}), "managed": managed}, fh)
    st = StateStore(state_path)
    assert st.managed == ({"fans"} if managed else set())
    assert "managed" not in st.state
