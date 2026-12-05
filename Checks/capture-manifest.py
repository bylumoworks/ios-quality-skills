"""Copies exported XCTAttachment PNGs to <recipe>-<variant>-<appearance>-<size>.png and writes manifest.json.

Usage (called by capture.sh):
  capture-manifest.py <out-dir> <udid> <devices.json> <xcode-version.txt> <app.swift> <export-dir>...
"""
import json
import re
import shutil
import sys
from pathlib import Path

out_dir, udid, devices_json, xcode_txt, app_swift = sys.argv[1:6]
out_dir, export_dirs = Path(out_dir), [Path(p) for p in sys.argv[6:]]

# The view that renders each recipe's demo in lab/App/LumoLabApp.swift.
VIEWS = {"adaptive": "AdaptiveDemo", "localization": "LocalizationDemo", "navigation": "SelectionLab"}

# What Broken shows wrong vs Repaired, per recipe and text size, as checked by looking at the captures.
# (Light and dark show the same difference.)
FINDINGS = {
    ("adaptive", "default"): "Broken truncates the title to one line ('Meeting follow-up and accessi…') beside Details; "
                             "Repaired shows the full title with Details below it.",
    ("adaptive", "ax5"): "At system AX XXXL, Broken squeezes the title and button into one fixed 38 pt row: "
                         "'Meeti…' and a truncated 'Det…' button. Repaired wraps the full title over four lines "
                         "and shows the whole Details button below it. The in-app preview toggle is off in both.",
    ("localization", "default"): "Preview Arabic is on in both. Broken still shows the English heading, en_US currency "
                                 "and English note, laid out left to right. Repaired shows the Arabic catalog heading, "
                                 "ar_SA currency with Arabic-Indic digits and a mirrored right-to-left card (arrow "
                                 "points left).",
    ("localization", "ax5"): "Same at AX XXXL: Broken stays English and left-to-right despite Preview Arabic; Repaired "
                             "shows wrapped Arabic text, ar_SA currency and a right-to-left layout.",
    ("navigation", "default"): "After selecting River route, opening Inspect route and tapping Cancel, Broken is back "
                               "on the Routes list with nothing selected. Repaired stays on the River route detail.",
    ("navigation", "ax5"): "Same at AX XXXL: Broken drops back to the Routes list after Cancel; Repaired keeps the "
                           "River route detail on screen.",
}
OVERRIDES = {}  # name -> finding, for individual captures that do not show the difference.

NAME = re.compile(r"^(adaptive|localization|navigation)-(broken|repaired)-(light|dark)-(default|ax5)\.png$")

source_lines = Path(app_swift).read_text().splitlines()
def source_of(recipe):
    pattern = re.compile(r"^struct %s\b" % VIEWS[recipe])
    line = next(i for i, text in enumerate(source_lines, 1) if pattern.match(text))
    return "lab/App/LumoLabApp.swift:%d" % line

device = os_name = "unknown"
for runtime, devices in json.load(open(devices_json))["devices"].items():
    for d in devices:
        if d["udid"] == udid:
            device = d["name"] + " (" + d.get("deviceTypeIdentifier", "").rsplit(".", 1)[-1] + ")"
            os_name = runtime.rsplit(".", 1)[-1].replace("iOS-", "iOS ").replace("-", ".")
            build = next((r.get("buildversion") for r in json.load(open(devices_json)).get("runtimes", [])
                          if r.get("identifier") == runtime), None)
            if build:
                os_name += " (" + build + ")"
xcode = " ".join(Path(xcode_txt).read_text().split())

entries = {}
for export_dir, test in ((d, t) for d in export_dirs for t in json.load(open(d / "manifest.json"))):
    for att in test.get("attachments", []):
        name = att.get("suggestedHumanReadableName", "")
        # suggestedHumanReadableName is "<attachment name>_<index>_<UUID>.png"; recover the given name.
        base = re.sub(r"_\d+_[0-9A-Fa-f-]{36}(\.png)$", r"\1", name)
        m = NAME.match(base)
        if not m:
            continue
        if base in entries:
            sys.exit("Duplicate capture: " + base)
        shutil.copyfile(export_dir / att["exportedFileName"], out_dir / base)
        recipe, variant, appearance, size = m.groups()
        entries[base] = {
            "recipe": recipe, "variant": variant, "appearance": appearance,
            "textSize": "accessibility XXXL" if size == "ax5" else "default (Large)",
            "device": device, "os": os_name, "xcode": xcode, "source": source_of(recipe),
            "finding": OVERRIDES.get(base, FINDINGS[(recipe, size)]),
        }

expected = 3 * 2 * 2 * 2
if len(entries) != expected:
    sys.exit("Expected %d captures, exported %d: %s" % (expected, len(entries), sorted(entries)))
with open(out_dir / "manifest.json", "w") as f:
    json.dump(dict(sorted(entries.items())), f, indent=2, ensure_ascii=False)
    f.write("\n")
print("Captured %d PNGs -> %s" % (len(entries), out_dir))
