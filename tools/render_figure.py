#!/usr/bin/env python3
"""Renders a Project Zomboid character from the installed game's own model in black and white, with an outline,
as the isometric camera shows it: a sprite for concept screens (docs/concept/) and the figure sprites of design D10.

The body (media/models_X/Skinned/MaleBody.x) is skinned to a pose of a vanilla animation (media/anims_X); clothes
that are textures in the game (a T-shirt, a shirt, shoes) are laid over the skin texture, and clothes that are
meshes (trousers, hair) are skinned to the same pose. Each pixel's colour becomes its brightness, lit from above the
camera; around the figure an outline is drawn. Pure Python: no image libraries.

The projection is the game's at zoom 1 with 2x tiles: a tile along x is (64, 32) px, along y (-64, 32) px, a level
192 px up; a level is 2.449 tiles high (the camera looks down at 30 degrees). The figure stands 0.72 levels tall, as
the mod's figures do. The feet are at the sprite's anchor (its middle, 85 % down).

Usage:
    python3 tools/render_figure.py OUT.png --anim Bob/Bob_Walk --phase 0.25 --facing 1,0 \\
        [--skin MaleBody01] [--shirt Shirt_Tshirt_Textures/TShirt_White] [--shoes Shoes_Socks_Textres/BlackShoes] \\
        [--trousers Denim] [--hair CrewCut:0.35] [--outline 1,0.5,0.44] [--zoom 1] [--size 220x260]
"""
import argparse
import math
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xmodel  # noqa: E402

MEDIA = xmodel.GAME_MEDIA
TILES_PER_LEVEL = 2.449
HEIGHT_LEVELS = 0.72


# PNG -------------------------------------------------------------------------------------------------------------

