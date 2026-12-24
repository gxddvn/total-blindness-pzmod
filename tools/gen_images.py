#!/usr/bin/env python3
"""Generate the mod's small UI images. Standard library only (no PIL). The Workshop preview, the poster and
the mod icon come from tools/gen_icon.py.

Outputs (paths relative to the repo root):
  Contents/mods/TotalBlindness/42/media/ui/Traits/trait_totalblindness.png  18x18  trait icon
  Contents/mods/TotalBlindness/42/media/ui/Traits/trait_<left|right>eye<blind|lost|infected>.png  18x18  an eye hurt in game
  Contents/mods/TotalBlindness/42/media/textures/Item_TotalBlindness_OpticNerveSerum.png  32x32  serum icon
  Contents/mods/TotalBlindness/42/media/textures/Item_TotalBlindness_{EyeSpoon,EyeContainer,ZombieEye,ZombieEyeInContainer,EyeDrops}.png  32x32
  Contents/mods/TotalBlindness/42/media/ui/TotalBlindness_EchoClick.png, _EchoAuto.png      64x64  D-pad wheel icons
  Contents/mods/TotalBlindness/42/media/ui/TotalBlindness_Rows5.png, _Rows10.png        8x4096 echo rows (look G)
  Contents/mods/TotalBlindness/42/media/ui/TotalBlindness_Fade.png                      64x8  edge of the dark side (D19)

Usage: python3 tools/gen_images.py
"""
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_VERSION_DIR = ROOT / "Contents" / "mods" / "TotalBlindness" / "42"

ECHO = (120, 230, 220)   # sonar rings
BODY = (235, 235, 235)   # the player
SLASH = (215, 45, 45)
DULL = (150, 150, 155)   # an eye that sees nothing
PUS = (225, 190, 70)     # an infected one


