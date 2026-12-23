#!/usr/bin/env python3
"""Check the item tints in one inventory frame against the shared bucket layers.

The frame is one `--offscreen` e2e screenshot with the inventory open, and the
widget JSON is the same screen's `ctl ui` reply, whose slot bounds are in GUI
pixels. The vanilla water bucket is the alignment oracle: its icon is its own
texture, untinted, so the offset that makes it match is the one every slot
uses. Then, per bucket:

  * the fluid texels are the shared fluid layer times that fluid's tint,
  * the bucket texels are the shared bucket layer, identical for both,
  * the two icons differ (the tints differ), while their base does not.

The farmland item is checked against vanilla farmland, the same block model
without a tint source: every item pixel of ours is the vanilla one times
`0xFF40005E`.

Usage: item_tint_check.py SHOT UI --fluid-base PNG --bucket-base PNG
       --water-texture PNG --inferium TINT --prudentium TINT --farmland TINT
"""

import argparse
import json
import sys

from PIL import Image

MOD = "mysticalagradditions"
INFERIUM = f"{MOD}:molten_inferium_bucket"
PRUDENTIUM = f"{MOD}:molten_prudentium_bucket"
WATER = "minecraft:water_bucket"
FARMLAND_OURS = f"{MOD}:insanium_farmland"
FARMLAND_VANILLA = "minecraft:farmland"

# The renderer multiplies in float and stores 8-bit UNORM, so a channel may sit
# two units off the exact product.
TOLERANCE = 2
# The crossed products (shot_a * tint_b) carry both roundings.
RATIO_TOLERANCE = 4
# A pixel this close to the slot's fill colour is background, not item.
BACKGROUND_DELTA = 4
SIZE = 16


def channels(tint):
    """The tint's R, G and B, most significant byte first."""
    return [(tint >> 16) & 0xFF, (tint >> 8) & 0xFF, tint & 0xFF]


def multiply(color, tint):
    """The renderer's per-channel product, rounded."""
    return [round(c * t / 255) for c, t in zip(color, channels(tint))]


def slots(widgets):
    """The first slot bounds of every item the screen shows, by item id."""
    found = {}
    for widget in widgets:
        if widget.get("kind") != "slot":
            continue
        stack = widget.get("stack")
        if not stack:
            continue
        found.setdefault(stack["item"], widget["bounds"])
    return found


def icon(shot, bounds, scale, offset, x, y):
    """The frame pixel at texel (x, y) of a 16x16 icon drawn in `bounds`."""
    dx, dy = offset
    px = int(bounds[0] * scale) + x * scale + dx + scale // 2
    py = int(bounds[1] * scale) + y * scale + dy + scale // 2
    return shot.getpixel((px, py))[:3]


def opaque(texture):
    """The texels of a 16x16 texture that are drawn at all."""
    return [
        (x, y)
        for y in range(SIZE)
        for x in range(SIZE)
        if texture.getpixel((x, y))[3] == 255
    ]


def alignment(shot, bounds, scale, texture):
    """The icon offset that makes `texture` match the frame, searched around zero."""
    texels = opaque(texture)
    best = None
    for dy in range(-scale, scale + 1):
        for dx in range(-scale, scale + 1):
            hits = 0
            for x, y in texels:
                want = texture.getpixel((x, y))[:3]
                got = icon(shot, bounds, scale, (dx, dy), x, y)
                if all(abs(g - w) <= TOLERANCE for g, w in zip(got, want)):
                    hits += 1
            if best is None or hits > best[0]:
                best = (hits, (dx, dy))
    hits, offset = best
    return hits == len(texels), offset, hits, len(texels)


def background(texture):
    """The slot's fill colour: the most common colour of a 16x16 icon crop."""
    counts = {}
    for y in range(texture.height):
        for x in range(texture.width):
            pixel = texture.getpixel((x, y))
            counts[pixel] = counts.get(pixel, 0) + 1
    return max(counts, key=counts.get)


