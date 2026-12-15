#!/usr/bin/env python3
"""Write a pywal colors.json from the active Quickshell theme, then refresh Pywalfox."""
import json, os, re, shutil, subprocess, sys
from pathlib import Path

qml = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / ".config/quickshell/Theme.qml")
conf = Path(sys.argv[2] if len(sys.argv) > 2 else Path.home() / ".config/kitty/theme.conf")

tokens = dict(re.findall(r'property color (\w+):\s*"(#[0-9a-fA-F]{6})', qml.read_text()))
kitty = {}
for line in conf.read_text().splitlines():
    m = re.match(r'^\s*(\w+)\s+(#[0-9a-fA-F]{6})', line)
    if m:
        kitty[m.group(1)] = m.group(2)

bg = kitty.get("background") or tokens.get("surface", "#111111")
fg = kitty.get("foreground") or tokens.get("text", "#eeeeee")

colors = {}
for i in range(16):
    colors[f"color{i}"] = kitty.get(f"color{i}", fg if i > 7 else bg)
# make pywalfox accent-driven: color1 is often what it uses for highlights
if "accent" in tokens:
    colors["color1"] = tokens["accent"]

data = {
    "wallpaper": "",
    "alpha": "100",
    "special": {"background": bg, "foreground": fg, "cursor": kitty.get("cursor", fg)},
    "colors": colors,
}

out = Path.home() / ".cache/wal"
out.mkdir(parents=True, exist_ok=True)
(out / "colors.json").write_text(json.dumps(data, indent=2))

if shutil.which("pywalfox"):
    subprocess.run(["pywalfox", "update"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