class Canvas:
    def __init__(self, width, height, background=(0, 0, 0, 0)):
        self.width = width
        self.height = height
        self.pixels = [list(background) for _ in range(width * height)]

    def plot(self, x, y, rgb, alpha=255):
        x, y = int(round(x)), int(round(y))
        if not (0 <= x < self.width and 0 <= y < self.height):
            return
        dst = self.pixels[y * self.width + x]
        src_a = alpha / 255
        dst_a = dst[3] / 255
        out_a = src_a + dst_a * (1 - src_a)
        if out_a <= 0:
            return
        for i in range(3):
            dst[i] = int((rgb[i] * src_a + dst[i] * dst_a * (1 - src_a)) / out_a)
        dst[3] = int(out_a * 255)

    def dot(self, x, y, rgb, alpha=255, thickness=1):
        # Whole-pixel offsets from the rounded centre: rounding each half-pixel offset on its own (Python rounds
        # halves to even) left gaps in thick lines.
        cx, cy = math.floor(x + 0.5), math.floor(y + 0.5)
        low = -(max(1, thickness) // 2)
        for i in range(max(1, thickness)):
            for j in range(max(1, thickness)):
                self.plot(cx + low + i, cy + low + j, rgb, alpha)

    def line(self, x0, y0, x1, y1, rgb, alpha=255, thickness=1, dash=None, gap=0):
        length = math.hypot(x1 - x0, y1 - y0)
        steps = max(1, int(length * 2))
        seen = set()
        for s in range(steps + 1):
            t = s / steps
            along = t * length
            if dash and (along % (dash + gap)) >= dash:
                continue
            key = (round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t))
            if key in seen:
                continue
            seen.add(key)
            self.dot(key[0], key[1], rgb, alpha, thickness)

    def ellipse(self, cx, cy, rx, ry, rgb, alpha=255, dash=None, gap=0):
        circumference = 2 * math.pi * math.sqrt((rx * rx + ry * ry) / 2)
        steps = max(8, int(circumference * 2))
        seen = set()
        for s in range(steps):
            along = s / steps * circumference
            if dash and (along % (dash + gap)) >= dash:
                continue
            a = s / steps * 2 * math.pi
            key = (round(cx + rx * math.cos(a)), round(cy + ry * math.sin(a)))
            if key not in seen:
                seen.add(key)
                self.plot(key[0], key[1], rgb, alpha)

    def disc(self, cx, cy, r, rgb, alpha=255):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    self.plot(x, y, rgb, alpha)

    def save(self, path, with_alpha=True):
        channels = 4 if with_alpha else 3
        rows = []
        for y in range(self.height):
            row = self.pixels[y * self.width:(y + 1) * self.width]
            rows.append(b"\x00" + bytes(v for px in row for v in px[:channels]))
        color_type = 6 if with_alpha else 2

        def chunk(tag, data):
            return (struct.pack(">I", len(data)) + tag + data
                    + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

        png = (b"\x89PNG\r\n\x1a\n"
               + chunk(b"IHDR", struct.pack(">IIBBBBB", self.width, self.height, 8, color_type, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
               + chunk(b"IEND", b""))
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(png)
        print(f"wrote {path.relative_to(ROOT)} ({self.width}x{self.height})")


def distance_to_segment(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def trait_icon():
    """18x18: an eye crossed out, with a dark outline so it reads on light and dark UI.

    Drawn per pixel from distances to the shapes (anti-aliased); line drawing is too coarse at this size.
    """
    c = Canvas(18, 18)
    cx, cy, half_w, half_h = 9.0, 9.0, 7.5, 4.5
    eyelids = []
    for s in range(121):
        x = cx - half_w + 2 * half_w * s / 120
        k = 1 - ((x - cx) / half_w) ** 2
        eyelids.append((x, cy - half_h * k))
        eyelids.append((x, cy + half_h * k))
    slash = (14.5, 2.5, 3.5, 15.5)

    def cover(distance, half_width):
        return max(0.0, min(1.0, half_width + 0.5 - distance))

    for y in range(18):
        for x in range(18):
            px, py = x + 0.5, y + 0.5
            eye = min(math.hypot(px - ex, py - ey) for ex, ey in eyelids)
            pupil = math.hypot(px - cx, py - cy)
            cut = distance_to_segment(px, py, *slash)
            layers = (
                ((0, 0, 0), max(cover(eye, 1.4), cover(pupil, 2.9), cover(cut, 2.0))),
                (BODY, max(cover(eye, 0.55), cover(pupil, 1.9))),
                (SLASH, cover(cut, 1.0)),
            )
            for colour, coverage in layers:
                if coverage > 0:
                    c.plot(x, y, colour, int(255 * coverage))
    return c


def rounded_box_distance(px, py, cx, cy, half_w, half_h, radius):
    """Signed distance from a point to a rounded rectangle (negative inside)."""
    qx = abs(px - cx) - (half_w - radius)
    qy = abs(py - cy) - (half_h - radius)
    outside = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return outside + min(max(qx, qy), 0.0) - radius


def eye_trait_icon(side, injury):
    """18x18: the character's two eyes side by side as they see them (left on the left), the hurt one blind (grey, no
    pupil, a red slash), lost (a red cross in its place) or infected (red lids, a yellow pupil). Drawn per pixel like trait_icon."""
    c = Canvas(18, 18)
    half_w, half_h, cy = 3.6, 2.9, 9.0

    def cover(distance, half_width):
        return max(0.0, min(1.0, half_width + 0.5 - distance))

    shapes = []
    for name, cx in (("left", 4.6), ("right", 13.4)):
        lids = []
        for s in range(81):
            x = cx - half_w + 2 * half_w * s / 80
            k = 1 - ((x - cx) / half_w) ** 2
            lids += [(x, cy - half_h * k), (x, cy + half_h * k)]
        shapes.append((name == side, cx, lids))
    for y in range(18):
        for x in range(18):
            px, py = x + 0.5, y + 0.5
            for hurt, cx, lids in shapes:
                eye = min(math.hypot(px - ex, py - ey) for ex, ey in lids)
                pupil = math.hypot(px - cx, py - cy)
                rising = distance_to_segment(px, py, cx - 2.6, cy + 3.6, cx + 2.6, cy - 3.6)
                falling = distance_to_segment(px, py, cx - 2.6, cy - 3.6, cx + 2.6, cy + 3.6)
                if not hurt:
                    layers = (((0, 0, 0), max(cover(eye, 1.2), cover(pupil, 2.0))),
                              (BODY, max(cover(eye, 0.4), cover(pupil, 1.1))))
                elif injury == "blind":
                    layers = (((0, 0, 0), max(cover(eye, 1.2), cover(rising, 1.5))), (DULL, cover(eye, 0.4)),
                              (SLASH, cover(rising, 0.6)))
                elif injury == "infected":
                    layers = (((0, 0, 0), max(cover(eye, 1.4), cover(pupil, 2.2))), (SLASH, cover(eye, 0.7)),
                              (PUS, cover(pupil, 1.3)))
                else:
                    cross = min(rising, falling)
                    layers = (((0, 0, 0), cover(cross, 1.6)), (SLASH, cover(cross, 0.7)))
                for colour, coverage in layers:
                    if coverage > 0:
                        c.plot(x, y, colour, int(255 * coverage))
    return c


def serum_icon():
    """32x32 inventory icon of the Optic Nerve Serum: a stoppered vial of echo-teal liquid with an eye on it.

    Drawn per pixel from distances to the shapes (anti-aliased), with a dark outline so it reads on the light
    and dark inventory backgrounds.
    """
    c = Canvas(32, 32)
    outline, glass, liquid, liquid_top = (18, 24, 30), (205, 228, 238), (40, 160, 175), ECHO
    stopper, eye_white, iris_colour, pupil = (92, 96, 108), (245, 250, 250), (22, 96, 110), (10, 12, 16)
    level = 14.5  # liquid surface (pixel row)
    # The eye: a lens (two intersecting circles) 10 px wide and 5 px tall, centred on the liquid.
    eye_x, eye_y, sagitta, half_chord = 16.0, 21.0, 2.5, 5.0
    lens_radius = (half_chord ** 2 + sagitta ** 2) / (2 * sagitta)
    lens_offset = lens_radius - sagitta

    def cover(distance):
        return max(0.0, min(1.0, 0.5 - distance))

    for y in range(32):
        for x in range(32):
            px, py = x + 0.5, y + 0.5
            body = rounded_box_distance(px, py, 16.0, 19.5, 7.0, 9.5, 3.0)
            neck = rounded_box_distance(px, py, 16.0, 8.5, 3.5, 2.5, 0.5)
            cap = rounded_box_distance(px, py, 16.0, 4.5, 4.5, 2.5, 1.0)
            shape = min(body, neck, cap)
            lens = max(math.hypot(px - eye_x, py - (eye_y + lens_offset)) - lens_radius,
                       math.hypot(px - eye_x, py - (eye_y - lens_offset)) - lens_radius)
            iris = math.hypot(px - eye_x, py - eye_y)
            layers = [
                (outline, cover(shape - 1.0)),
                (glass, 0.55 * cover(min(body, neck))),
                (stopper, cover(cap)),
                (liquid, cover(body) * max(0.0, min(1.0, py - level))),
                (liquid_top, cover(body) * max(0.0, 1.0 - abs(py - level - 0.5)) * 0.9),
                ((255, 255, 255), 0.45 * cover(abs(px - 11.5) - 0.5) * (1.0 if 12.0 <= py <= 26.0 else 0.0)),
                (outline, cover(lens - 0.9)),
                (eye_white, cover(lens)),
                (iris_colour, cover(iris - 2.3) * cover(lens)),
                (pupil, cover(iris - 1.2)),
                ((255, 255, 255), cover(math.hypot(px - 15.2, py - 20.2) - 0.45)),
            ]
            for colour, coverage in layers:
                if coverage > 0:
                    c.plot(x, y, colour, int(255 * coverage))
    return c


def drawn(layers_at):
    """A 32x32 icon from a function giving a pixel's layers: (colour, coverage) from the bottom up."""
    c = Canvas(32, 32)
    for y in range(32):
        for x in range(32):
            for colour, coverage in layers_at(x + 0.5, y + 0.5):
                if coverage > 0:
                    c.plot(x, y, colour, int(255 * coverage))
    return c


def eyeball_layers(px, py, cx, cy, r):
    """A zombie's eye: a yellowed ball with a clouded iris, a few vessels and the stump of its nerve."""
    def cover(distance):
        return max(0.0, min(1.0, 0.5 - distance))

    ball = math.hypot(px - cx, py - cy) - r
    nerve = distance_to_segment(px, py, cx + r * 0.6, cy + r * 0.6, cx + r * 1.35, cy + r * 1.2) - r * 0.2
    iris_x, iris_y = cx - r * 0.22, cy - r * 0.12
    iris = math.hypot(px - iris_x, py - iris_y)
    vessels = min(distance_to_segment(px, py, cx + r * ax, cy + r * ay, cx + r * bx, cy + r * by)
                  for ax, ay, bx, by in ((0.9, 0.1, 0.45, 0.0), (0.55, 0.75, 0.3, 0.45), (-0.3, 0.92, -0.25, 0.6)))
    return [
        ((26, 20, 20), cover(min(ball, nerve) - 1.0)),
        ((150, 48, 44), cover(nerve)),
        ((226, 220, 190), cover(ball)),
        ((178, 170, 134), cover(ball) * max(0.0, min(1.0, (px - cx + py - cy) / (2.2 * r)))),
        ((176, 60, 52), 0.8 * cover(vessels - 0.1) * cover(ball)),
        ((92, 108, 84), cover(iris - r * 0.5)),
        ((150, 164, 128), cover(iris - r * 0.36)),
        ((34, 34, 30), cover(iris - r * 0.2)),
        ((255, 255, 255), 0.9 * cover(math.hypot(px - iris_x + r * 0.22, py - iris_y + r * 0.25) - r * 0.09)),
    ]


def eye_icon():
    """32x32 icon of a zombie's eye."""
    return drawn(lambda px, py: eyeball_layers(px, py, 14.5, 14.5, 9.0))


def eye_container_icon(with_eye):
    """32x32 icon of the eye container: a squat jar of pale solution with a white screw lid, with an eye or without."""
    def cover(distance):
        return max(0.0, min(1.0, 0.5 - distance))

    def layers(px, py):
        body = rounded_box_distance(px, py, 16.0, 18.5, 9.0, 9.5, 3.0)
        lid = rounded_box_distance(px, py, 16.0, 6.5, 9.5, 3.0, 1.0)
        inside = cover(body + 1.2)
        out = [
            ((18, 24, 30), cover(min(body, lid) - 1.0)),
            ((205, 228, 238), 0.6 * cover(body)),
            ((150, 196, 206), 0.85 * inside * max(0.0, min(1.0, py - 12.0))),
            ((214, 238, 242), 0.9 * inside * max(0.0, 1.0 - abs(py - 12.5))),
        ]
        if with_eye:
            out += eyeball_layers(px, py, 15.0, 19.5, 5.2)
        return out + [
            ((255, 255, 255), 0.5 * cover(abs(px - 9.8) - 0.5) * (1.0 if 13.0 <= py <= 25.0 else 0.0)),
            ((222, 226, 230), cover(lid)),
            ((150, 156, 164), 0.7 * cover(lid) * (1.0 if int(px) % 3 == 0 else 0.0)),
        ]
    return drawn(layers)


def eye_spoon_icon():
    """32x32 icon of the enucleation spoon: a thin steel handle with a small notched cup at its end."""
    def cover(distance):
        return max(0.0, min(1.0, 0.5 - distance))

    def layers(px, py):
        handle = distance_to_segment(px, py, 5.5, 27.0, 20.0, 12.0) - 1.1
        grip = distance_to_segment(px, py, 6.5, 26.0, 12.5, 19.8) - 1.9
        cup = math.hypot(px - 23.0, py - 9.0) - 5.4
        hollow = math.hypot(px - 23.4, py - 8.6) - 3.7
        notch = distance_to_segment(px, py, 25.0, 7.0, 29.5, 2.5) - 0.9
        steel = max(min(handle, grip, cup), -notch)
        return [
            ((18, 24, 30), cover(steel - 1.0)),
            ((176, 186, 196), cover(steel)),
            ((108, 118, 130), cover(max(hollow, -notch))),
            ((236, 242, 246), 0.8 * cover(distance_to_segment(px, py, 6.0, 25.6, 19.0, 12.2) - 0.1)),
        ]
    return drawn(layers)


def eye_drops_icon():
    """32x32 icon of the eye drops: a small white squeeze bottle held at a slant, nozzle down, with a blue label and a
    drop falling from it."""
    def cover(distance):
        return max(0.0, min(1.0, 0.5 - distance))

    def layers(px, py):
        # Turned by 40 degrees about the bottle's middle: along = towards the nozzle (down and to the left).
        dx, dy = px - 18.5, py - 12.0
        cos, sin = math.cos(math.radians(40)), math.sin(math.radians(40))
        across, along = dx * cos + dy * sin, dy * cos - dx * sin
        body = rounded_box_distance(across, along, 0.0, -2.5, 5.2, 6.8, 1.8)
        neck = rounded_box_distance(across, along, 0.0, 6.2, 2.6, 2.2, 0.5)
        nozzle = distance_to_segment(across, along, 0.0, 8.0, 0.0, 10.6) - 1.2
        label = max(body + 0.2, abs(along + 2.8) - 3.4)
        drop = min(math.hypot(px - 9.6, py - 27.0) - 2.2,
                   distance_to_segment(px, py, 9.6, 26.4, 9.6, 23.6) - max(0.1, (py - 23.2) * 0.5))
        return [
            ((18, 24, 30), cover(min(body, neck, nozzle, drop) - 1.0)),
            ((236, 240, 244), cover(body)),
            ((186, 194, 204), 0.8 * cover(body) * max(0.0, min(1.0, (across - 1.5) / 3.5))),
            ((44, 118, 190), cover(label)),
            ((235, 245, 250), cover(math.hypot(across, along + 2.8) - 2.1)),
            ((22, 60, 100), cover(math.hypot(across, along + 2.8) - 0.9)),
            ((150, 160, 172), cover(neck)),
            ((214, 220, 226), cover(nozzle)),
            ((96, 190, 225), cover(drop)),
            ((235, 250, 255), 0.9 * cover(math.hypot(px - 9.0, py - 26.6) - 0.6)),
        ]
    return drawn(layers)


def arc_distance(px, py, cx, cy, radius, start, end):
    """Distance from a point to an arc (angles in radians, counter-clockwise, 0 = east, screen y down)."""
    dx, dy = px - cx, py - cy
    angle = math.atan2(-dy, dx)
    if start <= angle <= end:
        return abs(math.hypot(dx, dy) - radius)
    ends = [(cx + radius * math.cos(a), cy - radius * math.sin(a)) for a in (start, end)]
    return min(math.hypot(px - ex, py - ey) for ex, ey in ends)


def echo_icon(automatic=False):
    """64x64 D-pad wheel icon (JoypadEcho): a dot sending sonar arcs up and to the right; with `automatic`, a
    looping arrow in the lower right corner as well."""
    c = Canvas(64, 64)
    ox, oy = 17.0, 47.0
    start, end = math.radians(-30), math.radians(120)
    arcs = ((13.0, 1.0), (24.0, 0.8), (35.0, 0.6))
    # The loop: a circular arrow, counter-clockwise from -150 to 150 degrees, with a filled head at its end.
    lx, ly, lr = 47.0, 47.0, 9.0
    loop_start, loop_end = math.radians(-150), math.radians(150)
    end_x, end_y = lx + lr * math.cos(loop_end), ly - lr * math.sin(loop_end)
    tx, ty = -math.sin(loop_end), -math.cos(loop_end)  # travel direction at the end (screen y down)
    nx, ny = -ty, tx
    head = [(end_x + tx * 4.5, end_y + ty * 4.5),
            (end_x - tx * 2.5 + nx * 4.5, end_y - ty * 2.5 + ny * 4.5),
            (end_x - tx * 2.5 - nx * 4.5, end_y - ty * 2.5 - ny * 4.5)]

    def triangle_distance(px, py):
        """Signed distance to the arrow head (negative inside), as the largest distance past any edge."""
        worst = -1e9
        for i in range(3):
            ax, ay = head[i]
            bx, by = head[(i + 1) % 3]
            cx, cy = head[(i + 2) % 3]
            ex, ey = bx - ax, by - ay
            length = math.hypot(ex, ey)
            side = ((px - ax) * ey - (py - ay) * ex) / length
            if ((cx - ax) * ey - (cy - ay) * ex) > 0:  # orient so that the third corner is inside
                side = -side
            worst = max(worst, side)
        return worst

    def cover(distance, half_width):
        return max(0.0, min(1.0, half_width + 0.5 - distance))

    for y in range(64):
        for x in range(64):
            px, py = x + 0.5, y + 0.5
            dot = math.hypot(px - ox, py - oy)
            waves = [(arc_distance(px, py, ox, oy, r, start, end), a) for r, a in arcs]
            layers = [((0, 0, 0), max([cover(dot, 7.0)] + [cover(d, 3.6) * a for d, a in waves]) * 0.85)]
            for distance, alpha in waves:
                layers.append((ECHO, cover(distance, 2.0) * alpha))
            layers.append((BODY, cover(dot, 5.0)))
            if automatic:
                ring = arc_distance(px, py, lx, ly, lr, loop_start, loop_end)
                tip = triangle_distance(px, py)
                layers.append(((0, 0, 0), max(cover(ring, 3.6), cover(tip, 1.8)) * 0.9))
                layers.append((BODY, max(cover(ring, 1.8), cover(tip, 0.0))))
            for colour, coverage in layers:
                if coverage > 0:
                    c.plot(x, y, colour, int(255 * coverage))
    return c


def rows_texture(step):
    """The level lines every surface of the echo carries (look G, design D8): opaque white rows one pixel high every
    `step` pixels, transparent between. The painter maps one texel to one screen pixel by the screen position, so the
    rows of every face fall on the same screen rows. 4096 high covers screens up to that height; a power of two keeps
    the texture's UVs exactly 0..1."""
    c = Canvas(8, 4096)
    for y in range(0, c.height, step):
        for x in range(c.width):
            c.pixels[y * c.width + x] = [255, 255, 255, 255]
    return c


def fade_texture():
    """White whose opacity rises smoothly from left to right: the edge of the dark side of one-eyed sight (design D19).
    A power of two keeps the texture's UVs exactly 0..1."""
    c = Canvas(64, 8)
    for y in range(c.height):
        for x in range(c.width):
            t = x / (c.width - 1)
            c.pixels[y * c.width + x] = [255, 255, 255, int(255 * t * t * (3 - 2 * t) + 0.5)]
    return c


def main():
    trait_icon().save(MOD_VERSION_DIR / "media" / "ui" / "Traits" / "trait_totalblindness.png")
    for side in ("left", "right"):
        for injury in ("blind", "lost", "infected"):
            eye_trait_icon(side, injury).save(
                MOD_VERSION_DIR / "media" / "ui" / "Traits" / f"trait_{side}eye{injury}.png")
    serum_icon().save(MOD_VERSION_DIR / "media" / "textures" / "Item_TotalBlindness_OpticNerveSerum.png")
    for name, icon in (("EyeSpoon", eye_spoon_icon()), ("ZombieEye", eye_icon()), ("EyeDrops", eye_drops_icon()),
                       ("EyeContainer", eye_container_icon(False)), ("ZombieEyeInContainer", eye_container_icon(True))):
        icon.save(MOD_VERSION_DIR / "media" / "textures" / f"Item_TotalBlindness_{name}.png")
    echo_icon().save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_EchoClick.png")
    echo_icon(automatic=True).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_EchoAuto.png")
    fade_texture().save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_Fade.png")
    rows_texture(5).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_Rows5.png")
    rows_texture(10).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_Rows10.png")


if __name__ == "__main__":
    main()
