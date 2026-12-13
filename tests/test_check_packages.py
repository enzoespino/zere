"""tools/check_packages.py: the logic, with fake lookups (the real check needs network and pacman: CI does it)."""

import importlib.util
import os
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("check_packages", os.path.join(ROOT, "tools", "check_packages.py"))
cp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cp)


class CheckPackages(unittest.TestCase):
    def test_collects_every_list(self):
        pk = cp.collect()
        self.assertEqual(pk["hyprland"][0], "pacman")
        self.assertEqual(pk["fastfetch"][1], "packages-cli.txt")
        self.assertEqual(pk["visual-studio-code-bin"][0], "aur")
        self.assertIn("mpvpaper", pk)
        self.assertGreater(len(pk), 80)

    def test_every_package_has_a_known_source(self):
        for name, (source, where) in cp.collect().items():
            self.assertIn(source, ("pacman", "aur"), name + " in " + where)

    def test_missing_everywhere_is_an_error(self):
        pk = {"ultimaker-cura": ("pacman", "apps.txt (cura)")}
        errors, warnings = cp.check(pk, lambda n: False, lambda n: False)
        self.assertEqual(len(errors), 1)
        self.assertIn("ultimaker-cura", errors[0])

    def test_aur_only_but_listed_as_official_is_a_warning(self):
        pk = {"foo": ("pacman", "packages.txt")}
        errors, warnings = cp.check(pk, lambda n: False, lambda n: True)
        self.assertEqual((len(errors), len(warnings)), (0, 1))

    def test_repo_package_is_fine_and_the_aur_is_not_asked(self):
        asked = []
        pk = {"git": ("pacman", "packages.txt")}
        errors, warnings = cp.check(pk, lambda n: True, lambda n: asked.append(n) or False)
        self.assertEqual((errors, warnings, asked), ([], [], []))

    def test_cachyos_only_names_are_skipped(self):
        pk = {"cachyos-thing": ("pacman", "packages.txt")}
        errors, warnings = cp.check(pk, lambda n: False, lambda n: False, {"cachyos-thing"})
        self.assertEqual((errors, warnings), ([], []))

    def test_without_pacman_only_the_aur_decides(self):
        pk = {"a": ("aur", "apps.txt (x)"), "b": ("aur", "apps.txt (y)")}
        errors, warnings = cp.check(pk, lambda n: None, lambda n: n == "a")
        self.assertEqual(len(errors), 1)
        self.assertIn("b", errors[0])


if __name__ == "__main__":
    unittest.main()
