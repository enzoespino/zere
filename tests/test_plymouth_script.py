"""The boot splash script (Plymouth script language) cannot be run here, so check the mistake that broke it once.

In Plymouth script an assignment inside a function to a name that is not already global creates a LOCAL, lost when
the function returns. Lists filled from a function (`name[i] = ...`) and counters (`name++`) must therefore be
declared at the top level first. The splash stayed empty (black) in 0.34 because `frames` was not.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "branding", "plymouth", "zere-k-ripples", "zere.script")


def split_levels(text):
    """Return (top_level_text, function_bodies_text) by brace depth; comments and strings are removed."""
    text = re.sub(r"#[^\n]*", "", text)
    text = re.sub(r'"[^"\n]*"', '""', text)
    top, inner, depth = [], [], 0
    for ch in text:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        (top if depth == 0 else inner).append(ch)
    return "".join(top), "".join(inner)


class PlymouthScript(unittest.TestCase):
    def test_globals_filled_in_functions_are_declared(self):
        top, inner = split_levels(open(SCRIPT).read())
        declared = set(re.findall(r"(?m)^\s*(\w+)\s*=", top))
        local_vars = set(re.findall(r"\b(\w+)\s*=(?!=)", inner))  # plain `i = 0` inside functions: loop variables
        used = set(re.findall(r"\b(\w+)\s*\[[^\]]*\]\s*=", inner))
        used |= {n for n in re.findall(r"\b(\w+)\s*(?:\+\+|--)", inner) if n not in local_vars}
        missing = sorted(used - declared)
        self.assertEqual(missing, [], "assigned inside a function but not declared at the top level: %s" % missing)

    def test_frame_counts_match_files(self):
        text = open(SCRIPT).read()
        intro = int(re.search(r"INTRO\s*=\s*(\d+)", text).group(1))
        loop = int(re.search(r"LOOP\s*=\s*(\d+)", text).group(1))
        folder = os.path.dirname(SCRIPT)
        self.assertEqual(len([f for f in os.listdir(folder) if f.startswith("intro-")]), intro)
        self.assertEqual(len([f for f in os.listdir(folder) if f.startswith("loop-")]), loop)


if __name__ == "__main__":
    unittest.main()