def read_png(path):
    """8-bit RGB/RGBA/grey (+alpha) or 1-8-bit palette PNG, not interlaced -> (w, h, rgba bytes)."""
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(path + ": not a PNG")
    p, idat, palette, trns = 8, b"", None, None
    w = h = depth = ctype = 0
    while p < len(data):
        n, kind = struct.unpack(">I4s", data[p:p + 8])
        chunk = data[p + 8:p + 8 + n]
        p += 12 + n
        if kind == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
            if interlace or (depth != 8 and not (ctype == 3 and depth in (1, 2, 4))):
                raise ValueError(path + ": only 8-bit (or 1-4-bit palette), non-interlaced PNGs")
        elif kind == b"PLTE":
            palette = chunk
        elif kind == b"tRNS":
            trns = chunk
        elif kind == b"IDAT":
            idat += chunk
        elif kind == b"IEND":
            break
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    raw = zlib.decompress(idat)
    stride = (w * channels * depth + 7) // 8
    out = bytearray(stride * h)
    prev = bytearray(stride)
    q = 0
    pixel = max(1, channels * depth // 8)
    for y in range(h):
        f = raw[q]
        line = bytearray(raw[q + 1:q + 1 + stride])
        q += 1 + stride
        channels_for_filter = pixel
        bpp = channels_for_filter
        if f == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 255
        elif f == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif f == 3:
            for i in range(stride):
                left = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 255
        elif f == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        out[y * stride:(y + 1) * stride] = line
        prev = line
    if depth < 8:  # unpack palette indices to one byte each
        packed, out = out, bytearray(w * h)
        per = 8 // depth
        mask = (1 << depth) - 1
        for y in range(h):
            for x in range(w):
                byte = packed[y * stride + x // per]
                out[y * w + x] = (byte >> (8 - depth * (x % per + 1))) & mask
    rgba = bytearray(w * h * 4)
    for i in range(w * h):
        if ctype == 6:
            rgba[i * 4:i * 4 + 4] = out[i * 4:i * 4 + 4]
        elif ctype == 2:
            rgba[i * 4:i * 4 + 3] = out[i * 3:i * 3 + 3]
            rgba[i * 4 + 3] = 255
        elif ctype == 0:
            rgba[i * 4:i * 4 + 3] = bytes([out[i]] * 3)
            rgba[i * 4 + 3] = 255
        elif ctype == 4:
            rgba[i * 4:i * 4 + 3] = bytes([out[i * 2]] * 3)
            rgba[i * 4 + 3] = out[i * 2 + 1]
        else:
            k = out[i]
            rgba[i * 4:i * 4 + 3] = palette[k * 3:k * 3 + 3]
            rgba[i * 4 + 3] = trns[k] if trns is not None and k < len(trns) else 255
    return w, h, rgba


def write_png(path, w, h, rgba):
    raw = b"".join(b"\x00" + bytes(rgba[y * w * 4:(y + 1) * w * 4]) for y in range(h))

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Texture:
    def __init__(self, path, tint=None):
        self.w, self.h, self.rgba = read_png(path)
        if tint is not None:
            for i in range(self.w * self.h):
                for k in range(3):
                    self.rgba[i * 4 + k] = int(self.rgba[i * 4 + k] * tint[k])

    def over(self, other):
        """Lays `other` (same layout, any size) over this texture, by its alpha."""
        for y in range(self.h):
            oy = y * other.h // self.h
            for x in range(self.w):
                ox = x * other.w // self.w
                j = (oy * other.w + ox) * 4
                a = other.rgba[j + 3] / 255
                if a > 0:
                    i = (y * self.w + x) * 4
                    for k in range(3):
                        self.rgba[i + k] = int(self.rgba[i + k] * (1 - a) + other.rgba[j + k] * a)
        return self

    def brightness(self, u, v):
        x = min(self.w - 1, max(0, int(u * self.w)))
        y = min(self.h - 1, max(0, int(v * self.h)))
        i = (y * self.w + x) * 4
        r, g, b, a = self.rgba[i:i + 4]
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255, a / 255


# Posing ----------------------------------------------------------------------------------------------------------

def mat_mul(a, b):
    return [sum(a[r * 4 + k] * b[k * 4 + c] for k in range(4)) for r in range(4) for c in range(4)]


def quat_matrix(w, x, y, z):
    # The .x keys hold the conjugate rotation: this is the transpose of D3DXMatrixRotationQuaternion.
    return [1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y), 0,
            2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x), 0,
            2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y), 0,
            0, 0, 0, 1]


def sample(keys, t):
    if t <= keys[0][0]:
        return keys[0][1:]
    for i in range(1, len(keys)):
        if keys[i][0] >= t:
            a, b = keys[i - 1], keys[i]
            u = (t - a[0]) / max(1, b[0] - a[0])
            va, vb = a[1:], b[1:]
            if len(va) == 4:
                if sum(p * q for p, q in zip(va, vb)) < 0:
                    vb = [-q for q in vb]
                v = [p + (q - p) * u for p, q in zip(va, vb)]
                n = math.sqrt(sum(c * c for c in v))
                return [c / n for c in v]
            return [p + (q - p) * u for p, q in zip(va, vb)]
    return keys[-1][1:]


def local_matrix(frame, track, t):
    if not track:
        return frame["matrix"]
    if "M" in track:
        return sample(track["M"], t)
    s = sample(track["S"], t) if "S" in track else [1, 1, 1]
    q = sample(track["R"], t) if "R" in track else [1, 0, 0, 0]
    tr = sample(track["T"], t) if "T" in track else frame["matrix"][12:15]
    m = quat_matrix(*q)
    for row in range(3):
        for col in range(3):
            m[row * 4 + col] *= s[row]
    m[12], m[13], m[14] = tr
    return m


def bone_worlds(model, tracks, t):
    frames = model["frames"]
    world = {}
    for i, f in enumerate(frames):
        local = local_matrix(f, tracks.get(f["name"]), t)
        world[i] = local if f["parent"] < 0 else mat_mul(local, world[f["parent"]])
    return {f["name"]: world[i] for i, f in enumerate(frames)}


