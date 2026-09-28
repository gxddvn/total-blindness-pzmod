#!/usr/bin/env python3
"""Generate the mod's placeholder images. Standard library only (no PIL).

Outputs (paths relative to the repo root):
  preview.png                                                          256x256  Workshop preview
  Contents/mods/TotalBlindness/42/poster.png                           256x256  in-game mod list poster
  Contents/mods/TotalBlindness/42/media/ui/Traits/trait_totalblindness.png  18x18  trait icon

Usage: python3 tools/gen_images.py
"""
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_VERSION_DIR = ROOT / "Contents" / "mods" / "TotalBlindness" / "42"

ECHO = (120, 230, 220)   # sonar rings
WALL = (175, 240, 255)   # revealed geometry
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
        r = (thickness - 1) / 2
        steps = max(1, thickness)
        for i in range(steps):
            for j in range(steps):
                self.plot(x - r + i, y - r + j, rgb, alpha)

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


def poster():
    """Black world, a lone figure, sonar rings and dashed walls: the D1 echo look."""
    c = Canvas(256, 256, (0, 0, 0, 255))
    cx, cy = 128, 150
    for radius, alpha in ((28, 210), (56, 150), (84, 95), (112, 50)):
        c.ellipse(cx, cy + 8, radius, radius / 2, ECHO, alpha, dash=7, gap=5)

    # A room corner revealed by the wave: walls along x and y at distance 3 tiles.
    for (x0, y0), (x1, y1) in (((-3, -3), (3, -3)), ((-3, -3), (-3, 3))):
        for z in (0.0, 1.0):
            ax, ay = iso(cx, cy, x0, y0, z)
            bx, by = iso(cx, cy, x1, y1, z)
            c.line(ax, ay, bx, by, WALL, 200, dash=5, gap=4)
    for x, y in ((-3, -3), (3, -3), (-3, 3), (0, -3), (-3, 0)):
        ax, ay = iso(cx, cy, x, y, 0.0)
        bx, by = iso(cx, cy, x, y, 1.0)
        c.line(ax, ay, bx, by, WALL, 170, dash=5, gap=4)

    # The player: the only thing drawn solid.
    c.disc(cx, cy - 22, 5, BODY)
    c.line(cx, cy - 16, cx, cy + 2, BODY, thickness=4)
    c.line(cx, cy + 2, cx - 4, cy + 12, BODY, thickness=3)
    c.line(cx, cy + 2, cx + 4, cy + 12, BODY, thickness=3)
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


def main():
    image = poster()
    image.save(ROOT / "preview.png", with_alpha=False)
    image.save(MOD_VERSION_DIR / "poster.png", with_alpha=False)
    trait_icon().save(MOD_VERSION_DIR / "media" / "ui" / "Traits" / "trait_totalblindness.png")


if __name__ == "__main__":
    main()
