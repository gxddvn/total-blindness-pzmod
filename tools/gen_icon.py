"""Generate the Total Blindness icon and its sizes from code.

The final icon (design G6, chosen by the owner on 2026-11-04): a gothic dripping eye (thorn lashes, corner
wings, a milky dead iris, red veins, a blade-cut slash, drips that leave the lid in a soft funnel, thin to a
thread and end in a drop) in front of a dark isometric room with the own character and a zombie, and the
title in a plain heavy sans. Everything is drawn on a 2048 px canvas and downsampled.

Needs Pillow, which the rest of tools/ does not use:
  python3 -m venv /tmp/iconenv && /tmp/iconenv/bin/pip install pillow
  /tmp/iconenv/bin/python tools/gen_icon.py              # writes docs/art/, preview.png, poster.png, icon.png

The helpers for the concept variants A to F (docs/concept/icon-*.png) are kept: later designs build on them.
"""
import math, os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 2048                      # supersampled canvas, downsampled at the end
WHITE = (236, 236, 236)
DIM = (120, 120, 120)
RED = (214, 38, 38)
GRAY = (70, 70, 70)
LIGHT = (205, 205, 205)


def font(px):
    for p in ("/System/Library/Fonts/Supplemental/Arial Black.ttf",
              "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
              "/System/Library/Fonts/Helvetica.ttc"):
        if os.path.exists(p):
            return ImageFont.truetype(p, px)
    return ImageFont.load_default()


def title(d, text, y, px, spacing=0.18):
    f = font(px)
    widths = [d.textlength(c, font=f) for c in text]
    total = sum(widths) + spacing * px * (len(text) - 1)
    x = (S - total) / 2
    for c, w in zip(text, widths):
        d.text((x, y), c, font=f, fill=WHITE)
        x += w + spacing * px


def dashed_arc(d, cx, cy, r, a0, a1, dash, gap, fill, width):
    a = a0
    while a < a1:
        d.arc([cx - r, cy - r, cx + r, cy + r], a, min(a + dash, a1), fill=fill, width=width)
        a += dash + gap


def dashed_ellipse(d, cx, cy, rx, ry, n, fill, width, duty=0.55):
    for i in range(n):
        t0 = 2 * math.pi * i / n
        t1 = t0 + 2 * math.pi * duty / n
        pts = [(cx + rx * math.cos(t0 + (t1 - t0) * k / 8), cy + ry * math.sin(t0 + (t1 - t0) * k / 8)) for k in range(9)]
        d.line(pts, fill=fill, width=width, joint="curve")


def dashed_line(d, p, q, dash, gap, fill, width):
    L = math.dist(p, q)
    ux, uy = (q[0] - p[0]) / L, (q[1] - p[1]) / L
    s = 0
    while s < L:
        e = min(s + dash, L)
        d.line([(p[0] + ux * s, p[1] + uy * s), (p[0] + ux * e, p[1] + uy * e)], fill=fill, width=width)
        s += dash + gap


def shape_layer(img, draw_fn, fill, outline, ring):
    """Draw a silhouette mask, fill it and give it an outline ring of `ring` px."""
    mask = Image.new("L", img.size, 0)
    draw_fn(ImageDraw.Draw(mask))
    if outline is not None:
        grown = mask.filter(ImageFilter.MaxFilter(ring * 2 + 1))
        img.paste(Image.new("RGB", img.size, outline), (0, 0), grown)
    img.paste(Image.new("RGB", img.size, fill), (0, 0), mask)


def person(x, feet, h):
    """Front view, filled; (x, feet) = bottom centre, h = height."""
    def P(pts):
        return [(x + px * h, feet + py * h) for px, py in pts]

    def fn(d):
        d.ellipse([x - 0.075 * h, feet - 0.965 * h, x + 0.075 * h, feet - 0.815 * h], fill=255)
        d.polygon(P([(-0.13, -0.79), (0.13, -0.79), (0.15, -0.42), (-0.15, -0.42)]), fill=255)
        d.polygon(P([(-0.13, -0.78), (-0.19, -0.75), (-0.22, -0.44), (-0.16, -0.44), (-0.14, -0.66)]), fill=255)
        d.polygon(P([(0.13, -0.78), (0.19, -0.75), (0.22, -0.44), (0.16, -0.44), (0.14, -0.66)]), fill=255)
        d.polygon(P([(-0.14, -0.43), (-0.01, -0.43), (-0.03, 0), (-0.12, 0)]), fill=255)
        d.polygon(P([(0.14, -0.43), (0.01, -0.43), (0.03, 0), (0.12, 0)]), fill=255)
    return fn