def pinned(tracks):
    """The tracks with the root's (Bip01) travel over the ground taken out, its height kept: the game moves the
    character by that travel (its deferred movement) and draws the model where the character now stands. A stagger
    goes over a metre back; walking and idle clips keep the root in place anyway."""
    root = tracks.get("Bip01")
    if not root or "T" not in root:
        return tracks
    out = dict(tracks)
    out["Bip01"] = dict(root, T=[[k[0], 0.0, 0.0, k[3]] for k in root["T"]])
    return out


def skin(model, mesh, worlds):
    """Posed vertex positions of a mesh (model space, y up, facing +z)."""
    out = [[0.0, 0.0, 0.0] for _ in mesh["vertices"]]
    for s in mesh["skins"]:
        if s["bone"] not in worlds:
            continue
        m = mat_mul(s["offset"], worlds[s["bone"]])
        for vi, w in zip(s["indices"], s["weights"]):
            x, y, z = mesh["vertices"][vi]
            o = out[vi]
            o[0] += w * (x * m[0] + y * m[4] + z * m[8] + m[12])
            o[1] += w * (x * m[1] + y * m[5] + z * m[9] + m[13])
            o[2] += w * (x * m[2] + y * m[6] + z * m[10] + m[14])
    return out


# Rendering -------------------------------------------------------------------------------------------------------

class Canvas:
    def __init__(self, w, h, anchor_x, anchor_y, zoom):
        self.w, self.h = w, h
        self.ax, self.ay = anchor_x, anchor_y
        self.zoom = zoom
        self.depth = [1e9] * (w * h)
        self.gray = [0.0] * (w * h)
        self.alpha = [0.0] * (w * h)

    def project(self, wx, wy, height_tiles):
        z = self.zoom
        sx = self.ax + (wx - wy) * 64 / z
        sy = self.ay + (wx + wy) * 32 / z - height_tiles / TILES_PER_LEVEL * 192 / z
        # Distance into the screen along the camera's view (it looks down at 30 degrees towards -x, -y).
        depth = -0.612 * (wx + wy) - 0.5 * height_tiles
        return sx, sy, depth


LIGHT = (0.25, 0.45, 0.86)  # towards the light: from above, a little from the camera's left


