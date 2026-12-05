"""Compares two capture.sh output directories PNG by PNG.

Usage: python3 -I Checks/capture-compare.py <run-a-dir> <run-b-dir>

Byte-identical files are reported as such. For files that differ, both are decoded to BMP with `sips` (macOS) and
compared pixel by pixel, reporting the number of differing pixels and their bounding box, so a moving clock or a
half-faded scroll indicator can be told apart from a layout change. Exits 1 if any file is missing or differs in pixels.
"""
import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path


def pixels(png, tmp):
    bmp = Path(tmp) / (png.stem + "-" + png.parent.name + ".bmp")
    subprocess.run(["sips", "-s", "format", "bmp", str(png), "--out", str(bmp)], check=True, capture_output=True)
    data = bmp.read_bytes()
    offset = int.from_bytes(data[10:14], "little")
    width = int.from_bytes(data[18:22], "little", signed=True)
    height = int.from_bytes(data[22:26], "little", signed=True)
    bpp = int.from_bytes(data[28:30], "little")
    return width, abs(height), bpp // 8, data[offset:]


def diff(a, b, tmp):
    wa, ha, pa, da = pixels(a, tmp)
    wb, hb, pb, db = pixels(b, tmp)
    if (wa, ha, pa) != (wb, hb, pb):
        return "size %dx%d vs %dx%d" % (wa, ha, wb, hb)
    row = (wa * pa + 3) // 4 * 4
    count, box = 0, None
    for y in range(ha):
        ra, rb = da[y * row:(y + 1) * row], db[y * row:(y + 1) * row]
        if ra == rb:
            continue
        for x in range(wa):
            if ra[x * pa:(x + 1) * pa] != rb[x * pa:(x + 1) * pa]:
                count += 1
                # BMP rows may be stored bottom-up; report the y range in stored order (rows, not points).
                box = (x, y, x, y) if box is None else (min(box[0], x), min(box[1], y), max(box[2], x), max(box[3], y))
    if count == 0:
        return None
    return "%d px differ, stored rows %d-%d, columns %d-%d" % (count, box[1], box[3], box[0], box[2])


def main():
    a_dir, b_dir = (Path(p) for p in sys.argv[1:3])
    names = sorted({p.name for p in a_dir.glob("*.png")} | {p.name for p in b_dir.glob("*.png")})
    identical = pixel_equal = 0
    problems = []
    with tempfile.TemporaryDirectory() as tmp:
        for name in names:
            a, b = a_dir / name, b_dir / name
            if not (a.exists() and b.exists()):
                problems.append("%s: missing in %s" % (name, a_dir if not a.exists() else b_dir))
                continue
            if hashlib.sha256(a.read_bytes()).digest() == hashlib.sha256(b.read_bytes()).digest():
                identical += 1
                continue
            result = diff(a, b, tmp)
            if result is None:
                pixel_equal += 1
            else:
                problems.append("%s: %s" % (name, result))
    print("%d PNGs: %d byte-identical, %d pixel-identical (different bytes), %d differ"
          % (len(names), identical, pixel_equal, len(problems)))
    for line in problems:
        print("  " + line)
    sys.exit(1 if problems else 0)


main()