def zombie(x, feet, h, facing=-1):
    """Side view, hunched, arms reaching; facing=-1 looks left."""
    def P(pts):
        return [(x + facing * -px * h, feet + py * h) for px, py in pts]

    def fn(d):
        hx = x + facing * -(-0.12) * h
        d.ellipse([hx - 0.075 * h, feet - 0.92 * h, hx + 0.075 * h, feet - 0.77 * h], fill=255)
        d.polygon(P([(-0.07, -0.80), (0.10, -0.77), (0.13, -0.45), (-0.05, -0.43)]), fill=255)
        d.polygon(P([(-0.05, -0.78), (-0.42, -0.70), (-0.43, -0.64), (-0.05, -0.69)]), fill=255)
        d.polygon(P([(0.00, -0.74), (-0.36, -0.62), (-0.37, -0.56), (0.00, -0.65)]), fill=255)
        d.polygon(P([(-0.05, -0.45), (0.04, -0.45), (-0.07, 0), (-0.16, 0)]), fill=255)
        d.polygon(P([(0.03, -0.45), (0.12, -0.45), (0.17, 0), (0.08, 0)]), fill=255)
    return fn


def variant_eye():
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    cx, cy = S / 2, S * 0.43
    for i, r in enumerate((0.30, 0.38, 0.46)):
        shade = (200 - i * 55,) * 3
        dashed_arc(d, cx, cy, r * S, 0, 360, 9 - i, 5 + i, shade, int(S * 0.012))
    w, h = S * 0.24, S * 0.13
    up = [(cx + w * t / 40, cy - h * (1 - (t / 40) ** 2)) for t in range(-40, 41)]
    lo = [(cx + w * t / 40, cy + h * (1 - (t / 40) ** 2)) for t in range(40, -41, -1)]
    d.line(up + lo + [up[0]], fill=WHITE, width=int(S * 0.026), joint="curve")
    d.ellipse([cx - S * 0.075, cy - S * 0.075, cx + S * 0.075, cy + S * 0.075], outline=WHITE, width=int(S * 0.024))
    d.line([(cx - S * 0.25, cy + S * 0.20), (cx + S * 0.25, cy - S * 0.20)], fill="black", width=int(S * 0.075))
    d.line([(cx - S * 0.25, cy + S * 0.20), (cx + S * 0.25, cy - S * 0.20)], fill=RED, width=int(S * 0.036))
    title(d, "TOTAL", S * 0.76, int(S * 0.095))
    title(d, "BLINDNESS", S * 0.87, int(S * 0.075), spacing=0.10)
    return img


def variant_sonar():
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    floor = S * 0.70
    dashed_line(d, (S * 0.06, floor), (S * 0.94, floor), S * 0.03, S * 0.02, DIM, int(S * 0.008))
    px, ph = S * 0.24, S * 0.46
    shape_layer(img, person(px, floor, ph), LIGHT, WHITE, int(S * 0.006))
    d = ImageDraw.Draw(img)
    hy = floor - ph * 0.88
    for i, r in enumerate((0.16, 0.27, 0.38, 0.49)):
        shade = (236 - i * 40,) * 3
        dashed_arc(d, px, hy, r * S, -38, 38, 7, 4, shade, int(S * 0.016))
    shape_layer(img, zombie(S * 0.80, floor, S * 0.44), GRAY, RED, int(S * 0.010))
    d = ImageDraw.Draw(img)
    title(d, "TOTAL", S * 0.755, int(S * 0.095))
    title(d, "BLINDNESS", S * 0.865, int(S * 0.075), spacing=0.10)
    return img


def iso(x, y, z, cx, cy, u):
    return (cx + (x - y) * math.cos(math.pi / 6) * u, cy + (x + y) * math.sin(math.pi / 6) * u - z * u)


