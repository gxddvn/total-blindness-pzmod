#!/usr/bin/env python3
"""Generate the mod's placeholder images. Standard library only (no PIL).

Outputs (paths relative to the repo root):
  preview.png                                                          256x256  Workshop preview
  Contents/mods/TotalBlindness/42/poster.png                           256x256  in-game mod list poster
  Contents/mods/TotalBlindness/42/media/ui/Traits/trait_totalblindness.png  18x18  trait icon
  Contents/mods/TotalBlindness/42/media/textures/Item_TotalBlindness_OpticNerveSerum.png  32x32  serum icon
  Contents/mods/TotalBlindness/42/media/ui/TotalBlindness_EchoClick.png, _EchoAuto.png      64x64  D-pad wheel icons
  Contents/mods/TotalBlindness/42/media/ui/TotalBlindness_Rows5.png, _Rows10.png        8x4096 echo rows (look G)

Usage: python3 tools/gen_images.py
"""
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_VERSION_DIR = ROOT / "Contents" / "mods" / "TotalBlindness" / "42"

ECHO = (120, 230, 220)   # sonar rings
WALL = (175, 240, 255)   # revealed geometry (trait icon)
SHAPE = (236, 240, 246)  # what a pulse reached (poster)
BODY = (235, 235, 235)   # the player
SLASH = (215, 45, 45)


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


def iso(cx, cy, x, y, z=0.0):
    """Tile coordinates to poster pixels (2:1 isometric, 40 px per wall height)."""
    return cx + (x - y) * 16, cy + (x + y) * 8 - z * 40


