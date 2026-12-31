#!/usr/bin/env python3
"""Joins the per-platform folders to the shared game.

  platforms.py sync      copy each platform's UI profile, graphics profiles and touch layout into platform/*.json
  platforms.py check     fail if those copies are out of date
  platforms.py presets   write export_presets.cfg (ignored by git) from each Configuration folder
"""
import json, pathlib, sys

PROJECT = pathlib.Path(__file__).resolve().parents[1]
ROOT = PROJECT.parents[1]
PLATFORMS = {"mac": "Mac", "ipad": "iPad", "windows": "Windows", "android": "Android"}


def profile(folder):
    data = json.loads((ROOT / folder / "UI/profile.json").read_text())
    data["graphics"] = json.loads((ROOT / folder / "Configuration/graphics.json").read_text())
    data["graphics"].pop("about", None)
    touch = ROOT / folder / "Touch_Controls/layout.json"
    if touch.exists():
        data["touch"] = json.loads(touch.read_text())
    return json.dumps(data, indent=1) + "\n"


def presets():
    out, n = [], 0
    for folder in PLATFORMS.values():
        for f in sorted((ROOT / folder / "Configuration").glob("export_*.cfg")):
            out.append(f.read_text().replace("[preset]", f"[preset.{n}]").replace("[preset.options]", f"[preset.{n}.options]"))
            n += 1
    (PROJECT / "export_presets.cfg").write_text("\n".join(out))
    print(f"export_presets.cfg: {n} presets")


def main(what):
    if what == "presets":
        return presets()
    stale = []
    for key, folder in PLATFORMS.items():
        target = PROJECT / "platform" / f"{key}.json"
        text = profile(folder)
        if what == "sync":
            target.parent.mkdir(exist_ok=True)
            target.write_text(text)
        elif not target.exists() or target.read_text() != text:
            stale.append(target.name)
    if stale:
        sys.exit("Out of date, run platforms.py sync: " + ", ".join(stale))
    print("platform profiles", "written" if what == "sync" else "up to date")


if len(sys.argv) != 2 or sys.argv[1] not in ("sync", "check", "presets"):
    sys.exit(__doc__)
main(sys.argv[1])