def crop_at(shot, bounds, scale):
    """The icon's square from the frame, in frame pixels."""
    x = int(bounds[0] * scale)
    y = int(bounds[1] * scale)
    return shot.crop((x, y, x + SIZE * scale, y + SIZE * scale))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("shot")
    parser.add_argument("ui")
    parser.add_argument("--fluid-base", required=True)
    parser.add_argument("--bucket-base", required=True)
    parser.add_argument("--water-texture", required=True)
    parser.add_argument("--inferium", required=True, type=lambda t: int(t, 0))
    parser.add_argument("--prudentium", required=True, type=lambda t: int(t, 0))
    parser.add_argument("--farmland", required=True, type=lambda t: int(t, 0))
    args = parser.parse_args()

    shot = Image.open(args.shot).convert("RGB")
    with open(args.ui) as handle:
        ui = json.load(handle)
    gui_w, gui_h = ui["gui_size"]
    # The GUI width is the framebuffer over the scale, and the game reports it
    # rounded (1280 / 3 = 426.67 -> 427), so the scale is the rounded ratio.
    scale = round(shot.width / gui_w)
    off_x = abs(shot.width / gui_w - scale)
    off_y = abs(shot.height / gui_h - scale)
    if scale < 1 or off_x > 0.02 or off_y > 0.02:
        print(f"FAIL: frame {shot.size} is not a whole scale of GUI {gui_w}x{gui_h}")
        return 1
    found = slots(ui["widgets"])
    wanted = [WATER, INFERIUM, PRUDENTIUM, FARMLAND_OURS, FARMLAND_VANILLA]
    missing = [item for item in wanted if item not in found]
    if missing:
        print(f"FAIL: the inventory shows no slot for {missing}: {sorted(found)}")
        return 1
    for item in wanted:
        bounds = found[item]
        print(f"slot {item} at {[round(v) for v in bounds[:2]]} (GUI px), scale {scale}")

    fluid = Image.open(args.fluid_base).convert("RGBA")
    base = Image.open(args.bucket_base).convert("RGBA")
    water = Image.open(args.water_texture).convert("RGBA")
    ok, offset, hits, total = alignment(shot, found[WATER], scale, water)
    if not ok:
        print(f"FAIL: the water bucket is not its own texture: {hits}/{total} texels")
        return 1
    print(f"water PASS: {hits}/{total} opaque texels of the vanilla texture, offset {offset}")

    base_texels = {(x, y) for y in range(SIZE) for x in range(SIZE)
                   if base.getpixel((x, y))[3] == 255}
    fluid_texels = {(x, y) for y in range(SIZE) for x in range(SIZE)
                    if base.getpixel((x, y))[3] != 255 and fluid.getpixel((x, y))[3] == 255}
    failures = 0
    icons = {}
    for item, tint in ((INFERIUM, args.inferium), (PRUDENTIUM, args.prudentium)):
        bounds = found[item]
        pixels = {}
        bad = []
        for y in range(SIZE):
            for x in range(SIZE):
                if (x, y) in base_texels:
                    want = base.getpixel((x, y))[:3]
                elif (x, y) in fluid_texels:
                    want = multiply(fluid.getpixel((x, y))[:3], tint)
                else:
                    continue
                got = icon(shot, bounds, scale, offset, x, y)
                pixels[(x, y)] = got
                if any(abs(g - w) > TOLERANCE for g, w in zip(got, want)):
                    bad.append((x, y, got, want))
        icons[item] = pixels
        if bad:
            x, y, got, want = bad[0]
            print(f"FAIL: {item}: {len(bad)}/{len(pixels)} texels off {tint:#010x}:"
                  f" ({x}, {y}) got {got}, want {want}")
            failures += 1
        else:
            print(f"{item.split(':')[1]} PASS: {len(pixels)} texels follow {tint:#010x}"
                  " over the shared layers")

    # The shared base: bucket texels equal between the two icons, fluid ones in ratio.
    shared = 0
    for (x, y), got in icons[INFERIUM].items():
        other = icons[PRUDENTIUM][(x, y)]
        if (x, y) in base_texels:
            if got != other:
                print(f"FAIL: the bucket texels differ at ({x}, {y}): {got} vs {other}")
                failures += 1
                break
            shared += 1
            continue
        # Each icon is the same base times its own tint: the implied base must agree.
        off = [
            abs(g * 255 / ti - o * 255 / tp)
            for g, o, ti, tp in
            zip(got, other, channels(args.inferium), channels(args.prudentium))
            if ti and tp
        ]
        if any(delta > RATIO_TOLERANCE for delta in off):
            print(f"FAIL: the fluid texels are not one base in two tints at ({x}, {y}):"
                  f" {got} vs {other}")
            failures += 1
            break
    if shared:
        print(f"shared base PASS: {shared} bucket texels identical, the fluid ones in ratio")

    differing = sum(1 for key, got in icons[INFERIUM].items() if got != icons[PRUDENTIUM][key])
    if differing:
        print(f"differential PASS: the two bucket icons differ in {differing} texel(s)")
    else:
        print("FAIL: the two bucket icons are identical: no tint reached them")
        failures += 1

    # The farmland item against vanilla farmland: one model, one tint source apart.
    ours = crop_at(shot, found[FARMLAND_OURS], scale)
    vanilla = crop_at(shot, found[FARMLAND_VANILLA], scale)
    # A block icon may cover its whole slot, so the slot's fill colour is read
    # from the flat water bucket's crop (its corners are transparent).
    fill = background(crop_at(shot, found[WATER], scale))
    checked = 0
    bad = []
    for y in range(vanilla.height):
        for x in range(vanilla.width):
            want = vanilla.getpixel((x, y))
            if max(abs(c - b) for c, b in zip(want, fill)) <= BACKGROUND_DELTA:
                continue
            got = ours.getpixel((x, y))
            checked += 1
            expected = multiply(want, args.farmland)
            if any(abs(g - e) > TOLERANCE for g, e in zip(got, expected)):
                bad.append((x, y, got, want, expected))
    if not checked:
        print("FAIL: the vanilla farmland icon has no item pixels to compare")
        failures += 1
    elif bad:
        x, y, got, want, expected = bad[0]
        print(f"FAIL: the farmland item: {len(bad)}/{checked} pixels off"
              f" {args.farmland:#010x}: ({x}, {y}) got {got}, vanilla {want}, want {expected}")
        failures += 1
    else:
        print(f"farmland PASS: {checked} item pixels are vanilla farmland times"
              f" {args.farmland:#010x}")

    if failures:
        print(f"FAIL: {failures} item tint check(s) failed")
        return 1
    print("PASS: the farmland item and the molten buckets are tinted by their sources")
    return 0


if __name__ == "__main__":
    sys.exit(main())
