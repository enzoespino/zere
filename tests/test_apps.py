"""The installer lists: well formed, no conflicting editors, and the install map is up to date."""
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def block_keys():
    keys = []
    for raw in (ROOT / "install" / "blocks.txt").read_text().splitlines():
        f = [x.strip() for x in raw.split("|")]
        if f[0] == "block":
            keys.append(f[1])
    return keys


def app_rows():
    rows = []
    for raw in (ROOT / "install" / "apps.txt").read_text().splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            rows.append([f.strip() for f in line.split("|")])
    return rows


LIST_FILES = ("packages.txt", "packages-cli.txt", "packages-laptop.txt", "packages-btrfs.txt", "packages-aur-base.txt")


def package_lists_dict():
    out = {}
    for name in LIST_FILES:
        out[name] = [x.strip() for x in (ROOT / "install" / name).read_text().splitlines()
                     if x.strip() and not x.strip().startswith("#")]
    return out


def package_lists():
    """[(where, [packages])] for every list file and every app row."""
    out = list(package_lists_dict().items())
    for r in app_rows():
        out.append(("apps.txt (%s)" % r[0], r[4].split()))
    return out


def all_packages():
    return [p for _, pk in package_lists() for p in pk]


class AppsTest(unittest.TestCase):
    def test_rows_are_well_formed(self):
        keys = set()
        for r in app_rows():
            self.assertEqual(len(r), 7, r)
            key, block, _label, src, pkgs, default, _desc = r
            self.assertIn(block, block_keys(), r)
            self.assertNotIn(key, keys, "duplicate key " + key)
            keys.add(key)
            self.assertIn(src, ("pacman", "aur", "flatpak"), r)
            self.assertIn(default, ("y", "n"), r)
            self.assertTrue(pkgs, r)

    def test_one_vscode_only(self):
        pkgs = " ".join(r[4] for r in app_rows()).split()
        self.assertNotIn("code", pkgs, "the open-source build conflicts with visual-studio-code-bin (both own /usr/bin/code)")
        self.assertIn("visual-studio-code-bin", pkgs)

    def test_single_discord_client(self):
        keys = [r[0] for r in app_rows()]
        self.assertIn("vesktop", keys)
        self.assertNotIn("discord", keys)
        self.assertNotIn("telegram", keys)

    def test_removed_apps_stay_removed(self):
        everything = " ".join(p for p in all_packages())
        keys = [r[0] for r in app_rows()]
        for gone in ("thefuck", "ollama", "rbw", "spotify-player", "libreoffice-fresh"):
            self.assertNotIn(gone, everything.split())
        for k in ("mpv", "rbw", "spotify-player", "ollama", "libreoffice", "vlc", "swayimg"):
            self.assertNotIn(k, keys)

    def test_a_package_is_in_only_one_list(self):
        seen = {}
        for where, pk in package_lists():
            for p in pk:
                self.assertNotIn(p, seen, "%s is in %s and in %s: keep it in one place" % (p, seen.get(p), where))
                seen[p] = where

    def test_new_system_tools_are_in_the_base(self):
        base = package_lists_dict()["packages.txt"] + package_lists_dict()["packages-cli.txt"]
        for want in ("ufw", "fwupd", "easyeffects", "pavucontrol", "7zip", "ffmpeg", "mise", "jq", "go-yq"):
            self.assertIn(want, base)
        self.assertIn("lazydocker", next(r for r in app_rows() if r[0] == "docker")[4].split())
        self.assertEqual(package_lists_dict()["packages-btrfs.txt"], ["snapper", "btrfs-assistant"])

    def test_lazyvim_has_what_it_needs(self):
        row = next(r for r in app_rows() if r[0] == "lazyvim")
        for need in ("neovim", "gcc", "nodejs"):
            self.assertIn(need, row[4].split())
        # ripgrep, fd and lazygit come from the command line tools list: not installed twice
        cli = package_lists_dict()["packages-cli.txt"]
        for need in ("ripgrep", "fd", "lazygit"):
            self.assertIn(need, cli)
            self.assertNotIn(need, row[4].split())

    def test_requested_apps_exist(self):
        keys = {r[0]: r for r in app_rows()}
        for k in ("obsidian", "docker", "heroic", "virtmanager", "vesktop"):
            self.assertIn(k, keys)
        self.assertEqual(keys["heroic"][1], "gaming")
        self.assertEqual(keys["virtmanager"][1], "programming")

    def test_install_map_is_current(self):
        r = subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "gen-install-map.py"), "--check"],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()