def variant_room():
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    cx, cy, u = S / 2, S * 0.30, S * 0.50
    P = lambda x, y, z: iso(x, y, z, cx, cy, u)
    H = 0.55
    lw = int(S * 0.012)
    for k in range(1, 4):           # wall planks
        z = H * k / 4
        d.line([P(0, 1.15, z), P(0, 0, z), P(1.15, 0, z)], fill=DIM, width=int(S * 0.005))
    d.line([P(0, 1.15, H), P(0, 0, H), P(1.15, 0, H)], fill=WHITE, width=lw)
    d.line([P(0, 0, 0), P(0, 0, H)], fill=WHITE, width=lw)
    d.line([P(0, 1.15, 0), P(0, 1.15, H)], fill=WHITE, width=lw)
    d.line([P(1.15, 0, 0), P(1.15, 0, H)], fill=WHITE, width=lw)
    d.line([P(0, 1.15, 0), P(0, 0, 0), P(1.15, 0, 0)], fill=WHITE, width=lw)
    # window on the left wall, door on the right wall
    d.line([P(0, 0.30, 0.20), P(0, 0.30, 0.45), P(0, 0.62, 0.45), P(0, 0.62, 0.20), P(0, 0.30, 0.20)], fill=WHITE, width=lw)
    d.line([P(0, 0.46, 0.20), P(0, 0.46, 0.45)], fill=WHITE, width=int(S * 0.006))
    d.line([P(0.62, 0, 0), P(0.62, 0, 0.42), P(0.90, 0, 0.42), P(0.90, 0, 0)], fill=WHITE, width=lw)
    # table
    t = [P(0.35, 0.72, 0.16), P(0.62, 0.72, 0.16), P(0.62, 0.95, 0.16), P(0.35, 0.95, 0.16)]
    d.line(t + [t[0]], fill=WHITE, width=lw)
    for (a, b) in ((0.37, 0.74), (0.60, 0.74), (0.60, 0.93), (0.37, 0.93)):
        d.line([P(a, b, 0.16), P(a, b, 0)], fill=WHITE, width=int(S * 0.008))
    fx, fy = P(0.62, 0.62, 0)
    rx = S * 0.42
    dashed_ellipse(d, fx, fy, rx, rx * 0.5, 34, (150, 150, 150), int(S * 0.010))
    dashed_ellipse(d, fx, fy, rx * 0.66, rx * 0.33, 26, (215, 215, 215), int(S * 0.012))
    zx, zy = P(0.80, 0.08, 0)
    shape_layer(img, zombie(zx, zy, S * 0.25, facing=-1), GRAY, RED, int(S * 0.008))
    shape_layer(img, person(fx, fy, S * 0.30), LIGHT, WHITE, int(S * 0.005))
    d = ImageDraw.Draw(img)
    title(d, "TOTAL BLINDNESS", S * 0.885, int(S * 0.072), spacing=0.06)
    return img


def down(img, size):
    return img.resize((size, size), Image.LANCZOS)


EYE_CX, EYE_CY = S / 2, S * 0.40
EYE_W, EYE_H = S * 0.38, S * 0.23
U = S * 0.28


def almond(cx, cy, w, h, n=120):
    up = [(cx + w * t, cy - h * (1 - t * t)) for t in (i / n * 2 - 1 for i in range(n + 1))]
    lo = [(cx + w * t, cy + h * (1 - t * t)) for t in (1 - i / n * 2 for i in range(1, n))]
    return up + lo


def dashed_poly(d, pts, dash, gap, fill, width):
    pts = pts + [pts[0]]
    on, left, cur = True, dash, [pts[0]]
    for a, b in zip(pts, pts[1:]):
        seg = math.dist(a, b)
        pos = 0.0
        while seg - pos > left:
            pos += left
            p = (a[0] + (b[0] - a[0]) * pos / seg, a[1] + (b[1] - a[1]) * pos / seg)
            if on:
                cur.append(p)
                d.line(cur, fill=fill, width=width, joint="curve")
            cur = [p]
            on = not on
            left = dash if on else gap
        left -= seg - pos
        if on:
            cur.append(b)
    if on and len(cur) > 1:
        d.line(cur, fill=fill, width=width, joint="curve")


