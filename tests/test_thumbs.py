"""bin/zere-thumbs: one cached 480x270 thumbnail per picture, named by the md5 of its path (the picker computes the same
name with Qt.md5), untouched on a second run, and removed when the picture is gone."""
import hashlib
import os
import shutil
import struct
import subprocess
import tempfile
import unittest
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = os.path.join(ROOT, "bin", "zere-thumbs")


def tiny_png(path, w=64, h=36, rgb=(0x80, 0x40, 0xC0)):
    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + bytes(rgb) * w for _ in range(h))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


@unittest.skipUnless(shutil.which("magick") or shutil.which("convert"), "ImageMagick not installed")
class Thumbs(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="zere-thumbs-")
        self.dir = os.path.join(self.tmp, "walls")
        os.mkdir(self.dir)
        self.cache = os.path.join(self.tmp, "cache")
        self.env = dict(os.environ, ZERE_WALLPAPER_DIR=self.dir, XDG_CACHE_HOME=self.cache)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self):
        out = subprocess.run(["bash", TOOL], env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(out.returncode, 0, out.stderr)

    def thumb(self, name):
        h = hashlib.md5(os.path.join(self.dir, name).encode()).hexdigest()
        return os.path.join(self.cache, "zere", "thumbs", h + ".jpg")

    def test_make_keep_prune(self):
        pic = os.path.join(self.dir, "a b.png")  # a space in the name on purpose
        tiny_png(pic)
        self.run_tool()
        t = self.thumb("a b.png")
        self.assertTrue(os.path.isfile(t))
        first = os.path.getmtime(t)
        os.utime(t, (first + 100, first + 100))  # newer than the picture
        self.run_tool()
        self.assertEqual(os.path.getmtime(t), first + 100, "a second run must not redo a fresh thumbnail")
        os.remove(pic)
        self.run_tool()
        self.assertFalse(os.path.exists(t), "the thumbnail of a deleted picture is removed")

    def accents(self):
        with open(os.path.join(self.cache, "zere", "thumbs", "accents.tsv")) as f:
            return dict(line.rstrip("\n").split("\t") for line in f if line.strip())

    def test_accent_colors(self):
        tiny_png(os.path.join(self.dir, "red.png"), rgb=(0xC0, 0x20, 0x20))
        tiny_png(os.path.join(self.dir, "gray.png"), rgb=(0x60, 0x60, 0x60))
        self.run_tool()
        acc = self.accents()
        def h(n):
            return hashlib.md5(os.path.join(self.dir, n).encode()).hexdigest()
        red, gray = acc[h("red.png")], acc[h("gray.png")]
        r, g, b = (int(red[i:i + 2], 16) for i in (1, 3, 5))
        self.assertTrue(r > 200 and g < 150 and b < 150, "a red picture gets a bright red accent: " + red)
        self.assertEqual(gray, "#e6e6ea", "a gray picture gets the soft neutral")
        os.remove(os.path.join(self.dir, "red.png"))
        self.run_tool()
        self.assertNotIn(h("red.png"), self.accents(), "the accent of a deleted picture is dropped")


if __name__ == "__main__":
    unittest.main()
