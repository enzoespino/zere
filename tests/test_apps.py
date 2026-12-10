"""The installer lists: well formed, no conflicting editors, and the install map is up to date."""
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def app_rows():
    rows = []
    for raw in (ROOT / "install" / "apps.txt").read_text().splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            rows.append([f.strip() for f in line.split("|")])
    return rows


class AppsTest(unittest.TestCase):
    def test_rows_are_well_formed(self):
        keys = set()
        for r in app_rows():
            self.assertEqual(len(r), 6, r)
            key, _label, src, pkgs, default, _desc = r
            self.assertNotIn(key, keys, "duplicate key " + key)
            keys.add(key)
            self.assertIn(src, ("pacman", "aur", "flatpak"), r)
            self.assertIn(default, ("y", "n"), r)
            self.assertTrue(pkgs, r)

    def test_one_vscode_only(self):
        pkgs = " ".join(r[3] for r in app_rows()).split()
        self.assertNotIn("code", pkgs, "the open-source build conflicts with visual-studio-code-bin (both own /usr/bin/code)")
        self.assertIn("visual-studio-code-bin", pkgs)

    def test_single_discord_client(self):
        keys = [r[0] for r in app_rows()]
        self.assertIn("vesktop", keys)
        self.assertNotIn("discord", keys)
        self.assertNotIn("telegram", keys)

    def test_thefuck_in_base(self):
        base = (ROOT / "install" / "packages.txt").read_text().split()
        self.assertIn("thefuck", base)

    def test_lazyvim_has_what_it_needs(self):
        row = next(r for r in app_rows() if r[0] == "lazyvim")
        for need in ("neovim", "ripgrep", "fd", "gcc"):
            self.assertIn(need, row[3].split())

    def test_install_map_is_current(self):
        r = subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "gen-install-map.py"), "--check"],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()
