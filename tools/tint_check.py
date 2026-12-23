#!/usr/bin/env python3
"""Check the infused farmland's block tint against vanilla farmland in one run.

Both frames come from one `--offscreen` e2e leg with the camera at one fixed
pose looking straight down at a single block: first the infused farmland, then
vanilla farmland at the same position. The two blocks share every texture,
model face and light, so the mesher's `light * tint / 255` (per channel) makes
each pixel satisfy

    tinted ~= vanilla * tint / 255

The check fails when the frames are identical (no tint registered), when a
channel does not follow the tint, or when the block is not in view.

Usage: tint_check.py TINTED.png VANILLA.png TINT
"""

import sys

from PIL import Image

# Half-size of the sampled square around the frame centre: at the e2e camera
# height the block face fills roughly 240 px around the centre.
BOX = 80
# The HUD's crosshair sits at the centre; it is drawn over the block and is not
# a plain texture pixel, so the middle square is skipped.
CROSSHAIR = 20
# The mesher floors `light * tint / 255` before the texture multiplies it and
# the frame stores 8-bit UNORM, so a pixel may sit two units off the ratio.
TOLERANCE = 2


def channels(tint):
    """The tint's R, G and B, most significant byte first."""
    return [(tint >> 16) & 0xFF, (tint >> 8) & 0xFF, tint & 0xFF]


def main():
    if len(sys.argv) != 4:
        print("usage: tint_check.py TINTED.png VANILLA.png TINT", file=sys.stderr)
        return 2
    tinted_path, vanilla_path, tint_text = sys.argv[1:]
    tint = int(tint_text, 0)
    tinted = Image.open(tinted_path).convert("RGB")
    vanilla = Image.open(vanilla_path).convert("RGB")
    if tinted.size != vanilla.size:
        print(f"FAIL: frame sizes differ: {tinted.size} vs {vanilla.size}")
        return 1
    width, height = tinted.size
    (cx, cy) = (width // 2, height // 2)
    want = channels(tint)
    differing = 0
    mismatched = []
    for y in range(cy - BOX, cy + BOX):
        for x in range(cx - BOX, cx + BOX):
            if abs(x - cx) <= CROSSHAIR and abs(y - cy) <= CROSSHAIR:
                continue
            base = vanilla.getpixel((x, y))
            got = tinted.getpixel((x, y))
            if got == base:
                continue
            differing += 1
            expected = [b * t / 255 for b, t in zip(base, want)]
            if any(abs(g - e) > TOLERANCE for g, e in zip(got, expected)):
                mismatched.append((x, y, base, got, expected))
    if differing == 0:
        print("FAIL: the block region is identical in both frames: no tint was applied")
        return 1
    if mismatched:
        x, y, base, got, expected = mismatched[0]
        print(
            f"FAIL: {len(mismatched)}/{differing} tinted pixels do not follow {tint:#08x}: "
            f"({x}, {y}) vanilla {base} -> {got}, expected {expected}"
        )
        return 1
    print(f"PASS: {differing} pixel(s) tinted by {tint:#08x} over the vanilla frame")
    return 0


if __name__ == "__main__":
    sys.exit(main())