def draw_mesh(canvas, points, normals, triangles, uvs, texture, facing, scale, flat=None):
    """flat: a grey for each vertex that replaces the texture (a triangle takes its first vertex's)."""
    fx, fy = facing
    n = math.hypot(fx, fy) or 1
    fx, fy = fx / n, fy / n
    rx, ry = -fy, fx  # the character's right, seen from above (y points south)

    def world(p):
        # model: -z forward (the toes point that way), +x the character's left, +y up
        return (-p[2] * fx - p[0] * rx) * scale, (-p[2] * fy - p[0] * ry) * scale, p[1] * scale

    proj = []
    for p in points:
        wx, wy, wh = world(p)
        proj.append(canvas.project(wx, wy, wh))
    lit = []
    lx, ly, lz = LIGHT
    for nv in normals:
        nx, ny, nz = world(nv)
        length = math.sqrt(nx * nx + ny * ny + nz * nz) or 1
        d = (nx * lx + ny * ly + nz * lz) / length
        lit.append(0.38 + 0.62 * max(0.0, d))
    w, h = canvas.w, canvas.h
    for a, b, c in triangles:
        (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = proj[a], proj[b], proj[c]
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9:
            continue
        minx, maxx = max(0, int(min(x0, x1, x2))), min(w - 1, int(max(x0, x1, x2)) + 1)
        miny, maxy = max(0, int(min(y0, y1, y2))), min(h - 1, int(max(y0, y1, y2)) + 1)
        ua, va = uvs[a]
        ub, vb = uvs[b]
        uc, vc = uvs[c]
        la, lb, lc = lit[a], lit[b], lit[c]
        for py in range(miny, maxy + 1):
            cy = py + 0.5
            for px in range(minx, maxx + 1):
                cx = px + 0.5
                l0 = ((y1 - y2) * (cx - x2) + (x2 - x1) * (cy - y2)) / den
                l1 = ((y2 - y0) * (cx - x2) + (x0 - x2) * (cy - y2)) / den
                l2 = 1 - l0 - l1
                if l0 < -1e-6 or l1 < -1e-6 or l2 < -1e-6:
                    continue
                depth = l0 * z0 + l1 * z1 + l2 * z2
                k = py * w + px
                if depth >= canvas.depth[k]:
                    continue
                if flat is not None:
                    g = flat[a]
                else:
                    g, alpha = texture.brightness(l0 * ua + l1 * ub + l2 * uc, l0 * va + l1 * vb + l2 * vc)
                    if alpha < 0.5:
                        continue
                canvas.depth[k] = depth
                canvas.gray[k] = g * (l0 * la + l1 * lb + l2 * lc)
                canvas.alpha[k] = 1.0


# Body regions by the bone that moves a vertex most: clothes cover regions, so a region takes one tone.
REGIONS = (("Head", "head"), ("Neck", "head"), ("Spine", "torso"), ("Clavicle", "torso"), ("BackPack", "torso"),
           ("UpperArm", "upperarms"), ("Forearm", "forearms"), ("Hand", "hands"), ("Finger", "hands"),
           ("Pelvis", "hips"), ("Dress", "hips"), ("Thigh", "thighs"), ("Calf", "calves"), ("Foot", "feet"),
           ("Toe", "feet"))


def vertex_regions(mesh):
    best = [(0.0, "torso")] * len(mesh["vertices"])
    for s in mesh["skins"]:
        region = next((r for key, r in REGIONS if key in s["bone"]), "torso")
        for vi, w in zip(s["indices"], s["weights"]):
            if w > best[vi][0]:
                best[vi] = (w, region)
    return [r for _, r in best]


def vertex_normals(points, triangles):
    normals = [[0.0, 0.0, 0.0] for _ in points]
    for a, b, c in triangles:
        pa, pb, pc = points[a], points[b], points[c]
        ux, uy, uz = pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]
        vx, vy, vz = pc[0] - pa[0], pc[1] - pa[1], pc[2] - pa[2]
        n = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        for i in (a, b, c):
            for k in range(3):
                normals[i][k] += n[k]
    # .x meshes wind clockwise: the cross product points inwards
    return [[-v[0], -v[1], -v[2]] for v in normals]


