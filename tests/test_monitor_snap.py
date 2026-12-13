"""Settings > Monitors layout maths (shell/settings/monitorSnap.js), run with node."""
import json
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
JS = (ROOT / "shell" / "settings" / "monitorSnap.js").read_text().replace(".pragma library", "")


def js(expr):
    prog = JS + "\nconsole.log(JSON.stringify(" + expr + "));"
    r = subprocess.run(["node", "-e", prog], capture_output=True, text=True, timeout=30)
    assert r.returncode == 0, r.stderr
    return json.loads(r.stdout)


A = {"name": "A", "x": 0, "y": 0, "w": 1920, "h": 1080}
B = {"name": "B", "x": 1920, "y": 0, "w": 1280, "h": 720}


@unittest.skipUnless(shutil.which("node"), "node not installed")
class SnapTest(unittest.TestCase):
    def snap(self, rects, name, px, py, thr=24):
        return js(f"snap({json.dumps(rects)}, {json.dumps(name)}, {px}, {py}, {thr})")

    def test_dropped_far_right_sticks_to_the_right_edge(self):
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 4000, 60), {"x": 1920, "y": 60})

    def test_never_overlaps(self):
        r = self.snap([A, dict(B, x=5000)], "B", 500, 300)  # dropped on top of A
        rect = {"x": r["x"], "y": r["y"], "w": 1280, "h": 720}
        self.assertFalse(js(f"overlap({json.dumps(rect)}, {json.dumps(A)})"))

    def test_aligns_top_when_close(self):
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 1930, 12), {"x": 1920, "y": 0})

    def test_aligns_bottom_when_close(self):
        # B is 720 tall next to A (1080): bottoms line up at y = 360
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 1930, 370), {"x": 1920, "y": 360})

    def test_free_along_the_edge(self):
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 1930, 100), {"x": 1920, "y": 100})

    def test_above_and_below(self):
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 300, -900), {"x": 320, "y": -720})  # 320 = centered over A (within 24 px of 300)
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", 300, 1100), {"x": 320, "y": 1080})

    def test_left_side(self):
        self.assertEqual(self.snap([A, dict(B, x=5000)], "B", -1500, 40), {"x": -1280, "y": 40})

    def test_must_still_touch(self):
        # dropped far to the lower right: it still ends up touching A
        r = self.snap([A, dict(B, x=5000)], "B", 4000, 1100)
        touching = (r["x"] == 1920 and r["y"] < 1080) or (r["y"] == 1080 and r["x"] < 1920)
        self.assertTrue(touching, r)

    def test_three_monitors_avoid_the_third(self):
        c = {"name": "C", "x": 1920, "y": 0, "w": 1280, "h": 720}
        r = self.snap([A, c, {"name": "D", "x": 9000, "y": 0, "w": 800, "h": 600}], "D", 2000, 100)
        rect = {"x": r["x"], "y": r["y"], "w": 800, "h": 600}
        self.assertFalse(js(f"overlap({json.dumps(rect)}, {json.dumps(c)})"))
        self.assertFalse(js(f"overlap({json.dumps(rect)}, {json.dumps(A)})"))

    def test_single_monitor_stays(self):
        self.assertEqual(self.snap([A], "A", 300, 300), {"x": 0, "y": 0})

    def test_normalize(self):
        out = js(f"normalize({json.dumps([dict(A, x=-1280, y=40), dict(B, x=0, y=100)])})")
        self.assertEqual([(m["x"], m["y"]) for m in out], [(0, 0), (1280, 60)])

    def test_logical_size_and_rotation(self):
        self.assertEqual(js("logicalSize(3840, 2160, 1.5, 0)"), {"w": 2560, "h": 1440})
        self.assertEqual(js("logicalSize(1920, 1080, 1, 1)"), {"w": 1080, "h": 1920})

    def test_mode_table(self):
        t = js('modeTable(["1920x1080@60.00Hz", "2560x1440@143.97Hz", "2560x1440@59.95Hz", "1920x1080@120.00Hz"])')
        self.assertEqual(t["resolutions"], ["2560x1440", "1920x1080"])
        self.assertEqual(t["rates"]["2560x1440"], [144, 60])
        self.assertEqual(t["rates"]["1920x1080"], [120, 60])


if __name__ == "__main__":
    unittest.main()
