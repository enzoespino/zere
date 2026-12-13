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


def run_config(root, settings=None):
    """Run the config with a clean HOME; returns (exit code, output, errors.log text)."""
    with tempfile.TemporaryDirectory() as home:
        state = os.path.join(home, ".local", "state")
        os.makedirs(os.path.join(state, "zere"))
        if settings is not None:
            os.makedirs(os.path.join(home, ".config", "zere"))
            with open(os.path.join(home, ".config", "zere", "settings.lua"), "w") as f:
                f.write(settings)
        env = dict(os.environ, HOME=home, XDG_STATE_HOME=state)
        r = subprocess.run(
            [LUA, os.path.join(ROOT, "tests", "lua", "smoke.lua"), root],
            env=env, capture_output=True, text=True, timeout=60,
        )
        log = os.path.join(state, "zere", "errors.log")
        text = open(log).read() if os.path.exists(log) else ""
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


if __name__ == "__main__":
    unittest.main()
