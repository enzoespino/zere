"""compositor/scripts/zere-idle: the hypridle config produced from the Settings values."""
import json
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "compositor" / "scripts" / "zere-idle"


def generate(idle=None, profile="desktop", raw=None):
    with tempfile.TemporaryDirectory() as home:
        cfg = Path(home, ".config/zere")
        cfg.mkdir(parents=True)
        if raw is not None:
            (cfg / "settings.json").write_text(raw)
        elif idle is not None:
            (cfg / "settings.json").write_text(json.dumps({"idle": idle}))
        env = dict(os.environ, HOME=home)
        r = subprocess.run(["bash", str(SCRIPT), "print", profile], env=env, capture_output=True, text=True, timeout=30)
        assert r.returncode == 0, r.stderr
        return r.stdout


def timeouts(text):
    """[(seconds, command)] of every listener, in order."""
    out = []
    for block in re.findall(r"listener \{(.*?)\n\}", text, re.S):
        t = int(re.search(r"timeout = (\d+)", block).group(1))
        c = re.search(r"on-timeout = (.*)", block).group(1)
        out.append((t, c))
    return out


class IdleTest(unittest.TestCase):
    def test_defaults_match_the_shipped_config(self):
        # 4:30 warning, 5:00 lock, 10:00 screen off: what compositor/hypridle.conf does
        ts = timeouts(generate())
        self.assertEqual([t for t, _ in ts], [270, 300, 600])
        self.assertIn("lock-session", ts[1][1])
        self.assertIn("dpms off", ts[2][1])

    def test_laptop_keeps_suspend_at_fifteen_minutes(self):
        ts = timeouts(generate(profile="laptop"))
        self.assertEqual([t for t, _ in ts], [270, 300, 600, 900])
        self.assertIn("suspend", ts[3][1])

    def test_desktop_never_suspends(self):
        self.assertFalse(any("suspend" in c for _, c in timeouts(generate({"suspend": True}))))

    def test_keep_the_lock_screen_on(self):
        ts = timeouts(generate({"off_enabled": False}))
        self.assertEqual([t for t, _ in ts], [270, 300])
        self.assertFalse(any("dpms off" in c for _, c in ts))

    def test_custom_times(self):
        ts = timeouts(generate({"lock_minutes": 2, "off_minutes": 3}))
        self.assertEqual([t for t, _ in ts], [90, 120, 300])  # lock at 2 min, screen off 3 min after

    def test_no_lock_screen_off_counts_from_idle(self):
        ts = timeouts(generate({"lock_enabled": False, "off_minutes": 4}))
        self.assertEqual([t for t, _ in ts], [240])
        self.assertIn("dpms off", ts[0][1])

    def test_nothing_at_all(self):
        self.assertEqual(timeouts(generate({"lock_enabled": False, "off_enabled": False})), [])

    def test_bad_values_fall_back(self):
        ts = timeouts(generate({"lock_minutes": "soon", "off_minutes": -4, "lock_enabled": "yes"}))
        self.assertEqual([t for t, _ in ts][1], 300)  # lock after the default 5 minutes
        self.assertTrue(all(t >= 10 for t, _ in ts))

    def test_broken_settings_file(self):
        self.assertEqual([t for t, _ in timeouts(generate(raw="{not json"))], [270, 300, 600])


if __name__ == "__main__":
    unittest.main()
