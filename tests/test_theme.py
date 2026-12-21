"""Tests for bin/zere-theme: color math, every material builds, text stays readable."""
import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# zere-theme computes its paths at import time: point them at a scratch folder first.
SCRATCH = tempfile.mkdtemp(prefix="zere-test-")
for var in ("XDG_STATE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
    os.environ[var] = os.path.join(SCRATCH, var.lower())
os.environ.pop("ZERE_STYLE", None)
os.environ.pop("ZERE_ACCENT", None)
os.environ.pop("ZERE_ACCENT_NONE", None)
os.environ.pop("ZERE_WALLPAPER", None)
os.environ["XDG_CACHE_HOME"] = os.path.join(SCRATCH, "cache")

_loader = importlib.machinery.SourceFileLoader("zere_theme", os.path.join(ROOT, "bin", "zere-theme"))
_spec = importlib.util.spec_from_loader("zere_theme", _loader)
zt = importlib.util.module_from_spec(_spec)
sys.modules["zere_theme"] = zt
_loader.exec_module(zt)


def luminance(hexcol):
    r, g, b = (zt._lin(c) for c in zt.hex_to_rgb(hexcol))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


class ColorMath(unittest.TestCase):
    def test_hex_roundtrip(self):
        for h in ("#000000", "#ffffff", "#7c6ff0", "#12ab9c"):
            self.assertEqual(zt.rgb_to_hex(*zt.hex_to_rgb(h)), h)

    def test_oklch_roundtrip(self):
        for h in ("#7c6ff0", "#e53935", "#43a047", "#808080"):
            L, C, hue = zt.srgb_to_oklch(h)
            back = zt.oklch_to_hex(L, C, hue)
            diff = max(abs(a - b) for a, b in zip(zt.hex_to_rgb(h), zt.hex_to_rgb(back)))
            self.assertLessEqual(diff, 2, (h, back))

    def test_valid_hex(self):
        self.assertTrue(zt.valid_hex("#aabbcc"))
        for bad in ("aabbcc", "#abc", "#gggggg", "", None, 12):
            self.assertFalse(zt.valid_hex(bad), bad)

    def test_gray_has_no_hue_strength(self):
        _L, C, _h = zt.srgb_to_oklch("#808080")
        self.assertLess(C, 0.01)


class Materials(unittest.TestCase):
    def build(self, style, **env):
        old = {k: os.environ.get(k) for k in env}
        os.environ["ZERE_STYLE"] = style
        os.environ.update(env)
        try:
            return zt.build()
        finally:
            os.environ.pop("ZERE_STYLE", None)
            for k, v in old.items():
                if v is None:
                    os.environ.pop(k, None)
                else:
                    os.environ[k] = v

    def test_every_style_builds_with_valid_colors(self):
        for style in zt.STYLES:
            t = self.build(style)
            self.assertEqual(t["style"], style)
            for key in ("s1", "s2", "hi", "acc", "accHi", "accEdge", "accInk"):
                self.assertTrue(zt.valid_hex(t[key]), (style, key, t[key]))

    def test_text_is_readable_on_surfaces(self):
        for style in zt.STYLES:
            t = self.build(style)
            self.assertGreaterEqual(contrast(t["hi"], t["s2"]), 7, style)
            self.assertGreaterEqual(contrast(t["mid"], t["s2"]), 4.5, style)

    def test_accent_ink_is_readable_on_accent(self):
        for style in zt.STYLES:
            t = self.build(style)
            self.assertGreaterEqual(contrast(t["accInk"], t["acc"]), 3, style)

    def test_manual_accent_changes_hue(self):
        a = self.build("glass", ZERE_ACCENT="#e53935")
        b = self.build("glass", ZERE_ACCENT="#1e88e5")
        self.assertNotEqual(a["acc"], b["acc"])

    def test_no_accent_is_gray(self):
        t = self.build("glass", ZERE_ACCENT_NONE="1")
        _L, C, _h = zt.srgb_to_oklch(t["acc"])
        self.assertLess(C, 0.02)

    def picture_with_accent(self, accent):
        """A fake wallpaper whose picker accent (the .acc file of zere-thumbs) is `accent`."""
        path = os.path.join(SCRATCH, "wall-%s.jpg" % accent.lstrip("#"))
        import hashlib
        d = os.path.join(os.environ["XDG_CACHE_HOME"], "zere", "thumbs")
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, hashlib.md5(path.encode()).hexdigest() + ".acc"), "w") as f:
            f.write(accent + "\n")
        return path

    def test_accent_follows_the_picker_color(self):
        # Same hue family as what the picker shows for that picture.
        blue = self.build("glass", ZERE_ACCENT="", ZERE_WALLPAPER=self.picture_with_accent("#3d8bff"))
        red = self.build("glass", ZERE_ACCENT="", ZERE_WALLPAPER=self.picture_with_accent("#ff4a3d"))
        self.assertNotEqual(blue["accEdge"], red["accEdge"])
        _L, _C, hb = zt.srgb_to_oklch(blue["accEdge"])
        _L, _C, hs = zt.srgb_to_oklch("#3d8bff")
        self.assertLess(min(abs(hb - hs), 360 - abs(hb - hs)), 8)

    def test_gray_picture_gets_a_white_accent_and_gray_folders(self):
        t = self.build("glass", ZERE_ACCENT="", ZERE_WALLPAPER=self.picture_with_accent("#e6e6ea"))
        self.assertEqual(t["k"], 0.0)
        for name in ("accEdge", "accInk"):
            _L, C, _h = zt.srgb_to_oklch(t[name])
            self.assertLess(C, 0.02)
        self.assertGreater(luminance(t["accEdge"]), 0.5)
        light = self.build("paperLight", ZERE_ACCENT="", ZERE_WALLPAPER=self.picture_with_accent("#e6e6ea"))
        self.assertLess(luminance(light["accEdge"]), 0.3)

    def test_manual_accent_wins_over_the_picture(self):
        t = self.build("glass", ZERE_ACCENT="#e53935", ZERE_WALLPAPER=self.picture_with_accent("#e6e6ea"))
        self.assertGreater(t["k"], 0.0)

    def test_picture_without_thumbnail_accent_falls_back(self):
        t = self.build("glass", ZERE_ACCENT="", ZERE_WALLPAPER=os.path.join(SCRATCH, "none.jpg"))
        self.assertIn("accEdge", t)

    def test_light_and_dark_modes(self):
        self.assertEqual(self.build("frostedDeep")["mode"], "dark")
        self.assertEqual(self.build("paperLight")["mode"], "light")


class Svg(unittest.TestCase):
    def test_darken_keeps_neutrals_and_darkens_colors(self):
        d = tempfile.mkdtemp(dir=SCRATCH)
        src, dst = os.path.join(d, "a.svg"), os.path.join(d, "b.svg")
        with open(src, "w") as f:
            f.write('<svg><path fill="#66bb6a"/><path fill="#ffffff"/></svg>')
        self.assertTrue(zt.darken_svg(src, dst))
        with open(dst) as f:
            out = f.read()
        self.assertIn("#ffffff", out)
        self.assertNotIn("#66bb6a", out)
        new = [c for c in __import__("re").findall(r"#[0-9a-f]{6}", out) if c != "#ffffff"][0]
        self.assertLess(luminance(new), luminance("#66bb6a"))

    def test_missing_source(self):
        self.assertFalse(zt.darken_svg("/nonexistent.svg", os.path.join(SCRATCH, "x.svg")))


if __name__ == "__main__":
    unittest.main()
