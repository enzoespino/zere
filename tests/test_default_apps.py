"""install/default-apps.sh: swayimg config with the satty key, file associations only where none is set."""

import os
import stat
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "install", "default-apps.sh")


def read(path):
    with open(path) as f:
        return f.read()


def run(home, path_dir=None, dry=False):
    env = dict(os.environ, HOME=home, XDG_CONFIG_HOME=os.path.join(home, ".config"), DRY="1" if dry else "0")
    env.pop("XDG_DATA_HOME", None)
    if path_dir:
        env["PATH"] = path_dir + os.pathsep + env["PATH"]
    return subprocess.run(["bash", SCRIPT], env=env, capture_output=True, text=True, timeout=30)


class DefaultApps(unittest.TestCase):
    def test_swayimg_config_has_the_satty_key(self):
        with tempfile.TemporaryDirectory() as home:
            r = run(home)
            self.assertEqual(r.returncode, 0, r.stderr)
            text = read(os.path.join(home, ".config", "swayimg", "config"))
        self.assertIn("[keys.viewer]", text)
        self.assertIn('e = exec satty --filename "%"', text)
        # Arrows browse the folder, and the folder is loaded when one image is opened.
        self.assertIn("Left = prev_file", text)
        self.assertIn("Right = next_file", text)
        self.assertIn("all = yes", text)

    def test_the_first_untouched_config_is_refreshed(self):
        v1 = (
            "# Zere · swayimg: only what differs from the defaults (everything else is swayimg's own).\n"
            "# Created by Zere once and never overwritten: edit freely.\n"
            '#   e   open the image in satty (quick annotations; satty saves or copies from there)\n'
            "\n[keys.viewer]\n"
            'e = exec satty --filename "%"\n'
        )
        with tempfile.TemporaryDirectory() as home:
            d = os.path.join(home, ".config", "swayimg")
            os.makedirs(d)
            with open(os.path.join(d, "config"), "w") as f:
                f.write(v1)
            run(home)
            self.assertIn("Right = next_file", read(os.path.join(d, "config")))
            with open(os.path.join(d, "config"), "w") as f:
                f.write(v1 + "# my change\n")
            run(home)
            self.assertTrue(read(os.path.join(d, "config")).endswith("# my change\n"))

    def test_existing_swayimg_config_is_left_alone(self):
        with tempfile.TemporaryDirectory() as home:
            d = os.path.join(home, ".config", "swayimg")
            os.makedirs(d)
            with open(os.path.join(d, "config"), "w") as f:
                f.write("# mine\n")
            run(home)
            self.assertEqual(read(os.path.join(d, "config")), "# mine\n")

    def test_dry_run_writes_nothing(self):
        with tempfile.TemporaryDirectory() as home:
            r = run(home, dry=True)
            self.assertIn("[dry-run]", r.stdout)
            self.assertFalse(os.path.exists(os.path.join(home, ".config", "swayimg")))

    def test_associations_only_where_none_is_chosen(self):
        # The user chose a default for image/jpeg (mimeapps.list). image/png has none, but xdg-mime still
        # answers cura.desktop for it (Cura lists the type): that must not stop swayimg from being set.
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as bindir:
            log = os.path.join(home, "mime.log")
            fake = os.path.join(bindir, "xdg-mime")
            with open(fake, "w") as f:
                f.write(
                    "#!/bin/sh\n"
                    'if [ "$1" = query ]; then case "$3" in image/png) echo cura.desktop;; image/jpeg) echo gwenview.desktop;; esac; exit 0; fi\n'
                    'echo "$@" >> "%s"\n' % log
                )
            os.chmod(fake, os.stat(fake).st_mode | stat.S_IEXEC)
            cfg = os.path.join(home, ".config")
            os.makedirs(cfg)
            with open(os.path.join(cfg, "mimeapps.list"), "w") as f:
                f.write("[Added Associations]\nimage/png=cura.desktop;\n\n[Default Applications]\nimage/jpeg=gwenview.desktop\n")
            apps = os.path.join(home, ".local", "share", "applications")
            os.makedirs(apps)
            for d in ("swayimg.desktop", "org.kde.haruna.desktop", "org.kde.dolphin.desktop"):
                with open(os.path.join(apps, d), "w"):
                    pass
            run(home, bindir)
            lines = read(log).splitlines()
        self.assertIn("default swayimg.desktop image/png", lines)
        self.assertNotIn("default swayimg.desktop image/jpeg", lines)
        self.assertIn("default org.kde.haruna.desktop video/mp4", lines)
        self.assertIn("default org.kde.dolphin.desktop inode/directory", lines)

    def test_base_packages_and_no_duplicates(self):
        def names(path):
            return [ln.strip() for ln in read(os.path.join(ROOT, path)).splitlines() if ln.strip() and not ln.startswith("#")]

        base = names("install/packages.txt")
        for p in ("swayimg", "satty", "haruna", "vlc", "dolphin", "xdg-utils"):
            self.assertIn(p, base)
        self.assertIn("yazi", names("install/packages-cli.txt"))
        apps = read(os.path.join(ROOT, "install", "apps.txt"))
        self.assertNotIn("\nvlc|", apps)
        self.assertNotIn("\nswayimg|", apps)


if __name__ == "__main__":
    unittest.main()