def room_scene(pcx, pmid, u, bright=1.0, wall=1.3, fig=None):
    """C's room, scaled so the own character's middle is at (pcx, pmid). Returns an RGB layer."""
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    c = lambda col: tuple(int(v * bright) for v in col)
    cf = (lambda col: tuple(int(v * fig) for v in col)) if fig is not None else c
    ph, zh = 0.66 * u, 0.56 * u
    feet = pmid + ph / 2
    cx, cy = pcx, feet - 0.62 * u
    P = lambda x, y, z: iso(x, y, z, cx, cy, u)
    H, lw = 0.55, int(S * 0.010)
    for k in range(1, 4):
        z = H * k / 4
        d.line([P(0, wall, z), P(0, 0, z), P(wall, 0, z)], fill=c(DIM), width=int(S * 0.005))
    d.line([P(0, wall, H), P(0, 0, H), P(wall, 0, H)], fill=c(WHITE), width=lw)
    d.line([P(0, 0, 0), P(0, 0, H)], fill=c(WHITE), width=lw)
    d.line([P(0, wall, 0), P(0, 0, 0), P(wall, 0, 0)], fill=c(WHITE), width=lw)
    d.line([P(0, 0.30, 0.20), P(0, 0.30, 0.45), P(0, 0.62, 0.45), P(0, 0.62, 0.20), P(0, 0.30, 0.20)], fill=c(WHITE), width=lw)
    d.line([P(0, 0.46, 0.20), P(0, 0.46, 0.45)], fill=c(WHITE), width=int(S * 0.006))
    d.line([P(0.66, 0, 0), P(0.66, 0, 0.42), P(0.94, 0, 0.42), P(0.94, 0, 0)], fill=c(WHITE), width=lw)
    t = [P(0.30, 0.80, 0.16), P(0.55, 0.80, 0.16), P(0.55, 1.02, 0.16), P(0.30, 1.02, 0.16)]
    d.line(t + [t[0]], fill=c(WHITE), width=lw)
    for (a, b) in ((0.32, 0.82), (0.53, 0.82), (0.53, 1.00), (0.32, 1.00)):
        d.line([P(a, b, 0.16), P(a, b, 0)], fill=c(WHITE), width=int(S * 0.007))
    fx, fy = P(0.62, 0.62, 0)
    rx = u * 0.95
    dashed_ellipse(d, fx, fy, rx, rx * 0.5, 34, c((150, 150, 150)), int(S * 0.009))
    dashed_ellipse(d, fx, fy, rx * 0.62, rx * 0.31, 24, c((215, 215, 215)), int(S * 0.011))
    if wall > 1.5:
        dashed_ellipse(d, fx, fy, rx * 1.7, rx * 0.85, 52, c((120, 120, 120)), int(S * 0.008))
    zx, zy = P(0.92, 0.10, 0)
    shape_layer(img, zombie(zx, zy, zh, facing=-1), cf(GRAY), cf(RED), int(S * 0.007))
    shape_layer(img, person(fx, fy, ph), cf(LIGHT), cf(WHITE), int(S * 0.005))
    return img


