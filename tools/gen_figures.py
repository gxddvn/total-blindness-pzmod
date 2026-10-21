#!/usr/bin/env python3
"""Generates the mod's figure frames (design D10): people and zombies as the game's own models in black and white with
an outline, seen from the game's isometric camera in eight directions, packed into a texture per set
(media/ui/TotalBlindness_Figures_person.png, _zombie.png) with their places in
client/TotalBlindness/FigureFrames.lua.

Every frame is rendered by tools/render_figure.py from the installed game's files: the body model, vanilla animations
and clothes (people: a checked shirt, jeans, shoes, short hair, a white outline with a dark gap; zombies: a zombie's
skin, a white T-shirt, jeans, shoes, a red outline). Echolocation shows shapes, not clothes, so every person and
every zombie wears the same. Frames are twice as fine as zoom 1 with 2x tiles (384 px a level, sharp up close),
drawn three times finer still and averaged down (smooth edges); the mod scales them with the zoom.

Usage (a few minutes; needs the game installed):
    python3 tools/gen_figures.py
"""
import math
import multiprocessing
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_figure  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(ROOT, "Contents", "mods", "TotalBlindness", "42", "media")
UI = os.path.join(MOD, "ui")
FRAMES_LUA = os.path.join(MOD, "lua", "client", "TotalBlindness", "FigureFrames.lua")
TEXTURE_PREFIX = "media/ui/"
RES, SS = 2, 3  # frames twice as fine as zoom 1 with 2x tiles (sharp up close), drawn three times finer and averaged

# Facing directions, 1..8: east, south-east, south, ... going clockwise on the map (y points south), as the Lua side
# picks them from a character's facing vector (FigureSprites.direction).
DIRECTIONS = [(math.cos(k * math.pi / 4), math.sin(k * math.pi / 4)) for k in range(8)]

PERSON = dict(skin_name="MaleBody01",
              overlays=("Shirt_Tshirt_Textures/Shirt_LumberjackBlue", "Shoes_Socks_Textres/BlackShoes"),
              trousers="Denim", hair=("CrewCut", 0.3), outline=(1, 1, 1), gap=1)
ZOMBIE = dict(skin_name="MaleBody01a",
              overlays=("Shirt_Tshirt_Textures/TShirt_White", "Shoes_Socks_Textres/BlackShoes"),
              trousers="Denim", hair=("CrewCut", 0.5), outline=(1, 0.5, 0.44))

# set -> pose -> (animation, phases): one frame per phase and direction. Zombies also lie on the floor on their back
# or front, reel back from a blow and fall (design D15).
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
        "floorback": ("Zombie/Zombie_Idle_FloorOnBack", [0.0]),    # knocked down or playing dead (design D14)
        "floorfront": ("Zombie/Zombie_Idle_FloorOnFront", [0.0]),
        "stagger": ("Zombie/Zombie_StaggerBack", [0.15]),          # flung back, arms up (design D15)
        "fall": ("Zombie/Zombie_Death", [0.3]),                     # going down backwards
    },
}
# Poses whose clips travel: a stagger goes over a metre back. The game moves the character by that and draws the model
# where it stands, so these render with the root pinned over the feet (render_figure.pinned).
TRAVELLING = {("zombie", "stagger"), ("zombie", "fall")}
LOOKS = {"person": PERSON, "zombie": ZOMBIE}
CANVAS = (300, 300)   # every frame is rendered here at zoom 1 (RES times as many pixels), the feet at 50 %, 85 %: room
                      # for one lying towards the camera
PAD = 1


def crop(w, h, rgba):
    xs = [x for y in range(h) for x in range(w) if rgba[(y * w + x) * 4 + 3]]
    ys = [y for y in range(h) for x in range(w) if rgba[(y * w + x) * 4 + 3]]
    if not xs:
        return 0, 0, 1, 1
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def render_job(job):
    set_name, pose, d, k, anim, phase, tmp = job
    out = os.path.join(tmp, f"{set_name}_{pose}_{d}_{k}.png")
    render_figure.render(out, anim, phase, DIRECTIONS[d - 1], size=CANVAS, res=RES, ss=SS,
                         pin_root=(set_name, pose) in TRAVELLING, **LOOKS[set_name])
    w, h, rgba = render_figure.read_png(out)
    x0, y0, x1, y1 = crop(w, h, rgba)
    cw, ch = x1 - x0, y1 - y0
    cut = bytearray(cw * ch * 4)
    for y in range(ch):
        cut[y * cw * 4:(y + 1) * cw * 4] = rgba[((y0 + y) * w + x0) * 4:((y0 + y) * w + x1) * 4]
    return (set_name, pose, d, k), (cw, ch, bytes(cut), w / 2 - x0, h * 0.85 - y0)


