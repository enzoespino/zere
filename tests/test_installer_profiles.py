"""The installer in --dry-run for every profile and option set, as a normal user on a fake CachyOS (ZERE_FORCE).

It cannot prove the packages install, but it catches what breaks on only some machines: a profile whose list
fails, an option that aborts, or a dry run that writes something."""

import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INSTALL = os.path.join(ROOT, "install", "install.sh")


def run(home, *args, **extra):
    env = dict(os.environ, HOME=home, ZERE_FORCE="1", **extra)
    cmd = ["bash", INSTALL, "--dry-run", "--yes", *args]
    if os.geteuid() == 0:  # the installer refuses root: drop to "nobody" (CI runs as a normal user)
        cmd = ["setpriv", "--reuid=65534", "--regid=65534", "--clear-groups", *cmd]
    return subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=120)


@unittest.skipIf(os.geteuid() == 0 and not shutil.which("setpriv"), "cannot drop root")
class InstallerProfiles(unittest.TestCase):
    def go(self, *args, **extra):
        with tempfile.TemporaryDirectory() as home:
            os.chmod(home, 0o777)
            r = run(home, *args, **extra)
            left = os.listdir(home)
        return r, left

    def test_every_profile_dry_runs_and_writes_nothing(self):
        for profile in ("desktop", "laptop", "vm"):
            with self.subTest(profile=profile):
                r, left = self.go("--profile", profile)
                self.assertEqual(r.returncode, 0, r.stdout[-800:] + r.stderr[-800:])
                self.assertEqual(left, [], "a dry run wrote into HOME")

    def test_dark_bibata_cursor_is_installed_and_set(self):
        r, _ = self.go("--profile", "desktop")
        self.assertIn("bibata-cursor-theme-bin", r.stdout)
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        with open(os.path.join(root, "compositor", "zere", "defaults.lua"), encoding="utf-8") as fh:
            self.assertIn('cursor_theme = "Bibata-Modern-Classic"', fh.read())
        with open(os.path.join(root, "compositor", "zere", "env.lua"), encoding="utf-8") as fh:
            self.assertIn("XCURSOR_THEME", fh.read())

    def test_profile_specific_packages(self):
        out = {p: self.go("--profile", p)[0].stdout for p in ("desktop", "laptop", "vm")}
        self.assertIn("upower", out["laptop"])
        self.assertNotIn("upower", out["desktop"])
        self.assertIn("vulkan-virtio", out["vm"])
        self.assertNotIn("vulkan-virtio", out["desktop"])

    def test_option_sets(self):
        for args in (
            ("--no-apps",),
            ("--all-apps",),
            ("--blocks", "gaming,programming"),
            ("--no-greeter", "--no-splash"),
            ("--apps", "steam,tailscale,video-wallpaper"),
            ("--profile", "laptop", "--all-apps"),
        ):
            with self.subTest(args=args):
                r, left = self.go(*args)
                self.assertEqual(r.returncode, 0, r.stdout[-800:] + r.stderr[-800:])
                self.assertEqual(left, [])

    def test_snapshots_only_on_btrfs(self):
        btrfs = self.go(ZERE_ROOT_FS="btrfs")[0].stdout
        ext4 = self.go(ZERE_ROOT_FS="ext4")[0].stdout
        self.assertIn("btrfs-assistant", btrfs)
        self.assertIn("snapper -c root create-config", btrfs)
        self.assertNotIn("btrfs-assistant", ext4)
        self.assertNotIn("snapper", ext4)

    def test_firewall_is_set_up(self):
        out = self.go()[0].stdout
        self.assertIn("ufw default deny incoming", out)
        self.assertIn("ufw --force enable", out)
        self.assertIn("enable --now ufw.service", out)
        self.assertNotIn("allow in on tailscale0", out)
        self.assertIn("allow in on tailscale0", self.go("--apps", "tailscale")[0].stdout)

    def test_everything_installs_everything(self):
        # No separate flags: "everything" has Steam, Tailscale and the video wallpapers too.
        for args in (("--all-apps",), ("--blocks", "all")):
            with self.subTest(args=args):
                r = self.go(*args)[0]
                out = r.stdout + r.stderr
                for want in ("steam", "tailscale", "mpvpaper", "heroic", "docker"):
                    self.assertIn(want, out)
                self.assertIn("enable --now tailscaled.service", out)
        # a partial choice has none of them
        r = self.go("--blocks", "programming")[0]
        out = r.stdout + r.stderr
        for no in ("steam", "tailscale", "mpvpaper"):
            self.assertNotIn(no, out)

    def test_the_old_app_flags_are_gone(self):
        for flag in ("--with-steam", "--with-tailscale", "--with-video-wallpaper"):
            self.assertNotEqual(self.go(flag)[0].returncode, 0, flag)

    def test_removed_packages_are_not_installed(self):
        out = self.go("--all-apps")[0].stdout
        for gone in ("thefuck", "ollama", "rbw", "spotify-player", "libreoffice"):
            self.assertNotIn(gone, out)
        self.assertIn("lazydocker", out)

    def test_bad_profile_is_refused(self):
        r, _ = self.go("--profile", "toaster")
        self.assertNotEqual(r.returncode, 0)


if __name__ == "__main__":
    unittest.main()
