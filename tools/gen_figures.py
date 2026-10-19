#!/usr/bin/env python3
"""Generates the mod's figure frames (design D10): people and zombies as the game's own models in black and white with
an outline, seen from the game's isometric camera in eight directions, packed into one texture
(media/ui/TotalBlindness_Figures.png) with their places in client/TotalBlindness/FigureFrames.lua.

Every frame is rendered by tools/render_figure.py from the installed game's files: the body model, vanilla animations
and clothes (people: a checked shirt, jeans, shoes, short hair, a white outline with a dark gap; zombies: a zombie's
skin, a white T-shirt, jeans, shoes, a red outline). Echolocation shows shapes, not clothes, so every person and
every zombie wears the same. Frames are at zoom 1 with 2x tiles (192 px a level); the mod scales them with the zoom.

Usage (a few minutes; needs the game installed):
    python3 tools/gen_figures.py
"""
import math
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_figure  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(ROOT, "Contents", "mods", "TotalBlindness", "42", "media")
ATLAS = os.path.join(MOD, "ui", "TotalBlindness_Figures.png")
FRAMES_LUA = os.path.join(MOD, "lua", "client", "TotalBlindness", "FigureFrames.lua")
TEXTURE_PATH = "media/ui/TotalBlindness_Figures.png"

# Facing directions, 1..8: east, south-east, south, ... going clockwise on the map (y points south), as the Lua side
# picks them from a character's facing vector (FigureSprites.direction).
DIRECTIONS = [(math.cos(k * math.pi / 4), math.sin(k * math.pi / 4)) for k in range(8)]

PERSON = dict(skin_name="MaleBody01",
              overlays=("Shirt_Tshirt_Textures/Shirt_LumberjackBlue", "Shoes_Socks_Textres/BlackShoes"),
              trousers="Denim", hair=("CrewCut", 0.3), outline=(1, 1, 1), gap=1)
ZOMBIE = dict(skin_name="MaleBody01a",
              overlays=("Shirt_Tshirt_Textures/TShirt_White", "Shoes_Socks_Textres/BlackShoes"),
              trousers="Denim", hair=("CrewCut", 0.5), outline=(1, 0.5, 0.44))

# set -> pose -> (animation, phases): one frame per phase and direction.
POSES = {
    "person": {
        "stand": ("Bob/Bob_Idle", [0.0]),
        "walk": ("Bob/Bob_Walk", [k / 8 for k in range(8)]),
        "run": ("Bob/Bob_Run", [k / 8 for k in range(8)]),
        "sit": ("Bob/Bob_SatChair", [0.0]),
        "sitground": ("Bob/Bob_SitGround_Idle", [0.0]),
    },
    "zombie": {
        "stand": ("Zombie/Zombie_Idle", [0.0]),
        "walk": ("Zombie/Zombie_Walk", [0.15, 0.65]),
        "attack": ("Zombie/Zombie_Idle_Lunge", [0.45]),
        "crawl": ("Zombie/Zombie_Crawl", [0.2]),
    },
}
LOOKS = {"person": PERSON, "zombie": ZOMBIE}
CANVAS = (260, 260)   # every frame is rendered here, the feet at (130, 221), then cropped
ATLAS_WIDTH = 2048
PAD = 1