def pack(sizes):
    """Shelf-packs [(w, h)] tallest first into a power-of-two texture: (places, width, height)."""
    total = sum(w * h for w, h in sizes) or 1
    width = 64
    while width * width < total * 1.15 or width < max(w for w, _ in sizes) + 2:
        width *= 2
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    places = [None] * len(sizes)
    x = y = shelf = 0
    for i in order:
        w, h = sizes[i]
        if x + w + PAD > width:
            x, y, shelf = 0, y + shelf + PAD, 0
        places[i] = (x, y)
        x += w + PAD
        shelf = max(shelf, h)
    height = 1
    while height < y + shelf:
        height *= 2
    return places, width, height


def main():
    tmp = tempfile.mkdtemp(prefix="tb_figures_")
    jobs = [(set_name, pose, d, k, anim, phase, tmp)
            for set_name, poses in POSES.items() for pose, (anim, phases) in poses.items()
            for d in range(1, len(DIRECTIONS) + 1) for k, phase in enumerate(phases, start=1)]
    frames = {}
    with multiprocessing.Pool(max(1, (os.cpu_count() or 2) - 1)) as pool:
        for n, (key, frame) in enumerate(pool.imap_unordered(render_job, jobs), start=1):
            frames[key] = frame
            print(f"{n}/{len(jobs)} {' '.join(map(str, key))}", flush=True)
    # One texture per set: people and zombies are never drawn from the same quad, and each fits a 4096 texture.
    lines = ["-- Generated by tools/gen_figures.py from the installed game's own models and animations: do not edit.",
             "-- Each set has its texture; each frame its place in it (x, y, w, h) and where the feet are in it (ax, ay),",
             f"-- in pixels at zoom 1 with 2x tiles times {RES} ({192 * RES} px a level). Directions 1..8: east,",
             "-- south-east, south, ... clockwise on the map.",
             "return {",
             f"    levelPx = {192 * RES},",
             "    sets = {"]
    for set_name, poses in POSES.items():
        keys = [key for key in sorted(frames) if key[0] == set_name]
        places, width, height = pack([(frames[key][0], frames[key][1]) for key in keys])
        if height > 4096 or width > 4096:
            raise SystemExit(f"{set_name}: the frames need {width}x{height}: more than one texture")
        atlas = bytearray(width * height * 4)
        placed = {}
        for key, (fx, fy) in zip(keys, places):
            w, h, rgba = frames[key][0], frames[key][1], frames[key][2]
            for row in range(h):
                start = ((fy + row) * width + fx) * 4
                atlas[start:start + w * 4] = rgba[row * w * 4:(row + 1) * w * 4]
            placed[key] = (fx, fy)
        name = f"TotalBlindness_Figures_{set_name}.png"
        render_figure.write_png(os.path.join(UI, name), width, height, atlas)
        print(f"{name}: {width}x{height}, {os.path.getsize(os.path.join(UI, name)) // 1024} KB", flush=True)
        lines.append(f"        {set_name} = {{")
        lines.append(f'            texture = "{TEXTURE_PREFIX}{name}", width = {width}, height = {height},')
        lines.append("            poses = {")
        for pose, (_, phases) in poses.items():
            lines.append(f"                {pose} = {{")
            for d in range(1, len(DIRECTIONS) + 1):
                parts = []
                for k in range(1, len(phases) + 1):
                    w, h, _, ax, ay = frames[(set_name, pose, d, k)]
                    fx, fy = placed[(set_name, pose, d, k)]
                    parts.append(f"{{ {fx}, {fy}, {w}, {h}, {ax:.1f}, {ay:.1f} }}")
                lines.append("                    { " + ", ".join(parts) + " },")
            lines.append("                },")
        lines.append("            },")
        lines.append("        },")
    lines += ["    },", "}", ""]
    with open(FRAMES_LUA, "w") as out:
        out.write("\n".join(lines))
    print(f"{len(frames)} frames -> {FRAMES_LUA}")


if __name__ == "__main__":
    main()
