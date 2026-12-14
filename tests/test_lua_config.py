"""Loads the compositor Lua config against a fake Hyprland API (tests/lua/smoke.lua).

hyprland.lua runs every module inside pcall and writes the failures to errors.log, so a typo would otherwise only
show up on the screen of a real session. Skipped when no Lua interpreter is installed (CI installs lua5.4)."""

import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA = next((p for p in (shutil.which(n) for n in ("lua5.4", "lua", "luajit", "lua5.3", "texlua")) if p), None)


def run_config(root, settings=None, config=None):
    """Run the config with a clean HOME; returns (exit code, output, errors.log text)."""
    with tempfile.TemporaryDirectory() as home:
        state = os.path.join(home, ".local", "state")
        os.makedirs(os.path.join(state, "zere"))
        os.makedirs(os.path.join(home, ".config", "zere"))
        for name, text in (("settings.lua", settings), ("config.lua", config)):
            if text is not None:
                with open(os.path.join(home, ".config", "zere", name), "w") as f:
                    f.write(text)
        env = dict(os.environ, HOME=home, XDG_STATE_HOME=state)
        r = subprocess.run(
            [LUA, os.path.join(ROOT, "tests", "lua", "smoke.lua"), root],
            env=env, capture_output=True, text=True, timeout=60,
        )
        log = os.path.join(state, "zere", "errors.log")
        text = ""
        if os.path.exists(log):
            with open(log) as f:
                text = f.read()
        return r.returncode, r.stdout + r.stderr, text


@unittest.skipUnless(LUA, "no Lua interpreter installed")
class LuaConfig(unittest.TestCase):
    def test_every_module_loads(self):
        code, out, log = run_config(ROOT)
        self.assertEqual(log, "", "config errors:\n" + log)
        self.assertEqual(code, 0, out)
        self.assertIn("SMOKE OK", out)

    def test_a_broken_module_is_reported(self):
        # The check above would be worthless if a failing module did not show up: break one in a copy.
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copytree(os.path.join(ROOT, "compositor"), os.path.join(tmp, "compositor"))
            path = os.path.join(tmp, "compositor", "zere", "binds.lua")
            with open(path) as f:
                body = f.read()
            with open(path, "w") as f:
                f.write("error('deliberate')\n" + body)
            code, out, log = run_config(tmp)
        self.assertIn("deliberate", log)

    def test_settings_written_by_the_settings_app_load(self):
        # The shape the Settings app writes: monitors with a position, idle keys, a few plain options.
        settings = (
            "return {\n"
            '  monitors = { { output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 },'
            ' { output = "HDMI-A-1", position = "2560x0" } },\n'
            "  idle = { lock_enabled = true, lock_minutes = 7 },\n"
            "}\n"
        )
        code, out, log = run_config(ROOT, settings)
        self.assertEqual(log, "", "config errors:\n" + log)
        self.assertEqual(code, 0, out)

    def test_every_profile_loads(self):
        # desktop, laptop and the VM profile (software rendering) each go through the same modules.
        for profile in ("desktop", "laptop", "vm"):
            with self.subTest(profile=profile):
                code, out, log = run_config(ROOT, config='return { profile = "%s" }\n' % profile)
                self.assertEqual(log, "", "config errors:\n" + log)
                self.assertEqual(code, 0, out)

    def test_gpu_settings_load(self):
        # NVIDIA, AMD and Intel machines take different branches of env.lua (plus a manual DRM device list).
        for gpu in ("auto", "nvidia", "amd", "intel"):
            with self.subTest(gpu=gpu):
                config = 'return { gpu = "%s", drm_devices = "/dev/dri/card1:/dev/dri/card0" }\n' % gpu
                code, out, log = run_config(ROOT, config=config)
                self.assertEqual(log, "", "config errors:\n" + log)
                self.assertEqual(code, 0, out)

    def test_monitor_layouts_load(self):
        # What the monitors page writes: one screen, two side by side, three with a vertical one.
        layouts = {
            "one": '{ output = "eDP-1", mode = "1920x1080@60", scale = 1.25 }',
            "two": '{ output = "DP-1", mode = "2560x1440@144", position = "0x0" }, { output = "HDMI-A-1", position = "2560x0" }',
            "three": '{ output = "A", position = "0x0" }, { output = "B", position = "1920x0" }, { output = "C", position = "0x1080" }',
            "none": "",
        }
        for name, entries in layouts.items():
            with self.subTest(layout=name):
                code, out, log = run_config(ROOT, settings="return { monitors = { %s } }\n" % entries)
                self.assertEqual(log, "", "config errors:\n" + log)
                self.assertEqual(code, 0, out)

    def test_broken_user_config_does_not_stop_the_session(self):
        # A typo in ~/.config/zere/config.lua: the defaults load, the error is recorded, nothing is raised.
        code, out, log = run_config(ROOT, config="return { this is not lua\n")
        self.assertEqual(code, 0, out)
        self.assertIn("SMOKE OK", out)
        self.assertNotEqual(log, "")


if __name__ == "__main__":
    unittest.main()