def inside_polygon(px, py, points):
    """Even-odd test for a point in a polygon."""
    inside = False
    j = len(points) - 1
    for i in range(len(points)):
        xi, yi = points[i]
        xj, yj = points[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def fill_polygon(c, points, rgb, alpha=255):
    """Fills a polygon, 2x2 supersampled so its edges are smooth."""
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    for y in range(max(0, int(min(ys)) - 1), min(c.height, int(max(ys)) + 2)):
        for x in range(max(0, int(min(xs)) - 1), min(c.width, int(max(xs)) + 2)):
            hits = sum(inside_polygon(x + dx, y + dy, points) for dx in (0.25, 0.75) for dy in (0.25, 0.75))
            if hits:
                c.plot(x, y, rgb, int(alpha * hits / 4))


def poster():
    """The spec v3 look (design D7): a black world, and what a pulse reached as white line drawings, never the game's
    own picture: a room corner with striped walls, a window with its cross, a doorway with its door swung open, a
    table on legs, a chair with its back, and a zombie as a skeletal silhouette reaching forward, frozen where it
    stood. The pulse's dashed front runs out around the player, the only thing seen as it is."""
    c = Canvas(256, 256, (0, 0, 0, 255))
    cx, cy, reach, k = 128, 146, 5.0, 1.12
    level = 40 * k  # pixels per floor level

    def at(x, y, z=0.0):
        return cx + (x - y) * 16 * k, cy + (x + y) * 8 * k - z * level

    def fade(x, y):
        return max(0.0, min(1.0, 1.15 - math.hypot(x, y) / reach))

    def seg(x0, y0, z0, x1, y1, z1, alpha, thickness=1):
        if alpha > 0.02:
            ax, ay = at(x0, y0, z0)
            bx, by = at(x1, y1, z1)
            c.line(ax, ay, bx, by, SHAPE, int(255 * min(1.0, alpha)), thickness=thickness)

    def plane(x0, y0, x1, y1, z0, z1, stripes, posts=(True, True), strength=1.0):
        a = strength * fade((x0 + x1) / 2, (y0 + y1) / 2)
        seg(x0, y0, z0, x1, y1, z0, a, 2)
        seg(x0, y0, z1, x1, y1, z1, a, 2)
        if posts[0]:
            seg(x0, y0, z0, x0, y0, z1, a)
        if posts[1]:
            seg(x1, y1, z0, x1, y1, z1, a)
        for i in range(1, stripes + 1):
            z = z0 + (z1 - z0) * i / (stripes + 1)
            seg(x0, y0, z, x1, y1, z, a * 0.5)

    # The north wall (y = -3) with a window at x 0.5..1.5, the west wall (x = -3) with a doorway at y 0..1.
    plane(-3, -3, 0.5, -3, 0, 1, 5)
    plane(1.5, -3, 3.5, -3, 0, 1, 5)
    plane(0.5, -3, 1.5, -3, 0, 0.35, 1)
    plane(0.5, -3, 1.5, -3, 0.85, 1, 0)
    a = fade(1, -3)
    seg(0.5, -3, 0.35, 0.5, -3, 0.85, a)
    seg(1.5, -3, 0.35, 1.5, -3, 0.85, a)
    seg(1, -3, 0.35, 1, -3, 0.85, a)
    seg(0.5, -3, 0.6, 1.5, -3, 0.6, a)
    plane(-3, -3, -3, 0, 0, 1, 5)
    plane(-3, 1, -3, 3.5, 0, 1, 5)
    plane(-3, 0, -3, 1, 0.85, 1, 0)
    a = fade(-3, 0.5)
    seg(-3, 0, 0, -3, 0, 0.85, a, 2)
    seg(-3, 1, 0, -3, 1, 0.85, a, 2)
    plane(-3, 0, -3 + 0.97 * 0.85, 0.26 * 0.85, 0, 0.85, 2, posts=(False, True), strength=0.9)
    # A table on legs with stripes across its top, and a chair facing it with its back to the west.
    a = fade(1.5, -1.5)
    x0, y0, x1, y1, h = 0.8, -1.9, 2.2, -1.1, 0.42
    for (ax, ay), (bx, by) in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        seg(ax, ay, h, bx, by, h, a, 2)
    for (x, y) in ((x0 + 0.08, y0 + 0.08), (x1 - 0.08, y0 + 0.08), (x1 - 0.08, y1 - 0.08), (x0 + 0.08, y1 - 0.08)):
        seg(x, y, 0, x, y, h, a * 0.8)
    for t in (1 / 3, 2 / 3):
        y = y0 + (y1 - y0) * t
        seg(x0, y, h, x1, y, h, a * 0.45)
    a = fade(0.1, -1.5)
    x0, y0, x1, y1, h = -0.15, -1.75, 0.35, -1.25, 0.25
    for (ax, ay), (bx, by) in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        seg(ax, ay, h, bx, by, h, a, 2)
    for (x, y) in ((x0 + 0.06, y0 + 0.06), (x1 - 0.06, y0 + 0.06), (x1 - 0.06, y1 - 0.06), (x0 + 0.06, y1 - 0.06)):
        seg(x, y, 0, x, y, h, a * 0.8)
    seg(x0, y0, h, x0, y0, 0.62, a)
    seg(x0, y1, h, x0, y1, 0.62, a)
    seg(x0, y0, 0.62, x0, y1, 0.62, a)

    # A zombie frozen mid-step, reaching towards the player: a skeletal, striped silhouette (EchoPainter's pose).
    fx, fy = at(2.4, 1.3)
    a = int(255 * fade(2.4, 1.3) * 1.1)
    facing = -1

    def limb(u0, v0, u1, v1, thickness=1, alpha=a):
        c.line(fx + u0 * level * facing, fy - v0 * level, fx + u1 * level * facing, fy - v1 * level, SHAPE,
               min(255, alpha), thickness=thickness)

    c.ellipse(fx + 0.04 * level * facing, fy - 0.69 * level, 0.075 * level, 0.081 * level, SHAPE, min(255, a))
    limb(0.03, 0.59, 0, 0.31, 2)
    limb(-0.07, 0.55, 0.13, 0.55)
    limb(-0.065, 0.31, 0.065, 0.31)
    limb(-0.07, 0.55, 0.23, 0.52)
    limb(0.09, 0.55, 0.27, 0.5)
    limb(-0.03, 0.31, -0.1, 0.14)
    limb(-0.1, 0.14, -0.07, 0)
    limb(0.03, 0.31, 0.1, 0)
    for v, w in ((0.53, 0.07), (0.48, 0.065), (0.43, 0.055)):
        limb(0.02 - w, v, 0.02 + w, v, alpha=int(a * 0.6))

    # The pulse's dashed front and a fainter ring behind it; the player at the centre.
    for radius, alpha in ((reach, 230), (reach - 0.5, 90)):
        c.ellipse(cx, cy, radius * 16 * k * math.sqrt(2), radius * 8 * k * math.sqrt(2), ECHO, alpha, dash=7, gap=5)
    c.disc(cx + 1, cy - 0.7 * level, 0.09 * level, BODY)
    c.line(cx + 1, cy - 0.6 * level, cx, cy - 0.31 * level, BODY, thickness=3)
    c.line(cx, cy - 0.31 * level, cx - 3, cy, BODY, thickness=2)
    c.line(cx, cy - 0.31 * level, cx + 3, cy, BODY, thickness=2)
    c.line(cx + 1, cy - 0.56 * level, cx - 4, cy - 0.33 * level, BODY, thickness=2)
    c.line(cx + 1, cy - 0.56 * level, cx + 5, cy - 0.33 * level, BODY, thickness=2)
    return c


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


def main():
    image = poster()
    image.save(ROOT / "preview.png", with_alpha=False)
    image.save(MOD_VERSION_DIR / "poster.png", with_alpha=False)
    trait_icon().save(MOD_VERSION_DIR / "media" / "ui" / "Traits" / "trait_totalblindness.png")
    serum_icon().save(MOD_VERSION_DIR / "media" / "textures" / "Item_TotalBlindness_OpticNerveSerum.png")
    echo_icon().save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_EchoClick.png")
    echo_icon(automatic=True).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_EchoAuto.png")
    rows_texture(5).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_Rows5.png")
    rows_texture(10).save(MOD_VERSION_DIR / "media" / "ui" / "TotalBlindness_Rows10.png")


if __name__ == "__main__":
    main()
