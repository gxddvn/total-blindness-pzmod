#!/usr/bin/env python3
"""Reads the game's text DirectX (.x) models and animations: the skeleton (frames), skinned meshes and animation sets.

Project Zomboid ships its character models and animations as text .x files (`xof 0303txt`) under
media/models_X and media/anims_X. This parses what the concept renderer and the figure generator need, nothing more:
- frames: name, parent, bind transform (FrameTransformMatrix, row-vector convention: v' = v * M);
- meshes: vertices, triangles (faces are fanned), texture coordinates, skin weights per bone with the bone's offset
  matrix, and the mesh's texture file name;
- animation sets: per frame name, scale (1), rotation (0, quaternion w x y z) and translation (2) keys, or matrix keys
  (4); AnimTicksPerSecond.

Usage (prints a summary):
    python3 tools/xmodel.py media/models_X/Skinned/MaleBody.x
"""
import os
import re
import sys

GAME_MEDIA = os.path.expanduser(
    "~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media")

_TOKEN = re.compile(r'"[^"]*"|[{}]|[^\s;,{}"]+|[;,]')


def _tokens(text):
    # Drop the templates: they only declare types.
    return _TOKEN.findall(text)


class _Reader:
    def __init__(self, tokens):
        self.t = tokens
        self.i = 0

    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else None

    def next(self):
        tok = self.t[self.i]
        self.i += 1
        return tok

    def skip_separators(self):
        while self.peek() in (";", ","):
            self.i += 1

    def number(self):
        self.skip_separators()
        return float(self.next())

    def integer(self):
        return int(self.number())

    def string(self):
        self.skip_separators()
        return self.next().strip('"')

    def expect(self, tok):
        self.skip_separators()
        got = self.next()
        if got != tok:
            raise ValueError(f"expected {tok!r}, got {got!r} at token {self.i}")

    def skip_block(self):
        """Skips to the matching closing brace of a block whose opening brace was read."""
        depth = 1
        while depth:
            tok = self.next()
            if tok == "{":
                depth += 1
            elif tok == "}":
                depth -= 1


def _matrix(r):
    return [r.number() for _ in range(16)]


def _block_header(r):
    """Reads `Name [optional id] {` and returns (type, name)."""
    kind = r.next()
    name = None
    if r.peek() != "{":
        name = r.next()
    r.expect("{")
    return kind, name


def parse(path):
    text = open(path, encoding="latin-1").read()
    if not text.startswith("xof ") or "txt" not in text[:16]:
        raise ValueError(f"{path}: not a text .x file")
    r = _Reader(_tokens(text[16:]))
    model = {"frames": [], "meshes": [], "animations": {}, "ticksPerSecond": 4800}

    def read_mesh(name, frame_index):
        n = r.integer()
        vertices = [[r.number(), r.number(), r.number()] for _ in range(n)]
        nf = r.integer()
        triangles = []
        for _ in range(nf):
            k = r.integer()
            idx = [r.integer() for _ in range(k)]
            for j in range(1, k - 1):
                triangles.append([idx[0], idx[j], idx[j + 1]])
        mesh = {"name": name, "frame": frame_index, "vertices": vertices, "triangles": triangles, "uvs": None,
                "skins": [], "texture": None}
        while True:
            r.skip_separators()
            if r.peek() == "}":
                r.next()
                break
            kind, _ = _block_header(r)
            if kind == "MeshTextureCoords":
                m = r.integer()
                mesh["uvs"] = [[r.number(), r.number()] for _ in range(m)]
                r.skip_separators()
                r.expect("}")
            elif kind == "SkinWeights":
                bone = r.string()
                m = r.integer()
                indices = [r.integer() for _ in range(m)]
                weights = [r.number() for _ in range(m)]
                offset = _matrix(r)
                r.skip_separators()
                r.expect("}")
                mesh["skins"].append({"bone": bone, "indices": indices, "weights": weights, "offset": offset})
            elif kind == "MeshMaterialList":
                # Materials may hold the texture's file name.
                depth = 1
                while depth:
                    tok = r.next()
                    if tok == "{":
                        depth += 1
                    elif tok == "}":
                        depth -= 1
                    elif tok == "TextureFilename":
                        pass
                    elif tok.startswith('"') and tok.lower().endswith('.png"'):
                        mesh["texture"] = tok.strip('"')
            else:
                r.skip_block()
        return mesh

    def read_frame(name, parent):
        index = len(model["frames"])
        frame = {"name": name, "parent": parent, "matrix": [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]}
        model["frames"].append(frame)
        while True:
            r.skip_separators()
            if r.peek() == "}":
                r.next()
                return
            kind, child = _block_header(r)
            if kind == "FrameTransformMatrix":
                frame["matrix"] = _matrix(r)
                r.skip_separators()
                r.expect("}")
            elif kind == "Frame":
                read_frame(child, index)
            elif kind == "Mesh":
                model["meshes"].append(read_mesh(child, index))
            else:
                r.skip_block()

    def read_animation_set(name):
        tracks = {}
        while True:
            r.skip_separators()
            if r.peek() == "}":
                r.next()
                break
            kind, _ = _block_header(r)
            if kind != "Animation":
                r.skip_block()
                continue
            target, keys = None, {}
            while True:
                r.skip_separators()
                tok = r.peek()
                if tok == "}":
                    r.next()
                    break
                if tok == "{":
                    r.next()
                    target = r.next()
                    r.expect("}")
                    continue
                kind2, _ = _block_header(r)
                if kind2 != "AnimationKey":
                    r.skip_block()
                    continue
                key_type = r.integer()
                n = r.integer()
                values = []
                for _ in range(n):
                    time = r.integer()
                    m = r.integer()
                    values.append([time] + [r.number() for _ in range(m)])
                r.skip_separators()
                r.expect("}")
                keys[{0: "R", 1: "S", 2: "T", 4: "M"}.get(key_type, str(key_type))] = values
            if target is not None:
                tracks[target] = keys
        model["animations"][name] = tracks

    while r.peek() is not None:
        tok = r.peek()
        if tok == "template":
            r.next()
            r.next()  # name
            r.expect("{")
            r.skip_block()
            continue
        if tok in (";", ","):
            r.next()
            continue
        kind, name = _block_header(r)
        if kind == "Frame":
            read_frame(name, -1)
        elif kind == "Mesh":
            model["meshes"].append(read_mesh(name, -1))
        elif kind == "AnimTicksPerSecond":
            model["ticksPerSecond"] = r.integer()
            r.skip_separators()
            r.expect("}")
        elif kind == "AnimationSet":
            read_animation_set(name)
        else:
            r.skip_block()
    return model


def main(argv=None):
    argv = argv or sys.argv[1:]
    for arg in argv:
        path = arg if os.path.isabs(arg) else os.path.join(GAME_MEDIA, arg.replace("media/", "", 1))
        model = parse(path)
        print(f"{arg}: {len(model['frames'])} frames, {len(model['meshes'])} meshes, "
              f"{len(model['animations'])} animation sets, {model['ticksPerSecond']} ticks/s")
        for mesh in model["meshes"]:
            print(f"  mesh {mesh['name']}: {len(mesh['vertices'])} vertices, {len(mesh['triangles'])} triangles, "
                  f"{len(mesh['skins'])} bones, texture {mesh['texture']}")
        for name, tracks in model["animations"].items():
            last = max((v[-1][0] for keys in tracks.values() for v in keys.values() if v), default=0)
            print(f"  animation {name}: {len(tracks)} tracks, {last} ticks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