def downsample(canvas, ss):
    """The canvas ss x ss pixels to one: (grey, coverage, w, h), the grey averaged over what the figure covers."""
    if ss == 1:
        return canvas.gray, [1.0 if a else 0.0 for a in canvas.alpha], canvas.w, canvas.h
    w, h = canvas.w // ss, canvas.h // ss
    total = [0.0] * (w * h)
    count = [0] * (w * h)
    cw = canvas.w
    for k, a in enumerate(canvas.alpha):
        if a:
            i = (k // cw // ss) * w + (k % cw) // ss
            if i < w * h:
                total[i] += canvas.gray[k]
                count[i] += 1
    n = ss * ss
    gray = [total[i] / count[i] if count[i] else 0.0 for i in range(w * h)]
    return gray, [count[i] / n for i in range(w * h)], w, h


def finish_pixels(gray, alpha, w, h, outline, width, levels, gap=0):
    """The figure in greys (alpha: how much of each pixel it covers) with an outline `width` px wide around it,
    `gap` px off it; returns rgba bytes. Edges blend into the outline, or into the clear gap when there is one."""
    lo, hi = levels
    rgba = bytearray(w * h * 4)
    inside = [a >= 0.5 for a in alpha]
    reach = gap + width
    # Distance from each outside pixel to the figure, up to `reach` (+1 for a soft outer edge): the nearest inside
    # pixel of an outside one is always on the figure's edge, so only the edge is stamped around.
    offsets = [(dx, dy, math.hypot(dx, dy)) for dx in range(-reach - 1, reach + 2)
               for dy in range(-reach - 1, reach + 2) if math.hypot(dx, dy) <= reach + 1]
    near = {}
    for k in range(w * h):
        if not inside[k]:
            continue
        x, y = k % w, k // w
        if (x > 0 and inside[k - 1]) and (x < w - 1 and inside[k + 1]) and (y > 0 and inside[k - w]) and \
                (y < h - 1 and inside[k + w]):
            continue
        for dx, dy, d in offsets:
            xx, yy = x + dx, y + dy
            if 0 <= xx < w and 0 <= yy < h:
                kk = yy * w + xx
                if not inside[kk] and d < near.get(kk, math.inf):
                    near[kk] = d
    ring_colour = tuple(int(255 * c) for c in outline) if outline is not None else None
    for k in range(w * h):
        a = alpha[k]
        ring = 0.0
        d = near.get(k)
        if ring_colour is not None and d is not None and gap < d <= reach + 1:
            ring = max(0.0, min(1.0, reach + 1 - d, d - gap))
        if ring_colour is not None and gap == 0 and 0 < a < 1:
            ring = 1.0  # no gap: a soft edge blends into the outline
        if a <= 0:
            if ring > 0:
                rgba[k * 4:k * 4 + 4] = bytes(ring_colour + (int(255 * ring),))
            continue
        # Brightness lifted towards the light end (gamma), so dark clothes still read on black.
        v = min(1.0, lo + (hi - lo) * gray[k] ** 0.55)
        if ring > 0:
            out_a = a + ring * (1 - a)
            rgb = [(v * a + ring_colour[c] / 255 * ring * (1 - a)) / out_a for c in range(3)]
        else:
            out_a, rgb = a, [v, v, v]
        rgba[k * 4:k * 4 + 4] = bytes((int(255 * rgb[0]), int(255 * rgb[1]), int(255 * rgb[2]), int(255 * out_a)))
    return rgba


def finish(canvas, outline, width, levels, gap=0):
    """The figure in greys with an outline `width` px wide around it, `gap` px off it; returns rgba bytes."""
    gray, alpha, w, h = downsample(canvas, 1)
    return finish_pixels(gray, alpha, w, h, outline, width, levels, gap)


# Assets ----------------------------------------------------------------------------------------------------------

_models = {}


def load(rel):
    path = os.path.join(MEDIA, rel)
    if path not in _models:
        _models[path] = xmodel.parse(path)
    return _models[path]


def texture(rel, tint=None):
    return Texture(os.path.join(MEDIA, "textures", rel + ".png"), tint)


def render(out, anim, phase, facing, skin_name="MaleBody01", overlays=(), trousers=None, hair=None,
           outline=(1, 1, 1), width=2, zoom=1.0, size=(220, 260), levels=(0.12, 1.0), gap=0, body_name="MaleBody",
           meshes=(), statics=(), tones=None, res=1, ss=1, pin_root=False):
    """meshes: skinned clothes, bags, hair or beards as (model under models_X, texture under textures, tint or None);
    statics: things a bone carries (a hat on Bip01_Head) as (model, bone, texture, tint), their model in the bone's
    own space; tones: a grey for each body region (REGIONS) in place of the skin and the clothes laid on it.
    res: the picture's pixels per pixel at zoom 1 (2: twice as fine, outline as wide on screen); ss: drawn ss times
    finer and averaged down, so its edges are smooth. pin_root: the root stays over the feet's point (pinned), for
    clips that travel (a stagger, a fall)."""
    body = load(f"models_X/Skinned/{body_name}.x")
    animation = load(f"anims_X/{anim}.x")
    tracks = next(iter(animation["animations"].values()))
    if pin_root:
        tracks = pinned(tracks)
    last = max(v[-1][0] for keys in tracks.values() for v in keys.values() if v)
    t = phase % 1.0 * last
    worlds = bone_worlds(body, tracks, t)
    mesh = body["meshes"][0]
    posed = skin(body, mesh, worlds)
    standing = skin(body, mesh, bone_worlds(body, {}, 0))  # the bind pose stands: it sets the size, whatever the pose
    height = max(p[1] for p in standing) - min(p[1] for p in standing)
    scale = HEIGHT_LEVELS * TILES_PER_LEVEL / max(height, 1e-6)
    px = res * ss
    canvas = Canvas(size[0] * px, size[1] * px, size[0] * px / 2, size[1] * px * 0.85, zoom / px)
    skin_tex = texture("Body/" + skin_name)
    for rel in overlays:
        skin_tex.over(texture("clothes/" + rel))
    flat = [tones[r] for r in vertex_regions(mesh)] if tones else None
    draw_mesh(canvas, posed, vertex_normals(posed, mesh["triangles"]), mesh["triangles"], mesh["uvs"], skin_tex,
              facing, scale, flat)
    extras = []
    if trousers:
        extras.append(("models_X/Skinned/Clothes/Bob_Trousers.x", "Bob_Trousers",
                       texture("clothes/Trousers_Mesh/TrousersMesh_" + trousers)))
    if hair:
        style, shade = hair
        extras.append((f"models_X/Skinned/Hair/Bob_Hair_{style}.x", None,
                       texture("F_Hair_White", (shade, shade, shade))))
    for rel, tex_rel, tint in meshes:
        extras.append(("models_X/" + rel + ".x", "*", texture(tex_rel, tint)))
    for rel, mesh_name, tex in extras:
        model = load(rel)
        pieces = [m for m in model["meshes"] if mesh_name in (None, "*") or m["name"] == mesh_name]
        if mesh_name is None:
            pieces = pieces[:1]
        piece_worlds = bone_worlds(model, tracks, t)
        for piece in pieces:
            points = skin(model, piece, piece_worlds)
            draw_mesh(canvas, points, vertex_normals(points, piece["triangles"]), piece["triangles"], piece["uvs"],
                      tex, facing, scale)
    for rel, bone, tex_rel, tint in statics:
        m = worlds[bone]
        tex = texture(tex_rel, tint)
        for piece in load("models_X/" + rel + ".x")["meshes"]:
            points = [[x * m[0] + y * m[4] + z * m[8] + m[12], x * m[1] + y * m[5] + z * m[9] + m[13],
                       x * m[2] + y * m[6] + z * m[10] + m[14]] for x, y, z in piece["vertices"]]
            draw_mesh(canvas, points, vertex_normals(points, piece["triangles"]), piece["triangles"], piece["uvs"],
                      tex, facing, scale)
    gray, alpha, w, h = downsample(canvas, ss)
    write_png(out, w, h, finish_pixels(gray, alpha, w, h, outline, width * res, levels, gap * res))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out")
    parser.add_argument("--anim", default="Bob/Bob_Idle")
    parser.add_argument("--phase", type=float, default=0.0)
    parser.add_argument("--facing", default="1,0")
    parser.add_argument("--skin", default="MaleBody01")
    parser.add_argument("--shirt")
    parser.add_argument("--shoes")
    parser.add_argument("--trousers")
    parser.add_argument("--hair", help="style:shade, e.g. CrewCut:0.35")
    parser.add_argument("--outline", default="1,1,1")
    parser.add_argument("--width", type=int, default=2)
    parser.add_argument("--gap", type=int, default=0, help="px of black between the figure and its outline")
    parser.add_argument("--zoom", type=float, default=1.0)
    parser.add_argument("--size", default="220x260")
    args = parser.parse_args(argv)
    overlays = [x for x in (args.shirt, args.shoes) if x]
    hair = None
    if args.hair:
        style, _, shade = args.hair.partition(":")
        hair = (style, float(shade or 0.4))
    w, h = (int(v) for v in args.size.split("x"))
    render(args.out, args.anim, args.phase, tuple(float(v) for v in args.facing.split(",")), args.skin, overlays,
           args.trousers, hair, tuple(float(v) for v in args.outline.split(",")), args.width, args.zoom, (w, h),
           gap=args.gap)
    return 0


if __name__ == "__main__":
    sys.exit(main())