def mask_of(draw_fn):
    m = Image.new("L", (S, S), 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def two_line_title(img):
    d = ImageDraw.Draw(img)
    title(d, "TOTAL", S * 0.76, int(S * 0.095))
    title(d, "BLINDNESS", S * 0.87, int(S * 0.075), spacing=0.10)


def variant_eye_window():
    """D: the room only inside the eye; the eye's outline echoes outward like A's rings."""
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    for k, shade in ((1.24, 90), (1.12, 160)):
        dashed_poly(d, almond(EYE_CX, EYE_CY, EYE_W * k, EYE_H * k), S * 0.028, S * 0.018, (shade,) * 3, int(S * 0.011))
    eye = almond(EYE_CX, EYE_CY, EYE_W, EYE_H)
    img.paste(room_scene(EYE_CX, EYE_CY, U), (0, 0), mask_of(lambda m: m.polygon(eye, fill=255)))
    d = ImageDraw.Draw(img)
    d.line(eye + [eye[0], eye[1]], fill=WHITE, width=int(S * 0.024), joint="curve")
    two_line_title(img)
    return img


def variant_eye_reveal():
    """E: the room everywhere, faint like memory; full brightness only inside the eye."""
    img = room_scene(EYE_CX, EYE_CY, U, bright=0.45, wall=2.4)
    eye = almond(EYE_CX, EYE_CY, EYE_W, EYE_H)
    img.paste(room_scene(EYE_CX, EYE_CY, U, wall=2.4), (0, 0), mask_of(lambda m: m.polygon(eye, fill=255)))
    d = ImageDraw.Draw(img)
    d.line(eye + [eye[0], eye[1]], fill=WHITE, width=int(S * 0.024), joint="curve")
    d.rectangle([0, S * 0.72, S, S], fill="black")
    two_line_title(img)
    return img


def variant_badge():
    """F: the room in a round window, A's dashed rings around it, A's red slash only on the rings."""
    img = Image.new("RGB", (S, S), "black")
    d = ImageDraw.Draw(img)
    cx, cy, r = EYE_CX, EYE_CY, S * 0.25
    for i, rr in enumerate((0.30, 0.355)):
        dashed_arc(d, cx, cy, rr * S, 0, 360, 8 - i, 5 + i, (200 - i * 70,) * 3, int(S * 0.012))
    a, b = (cx - S * 0.27, cy + S * 0.27), (cx + S * 0.27, cy - S * 0.27)
    d.line([a, b], fill="black", width=int(S * 0.075))
    d.line([a, b], fill=RED, width=int(S * 0.036))
    img.paste(room_scene(cx, cy, U * 0.92), (0, 0), mask_of(lambda m: m.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=WHITE, width=int(S * 0.022))
    two_line_title(img)
    return img



BLACK = (0, 0, 0)
CX, CY = S / 2, S * 0.28
W_, H_ = S * 0.25, S * 0.125
LW = int(S * 0.026)


def lid_factor(t):
    return 1.16 + 0.12 * (0.5 + 0.5 * t)


def melted_almond(n=160):
    up = [(CX + W_ * t, CY - H_ * (1 - t * t)) for t in (i / n * 2 - 1 for i in range(n + 1))]
    lo = [(CX + W_ * t, CY + H_ * (1 - t * t) * lid_factor(t)) for t in (1 - i / n * 2 for i in range(1, n))]
    return up, lo


def lower_lid_y(x):
    t = (x - CX) / W_
    return CY + H_ * (1 - t * t) * lid_factor(t)



# (position along the lid, length, stem width); only where the lid is fairly flat, none over the character
DRIPS = ((-0.56, 0.10, 0.62), (-0.33, 0.20, 0.72), (0.30, 0.06, 0.56), (0.50, 0.14, 0.66))


def lid_and_drips(d):
    up, lo = melted_almond()
    d.line(up + lo + [up[0], up[1]], fill=255, width=LW, joint="curve")
    for dx, L, wf in DRIPS:
        drip(d, CX + dx * W_, L * S, LW * wf)


def iris(d):
    r = S * 0.072
    d.ellipse([CX - r, CY - r, CX + r, CY + r], outline=255, width=int(LW * 0.9))


SLASH_A = (CX - S * 0.25, CY + S * 0.185)
SLASH_B = (CX + S * 0.25, CY - S * 0.185)
SLASH_W = int(S * 0.034)


def slash_red(d):
    w = SLASH_W
    d.line([SLASH_A, SLASH_B], fill=255, width=w)
    for (px, py) in (SLASH_A, SLASH_B):
        d.ellipse([px - w / 2, py - w / 2, px + w / 2, py + w / 2], fill=255)
    x, L, wd = SLASH_A[0] + w * 0.05, S * 0.11, w * 0.78
    top = SLASH_A[1]
    A, tau = 0.9 * wd, 0.5 * wd
    hw = lambda s: wd / 2 * (1 - 0.22 * s / L) + A * math.exp(-s / tau)
    left = [(x - hw(L * i / 120), top + L * i / 120) for i in range(121)]
    r = hw(L)
    tip = [(x - r * math.cos(math.pi * k / 40), top + L + r * math.sin(math.pi * k / 40)) for k in range(1, 40)]
    right = [(x + hw(L * i / 120), top + L * i / 120) for i in range(120, -1, -1)]
    d.polygon(left + tip + right, fill=255)


def closing(m, sigma):
    """Morphological closing with a round brush: concave corners get a fillet of about sigma, nothing bulges."""
    m = m.filter(ImageFilter.GaussianBlur(sigma)).point(lambda v: 255 if v > 40 else 0)
    return m.filter(ImageFilter.GaussianBlur(sigma)).point(lambda v: 255 if v > 215 else 0)


def put(img, mask, fill, ring):
    grown = mask.filter(ImageFilter.GaussianBlur(ring)).point(lambda v: 255 if v > 30 else 0)
    img.paste(Image.new("RGB", img.size, BLACK), (0, 0), grown)
    img.paste(Image.new("RGB", img.size, fill), (0, 0), mask)


def eye_white(d):
    lid_and_drips(d)
    iris(d)


def drip_eye():
    u = S * 0.38
    img = room_scene(CX, S * 0.72 - 0.33 * u, u, bright=0.30, wall=1.9, fig=0.55)
    # a soft dark halo, so the background never competes with the eye
    up, lo = melted_almond()
    halo = Image.new("L", (S, S), 0)
    hd = ImageDraw.Draw(halo)
    hd.polygon(up + lo, fill=255)
    eye_white(hd)
    halo = halo.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(70)).point(lambda v: int(min(255, v * 1.6) * 0.92))
    img.paste(Image.new("RGB", (S, S), BLACK), (0, 0), halo)
    ImageDraw.Draw(img).polygon(up + lo, fill=BLACK)
    m = Image.new("L", (S, S), 0)
    lid_and_drips(ImageDraw.Draw(m))
    m = closing(m, 26)
    iris(ImageDraw.Draw(m))
    put(img, m, WHITE, 12)
    m = Image.new("L", (S, S), 0)
    slash_red(ImageDraw.Draw(m))
    put(img, closing(m, 20), RED, 14)
    band = Image.new("L", (S, S), 0)
    bd = ImageDraw.Draw(band)
    y0, y1 = int(S * 0.715), int(S * 0.785)
    for y in range(y0, y1):
        bd.line([(0, y), (S, y)], fill=int(255 * (y - y0) / (y1 - y0)))
    bd.rectangle([0, y1, S, S], fill=255)
    img.paste(Image.new("RGB", (S, S), BLACK), (0, 0), band)
    two_line_title(img)
    return img



def quad(p0, p1, p2, t):
    return ((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
            (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])


def tapered(d, p0, p1, p2, w0, steps=80, power=1.15):
    """A curved thorn: width w0 at p0, a sharp point at p2."""
    pts = [quad(p0, p1, p2, i / steps) for i in range(steps + 1)]
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        a, b = pts[min(i + 1, steps)], pts[max(i - 1, 0)]
        tx, ty = a[0] - b[0], a[1] - b[1]
        L = math.hypot(tx, ty) or 1
        nx, ny = -ty / L, tx / L
        hw = w0 / 2 * (1 - i / steps) ** power
        left.append((x + nx * hw, y + ny * hw))
        right.append((x - nx * hw, y - ny * hw))
    d.polygon(left + right[::-1], fill=255)


def upper_lid(t):
    return (CX + W_ * t, CY - H_ * (1 - t * t))


LASH_T = (-0.88, -0.67, -0.45, -0.22, 0.0, 0.22, 0.45, 0.67, 0.88)


def lashes(d):
    for t in LASH_T:
        bx, by = upper_lid(t)
        tx, ty = W_, 2 * H_ * t
        L = math.hypot(tx, ty)
        nx, ny = ty / L, -tx / L                     # outward normal of the upper lid
        dx, dy = nx + 0.55 * t, ny
        n = math.hypot(dx, dy)
        dx, dy = dx / n, dy / n
        length = S * (0.050 + 0.055 * abs(t) ** 1.4)
        base = (bx + nx * LW * 0.2, by + ny * LW * 0.2)
        p1 = (base[0] + dx * length * 0.55, base[1] + dy * length * 0.55)
        p2 = (base[0] + dx * length + 0.45 * t * length, base[1] + dy * length + 0.18 * length)
        tapered(d, base, p1, p2, LW * 0.46)


def wings(d):
    for sg in (-1, 1):
        cx, cy = CX + sg * W_, CY
        tapered(d, (cx - sg * LW * 0.8, cy), (cx + sg * S * 0.055, cy + S * 0.004),
                (cx + sg * S * 0.115, cy - S * 0.045), LW * 1.0, power=1.3)


def crisp_outline(d):
    up, lo = melted_almond()
    d.line(up + lo + [up[0], up[1]], fill=255, width=LW, joint="curve")


def veins(d, rng):
    def branch(x, y, ang, length, w, depth):
        pts = [(x, y)]
        for _ in range(9):
            ang += rng.uniform(-0.28, 0.28)
            x += math.cos(ang) * length / 9
            y += math.sin(ang) * length / 9
            pts.append((x, y))
        d.line(pts, fill=255, width=max(3, int(w)), joint="curve")
        if depth > 0:
            for da in (-0.55, 0.5):
                branch(x, y, ang + da + rng.uniform(-0.2, 0.2), length * 0.62, w * 0.66, depth - 1)
    for sg in (-1, 1):
        for a in (-0.32, 0.02, 0.36):
            ang = (0.0 if sg < 0 else math.pi) + (a if sg < 0 else -a)
            branch(CX + sg * W_ * 0.86, CY + S * 0.004, ang, S * 0.075, S * 0.0075, 2)
    for dx in (-0.45, -0.05, 0.40):
        x = CX + dx * W_
        branch(x, lower_lid_y(x) - LW * 0.4, -math.pi / 2 + rng.uniform(-0.3, 0.3), S * 0.05, S * 0.0065, 2)


def milky_iris(img):
    r = int(S * 0.086)
    box = Image.new("RGB", (2 * r, 2 * r), BLACK)
    m = Image.new("L", (2 * r, 2 * r), 0)
    px, pm = box.load(), m.load()
    for j in range(2 * r):
        for i in range(2 * r):
            dx, dy = i - r + 0.5, j - r + 0.5
            q = math.hypot(dx, dy) / r
            if q > 1:
                continue
            th = math.atan2(dy, dx)
            streak = 0.5 + 0.5 * math.sin(th * 23) * math.sin(th * 7 + 1.3)
            v = 214 - 78 * q ** 2.2 - 26 * streak * q
            if q < 0.34:
                v += 22 * (1 - q / 0.34)
            if q > 0.84:
                v *= 0.25 + 0.75 * (1 - (q - 0.84) / 0.16) ** 2
            v = int(max(0, min(255, v)))
            px[i, j] = (v, v, min(255, v + 6))
            pm[i, j] = 255
    img.paste(box, (int(CX - r), int(CY - r)), m)
    return r


SLASH_B2 = (CX + S * 0.285, CY - S * 0.21)



def gothic_eye(title_font=None, bare=False, title=True):
    """The final icon. bare: the eye alone on black (small icons); title=False: no title (wide layouts)."""
    u = S * 0.38
    img = Image.new("RGB", (S, S), "black") if bare else room_scene(CX, S * 0.72 - 0.33 * u, u, bright=0.28, wall=1.9, fig=0.52)
    up, lo = melted_almond()
    almond_m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(almond_m).polygon(up + lo, fill=255)
    # halo round everything the eye is made of
    halo = almond_m.copy()
    hd = ImageDraw.Draw(halo)
    lid_and_drips(hd); lashes(hd); wings(hd)
    halo = halo.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(70)).point(lambda v: int(min(255, v * 1.6) * 0.94))
    img.paste(Image.new("RGB", (S, S), BLACK), (0, 0), halo)
    img.paste(Image.new("RGB", (S, S), BLACK), (0, 0), almond_m)
    # veins inside the eye only
    vm = Image.new("L", (S, S), 0)
    veins(ImageDraw.Draw(vm), random.Random(7))
    vm = ImageChops.multiply(vm, almond_m)
    img.paste(Image.new("RGB", (S, S), (150, 16, 16)), (0, 0), vm)
    r = milky_iris(img)
    # white: crisp corners and lashes; the drips' joins rounded, but only round the drips
    soft = Image.new("L", (S, S), 0)
    lid_and_drips(ImageDraw.Draw(soft))
    soft = closing(soft, 16)
    region = Image.new("L", (S, S), 0)
    ImageDraw.Draw(region).rectangle([CX - 0.80 * W_, CY + H_ * 0.2, CX + 0.80 * W_, S], fill=255)
    crisp = Image.new("L", (S, S), 0)
    cd = ImageDraw.Draw(crisp)
    crisp_outline(cd); lashes(cd); wings(cd)
    white = ImageChops.lighter(ImageChops.multiply(soft, region), closing(crisp, 6))
    wd = ImageDraw.Draw(white)
    wd.ellipse([CX - r, CY - r, CX + r, CY + r], outline=255, width=int(LW * 0.35))
    put(img, white, WHITE, 12)
    m = Image.new("L", (S, S), 0)
    blade(ImageDraw.Draw(m))
    put(img, closing(m, 20), RED, 14)
    if bare:
        return img
    band = Image.new("L", (S, S), 0)
    bd = ImageDraw.Draw(band)
    y0, y1 = int(S * 0.715), int(S * 0.785)
    for y in range(y0, y1):
        bd.line([(0, y), (S, y)], fill=int(255 * (y - y0) / (y1 - y0)))
    bd.rectangle([0, y1, S, S], fill=255)
    img.paste(Image.new("RGB", (S, S), BLACK), (0, 0), band)
    if not title:
        return img
    d = ImageDraw.Draw(img)
    if title_font:
        f1, f2 = ImageFont.truetype(title_font, int(S * 0.115)), ImageFont.truetype(title_font, int(S * 0.092))
        for text, f, y in (("TOTAL", f1, S * 0.745), ("BLINDNESS", f2, S * 0.858)):
            w = d.textlength(text, font=f)
            d.text(((S - w) / 2, y), text, font=f, fill=WHITE)
    else:
        two_line_title(img)
    return img



def run(d, x, top, L, wd, r, neck=0.42, flare=1.5, fillet=1.25):
    """A drip from `top` (inside the lid line): a wide soft fillet where the liquid leaves the lid, a stem that
    tapers smoothly to a thin thread, then a smoothstep swell (no corner) into a round drop of radius r."""
    A, tau = flare * wd, fillet * wd
    n = neck * wd

    def taper(s):
        return n / 2 + (wd / 2 - n / 2) * (1 - min(s, L) / L) ** 1.6 + A * math.exp(-s / tau)

    s_sw = max(0.35 * L, L - 2.0 * r)

    def hw(s):
        if s <= s_sw:
            return taper(s)
        u = (s - s_sw) / (L - s_sw)
        return taper(s) + (r - taper(L)) * u * u * (3 - 2 * u)

    left, right = [], []
    s = 0.0
    while s <= L:
        w = hw(s)
        left.append((x - w, top + s))
        right.append((x + w, top + s))
        s += 2
    cap = [(x - r * math.cos(math.pi * k / 60), top + L + 1.12 * r * math.sin(math.pi * k / 60)) for k in range(1, 60)]
    d.polygon(left + cap + right[::-1], fill=255)


def drip(d, x, L, wd):
    run(d, x, lower_lid_y(x) + LW / 2 - LW * 0.35, L, wd, wd * 0.95)


# (position along the lid, length, stem width at the top): about a third shorter than G5
DRIPS = ((-0.60, 0.10, 0.70), (-0.30, 0.17, 0.78), (0.34, 0.075, 0.64), (0.57, 0.13, 0.72))


def blade(d):
    A, B, Wd = SLASH_A, SLASH_B2, SLASH_W * 1.1
    ux, uy = B[0] - A[0], B[1] - A[1]
    L = math.hypot(ux, uy)
    ux, uy = ux / L, uy / L
    nx, ny = -uy, ux
    left, right = [], []
    for i in range(241):
        t = i / 240
        hw = Wd / 2 * max(0.0, 1 - t ** 2.6) ** 0.75
        x, y = A[0] + ux * L * t, A[1] + uy * L * t
        left.append((x + nx * hw, y + ny * hw))
        right.append((x - nx * hw, y - ny * hw))
    d.polygon(left + right[::-1], fill=255)
    d.ellipse([A[0] - Wd / 2, A[1] - Wd / 2, A[0] + Wd / 2, A[1] + Wd / 2], fill=255)
    run(d, A[0] + Wd * 0.05, A[1] + Wd * 0.22, S * 0.11, Wd * 0.62, Wd * 0.60, flare=1.3, fillet=1.2)


def fade_right(img, start, end):
    """Fade the right edge of a square to black, so it sits on a black canvas without a seam."""
    w, h = img.size
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    for x in range(start, w):
        d.line([(x, 0), (x, h)], fill=int(255 * min(1.0, (x - start) / (end - start))))
    out = img.copy()
    out.paste(Image.new("RGB", (w, h), "black"), (0, 0), m)
    return out


def social_preview(art):
    """1280x640 for GitHub's social preview and the README header: the picture left, the name right."""
    wide = Image.new("RGB", (1280, 640), "black")
    wide.paste(fade_right(art.resize((640, 640), Image.LANCZOS), 520, 640), (0, 70))   # its empty bottom falls off
    d = ImageDraw.Draw(wide)
    x = 660
    d.text((x, 140), "TOTAL", font=font(104), fill=WHITE)
    d.text((x, 252), "BLINDNESS", font=font(80), fill=WHITE)
    lines = ("A blind trait for Project Zomboid, Build 42.", "The world goes dark.", "You find your way by sound.")
    size = 28
    while True:
        try:
            sub = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", size)
        except OSError:
            sub = font(size)
        if max(d.textlength(t, font=sub) for t in lines) <= 1280 - x - 44 or size <= 16:
            break
        size -= 1
    for k, line in enumerate(lines):
        d.text((x + 4, 384 + k * int(size * 1.55)), line, font=sub, fill=(170, 170, 170))
    return wide


def main():
    art_dir = os.path.join(ROOT, "docs", "art")
    mod_dir = os.path.join(ROOT, "Contents", "mods", "TotalBlindness", "42")
    os.makedirs(art_dir, exist_ok=True)
    full = gothic_eye()
    full.save(os.path.join(art_dir, "icon-master-2048.png"))
    icon512 = full.resize((512, 512), Image.LANCZOS)
    icon512.save(os.path.join(art_dir, "icon-512.png"))
    icon512.save(os.path.join(ROOT, "preview.png"))            # Steam Workshop preview
    icon512.save(os.path.join(mod_dir, "poster.png"))          # in-game mod list poster
    small = gothic_eye(bare=True).crop((int(S * 0.10), 0, int(S * 0.90), int(S * 0.80)))
    for s in (128, 64, 32):
        small.resize((s, s), Image.LANCZOS).save(os.path.join(art_dir, f"icon-small-{s}.png"))
    small.resize((32, 32), Image.LANCZOS).save(os.path.join(mod_dir, "icon.png"))   # mod.info icon=
    social_preview(gothic_eye(title=False)).save(os.path.join(art_dir, "social-preview-1280x640.png"))
    print("ok")


if __name__ == "__main__":
    main()
