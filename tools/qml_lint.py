#!/usr/bin/env python3
"""Zere QML checks that need no Quickshell (qmllint does the rest when it is installed).

Catches the mistakes that have actually broken the shell:
  - a property called on<Capital>... (clashes with the signal handler of the property without "on")
  - Component.onCompleted on the ShellRoot (not allowed there)
  - Behavior inside a singleton file
  - Behavior on a readonly property (an animation cannot write to it: the whole file fails to load)
  - a type that does not exist (typo, missing file, "X is not a type")
  - an import "dir" that does not exist, unbalanced braces
Usage: tools/qml_lint.py [shell dir]   (exit code 1 when something is found)
"""
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shell")
ROOT = os.path.normpath(ROOT)

# Types provided by Qt and Quickshell that Zere uses. A new one that is real goes here.
BUILTIN = set("""
Item Rectangle Text Image Row Column Grid Flow Repeater ListView GridView PathView Flickable MouseArea HoverHandler
TapHandler DragHandler WheelHandler TextInput TextEdit Timer Loader Behavior NumberAnimation PropertyAnimation
ColorAnimation SequentialAnimation ParallelAnimation PauseAnimation Transition State Gradient GradientStop
Connections Component QtObject Binding Item Scale Rotation Translate FocusScope Shortcut Keys Layout RowLayout
ColumnLayout GridLayout Canvas Shape ShapePath PathLine PathArc PathQuad PathCubic Path AnimatedImage
ScrollBar ScrollView FontMetrics TextMetrics Instantiator Window Screen SystemPalette Qt Math Date Process
StdioCollector SplitParser FileView FileViewAdapter JsonAdapter JsonObject IpcHandler PanelWindow FloatingWindow
PopupWindow LazyLoader ShellRoot Variants Scope SystemClock QsWindow Quickshell WlrLayershell ScreencopyView
ColorQuantizer MprisController DesktopEntries DesktopEntry NotificationServer Notification SystemTray
SystemTrayItem Pipewire PwObjectTracker PwNodeLinkTracker Hyprland HyprlandWindow HyprlandFocusGrab
GlobalShortcut IdleInhibitor IdleMonitor SocketServer Socket DataStream Region Clipboard
ElapsedTimer OpacityMask MultiEffect ShaderEffect ShaderEffectSource GraphicalEffects DropShadow GaussianBlur
LevelAdjust Colorize BrightnessContrast Blend InnerShadow RectangularGlow
Matrix4x4 Palette TextArea Control Button Label ToolTip Popup Menu MenuItem ComboBox Switch CheckBox Slider
IconImage ClippingRectangle SpringAnimation Singleton WlSessionLock WlSessionLockSurface PamContext FolderListModel PathAttribute
PathCurve PathLine PathMove PathSvg PathPolyline PathMultiline PathAngleArc PathText
""".split())

problems = []


def strip(src):
    """Blank out comments, strings and regex literals (keeping line breaks) so that braces and
    names inside them do not count."""
    out = []
    i, n = 0, len(src)
    prev = ""   # last significant character, to tell a regex from a division
    while i < n:
        c = src[i]
        nxt = src[i + 1] if i + 1 < n else ""
        if c == "/" and nxt == "/":
            while i < n and src[i] != "\n":
                i += 1
        elif c == "/" and nxt == "*":
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * src.count("\n", i, j))
            i = j
        elif c in "\"'`":
            q, j = c, i + 1
            while j < n and src[j] != q:
                j += 2 if src[j] == "\\" else 1
            out.append('""' + "\n" * src.count("\n", i, j))
            i, prev = j + 1, '"'
        elif c == "/" and prev in "(,=:!&|?{;[+-*%<>" or (c == "/" and prev == ""):
            j, in_class = i + 1, False
            while j < n and (src[j] != "/" or in_class) and src[j] != "\n":
                if src[j] == "\\":
                    j += 1
                elif src[j] == "[":
                    in_class = True
                elif src[j] == "]":
                    in_class = False
                j += 1
            out.append("0")
            i, prev = j + 1, "0"
        else:
            out.append(c)
            if not c.isspace():
                prev = c
            i += 1
    return "".join(out)


def err(path, line, msg):
    problems.append("%s:%d: %s" % (os.path.relpath(path, ROOT), line, msg))


files = []
for d, _, fs in os.walk(ROOT):
    for f in fs:
        if f.endswith(".qml"):
            files.append(os.path.join(d, f))

local_types = {os.path.basename(f)[:-4] for f in files}
for f in files:
    src = open(f).read()
    local_types |= set(re.findall(r"^\s*component\s+([A-Z]\w*)\s*:", src, re.M))
    local_types |= set(re.findall(r"^\s*(?:readonly\s+)?property\s+\w+\s+([A-Z]\w*)\b", src, re.M))

for f in sorted(files):
    src = open(f).read()
    lines = src.split("\n")
    is_singleton = "pragma Singleton" in src
    is_root_file = os.path.basename(f) == "shell.qml" and os.path.dirname(f) == ROOT
    clean = strip(src)
    if clean.count("{") != clean.count("}"):
        err(f, 1, "unbalanced braces (%d '{' vs %d '}')" % (clean.count("{"), clean.count("}")))
    cl = clean.split("\n")
    readonly_props = set(re.findall(r"readonly\s+property\s+\w+\s+(\w+)", clean))
    for n, line in enumerate(cl, 1):
        m = re.match(r"\s*Behavior\s+on\s+(\w+)", line)
        if m and m.group(1) in readonly_props:
            err(f, n, "Behavior on readonly property '%s': make it a normal property" % m.group(1))
    for n, line in enumerate(cl, 1):
        m = re.match(r"\s*(?:readonly\s+|required\s+)?property\s+\w+\s+(on[A-Z]\w*)", line)
        if m:
            err(f, n, "property '%s' clashes with a signal handler: rename it" % m.group(1))
        if is_singleton and re.match(r"\s*Behavior\b", line):
            err(f, n, "Behavior inside a singleton does not work")
        if is_root_file and "Component.onCompleted" in line and not line.strip().startswith("//"):
            err(f, n, "Component.onCompleted on the ShellRoot is not allowed")
        m = re.match(r"\s*(?:[a-z]\w*\s*:\s*)?([A-Z]\w*(?:\.[A-Z]\w*)?)\s*\{", line)
        if m and "." not in m.group(1) and m.group(1) not in BUILTIN and m.group(1) not in local_types:
            err(f, n, "unknown type '%s' (typo, missing file or missing from BUILTIN in tools/qml_lint.py)" % m.group(1))
    for n, line in enumerate(lines, 1):
        # A double quote inside a double-quoted message ends the string early and the whole shell fails to load
        # ("Expected token `)'"): console.*(...) and dbg(...) messages must not contain a bare ".
        if re.search(r'(?:console\.\w+|\bdbg)\(\s*"(?:[^"\\]|\\.)*"\s*[A-Za-z_]', line):
            err(f, n, "unescaped double quote inside a double-quoted log message")
    for n, line in enumerate(lines, 1):
        m = re.match(r'\s*import\s+"([^"]+)"', line)
        if m and not os.path.exists(os.path.normpath(os.path.join(os.path.dirname(f), m.group(1)))):
            err(f, n, "import \"%s\" does not exist" % m.group(1))

for p in problems:
    print(p)
print("qml_lint: %d file(s), %d problem(s)" % (len(files), len(problems)))
sys.exit(1 if problems else 0)