def crop(w, h, rgba):
    xs = [x for y in range(h) for x in range(w) if rgba[(y * w + x) * 4 + 3]]
    ys = [y for y in range(h) for x in range(w) if rgba[(y * w + x) * 4 + 3]]
    if not xs:
        return 0, 0, 1, 1
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def main():
    frames = []  # (set, pose, direction, index, w, h, rgba, anchor_x, anchor_y)
    tmp = tempfile.mkdtemp(prefix="tb_figures_")
    total = sum(len(phases) for poses in POSES.values() for _, phases in poses.values()) * len(DIRECTIONS)
    done = 0
    for set_name, poses in POSES.items():
        for pose, (anim, phases) in poses.items():
            for d, facing in enumerate(DIRECTIONS, start=1):
                for k, phase in enumerate(phases, start=1):
                    out = os.path.join(tmp, f"{set_name}_{pose}_{d}_{k}.png")
                    render_figure.render(out, anim, phase, facing, size=CANVAS, **LOOKS[set_name])
                    w, h, rgba = render_figure.read_png(out)
                    x0, y0, x1, y1 = crop(w, h, rgba)
                    cw, ch = x1 - x0, y1 - y0
                    cut = bytearray(cw * ch * 4)
                    for y in range(ch):
                        cut[y * cw * 4:(y + 1) * cw * 4] = rgba[((y0 + y) * w + x0) * 4:((y0 + y) * w + x1) * 4]
                    anchor_x, anchor_y = w / 2 - x0, h * 0.85 - y0
                    frames.append((set_name, pose, d, k, cw, ch, cut, anchor_x, anchor_y))
                    done += 1
                    print(f"{done}/{total} {set_name} {pose} dir {d} frame {k}", flush=True)
    # Shelf packing, tallest first.
    order = sorted(range(len(frames)), key=lambda i: -frames[i][5])
    places = [None] * len(frames)
    x = y = shelf = 0
    for i in order:
        w, h = frames[i][4], frames[i][5]
        if x + w + PAD > ATLAS_WIDTH:
            x, y, shelf = 0, y + shelf + PAD, 0
        places[i] = (x, y)
        x += w + PAD
        shelf = max(shelf, h)
    used = y + shelf
    height = 1
    while height < used:
        height *= 2
    if height > 4096:
        raise SystemExit(f"the frames need {used} px of height: more than one texture")
    atlas = bytearray(ATLAS_WIDTH * height * 4)
    for i, f in enumerate(frames):
        fx, fy = places[i]
        w, h, rgba = f[4], f[5], f[6]
        for row in range(h):
            start = ((fy + row) * ATLAS_WIDTH + fx) * 4
            atlas[start:start + w * 4] = rgba[row * w * 4:(row + 1) * w * 4]
    os.makedirs(os.path.dirname(ATLAS), exist_ok=True)
    render_figure.write_png(ATLAS, ATLAS_WIDTH, height, atlas)
    # The Lua table: set -> pose -> direction -> frames { x, y, w, h, ax, ay } in atlas pixels.
    lines = ["-- Generated by tools/gen_figures.py from the installed game's own models and animations: do not edit.",
             "-- Each frame: its place in the texture (x, y, w, h) and where the feet are in it (ax, ay), in pixels at",
             "-- zoom 1 with 2x tiles (192 px a level). Directions 1..8: east, south-east, south, ... clockwise on the map.",
             "return {",
             f'    texture = "{TEXTURE_PATH}",',
             f"    width = {ATLAS_WIDTH},",
             f"    height = {height},",
             "    levelPx = 192,",
             "    sets = {"]
    for set_name, poses in POSES.items():
        lines.append(f"        {set_name} = {{")
        for pose, (_, phases) in poses.items():
            lines.append(f"            {pose} = {{")
            for d in range(1, len(DIRECTIONS) + 1):
                parts = []
                for k in range(1, len(phases) + 1):
                    i = next(j for j, f in enumerate(frames) if f[:4] == (set_name, pose, d, k))
                    fx, fy = places[i]
                    f = frames[i]
                    parts.append(f"{{ {fx}, {fy}, {f[4]}, {f[5]}, {f[7]:.1f}, {f[8]:.1f} }}")
                lines.append("                { " + ", ".join(parts) + " },")
            lines.append("            },")
        lines.append("        },")
    lines += ["    },", "}", ""]
    with open(FRAMES_LUA, "w") as out:
        out.write("\n".join(lines))
    print(f"{len(frames)} frames in {ATLAS_WIDTH}x{height} -> {ATLAS}, {FRAMES_LUA}")


if __name__ == "__main__":
    main()
