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


def tiny_png(path, w=64, h=36):
    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + b"\x80\x40\xc0" * w for _ in range(h))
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


if __name__ == "__main__":
    unittest.main()
