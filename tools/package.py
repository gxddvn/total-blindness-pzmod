#!/usr/bin/env python3
"""Packages the mod as a clean Workshop item (master spec §33–34): only what the game needs, checked the way
the game's own Workshop uploader checks it.

    build/TotalBlindness/
        Contents/mods/TotalBlindness/   the mod, without OS or editor junk
        preview.png                     Workshop preview
        workshop.txt                    Workshop title, description, tags and visibility

Steps: tools/validate.py, copy, Workshop checks, then an optional zip or install. The Workshop checks mirror
SteamWorkshopItem.validateContents and validatePreviewImage in 42.21 ([bytecode], docs/game-api.md):
- Contents/ holds only buildings/, creative/ or mods/ folders and is not empty;
- no file anywhere in it ends in .exe .dll .bat .app .dylib .sh .so or .zip;
- every mod has a mod.info with an id, in common/ or in a version folder (42/);
- preview.png is a PNG, square 256x256 or 512x512, at most 1 024 000 bytes;
- workshop.txt has a version and a title, a known visibility, and only tags from the game's WorkshopTags.txt.

Usage:
  python3 tools/package.py                   validate and build build/TotalBlindness
  python3 tools/package.py --zip             also write build/TotalBlindness.zip (unzip it into Zomboid/Workshop)
  python3 tools/package.py --install DIR     also copy the build to DIR, e.g. ~/Zomboid/Workshop/TotalBlindness
  python3 tools/package.py --relink DIR      put the development symlink back at DIR, removing the copy there

--install replaces only a folder this script made (it holds a .totalblindness-package marker). A symlink at DIR
(the development setup) stays unless --replace-link is given; then the link itself is removed, never the
repository it points to. --no-validate skips tools/validate.py; --out DIR builds somewhere other than build/.
"""
import argparse
import os
import re
import shutil
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_ID = "TotalBlindness"
MARKER = ".totalblindness-package"
ITEM_FILES = ("preview.png", "workshop.txt")
JUNK_NAMES = {".DS_Store", "Thumbs.db", "desktop.ini", "__pycache__", ".git"}
JUNK_SUFFIXES = (".pyc", ".swp", "~")
# SteamWorkshopItem.validateFileTypes: case-sensitive endsWith, pyramid.zip excepted.
FORBIDDEN_SUFFIXES = (".exe", ".dll", ".bat", ".app", ".dylib", ".sh", ".so", ".zip")
CONTENT_FOLDERS = {"buildings", "creative", "mods"}
PREVIEW_MAX_BYTES = 1024000
PREVIEW_SIDES = {256, 512}
VISIBILITIES = {"public", "friendsOnly", "private", "unlisted"}
VERSION_DIR = re.compile(r"^\d+(\.\d+){0,2}$")
GAME_MEDIA = Path.home() / ("Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                            "Project Zomboid.app/Contents/Java/media")


class PackageError(Exception):
    pass


def is_junk(name):
    return name in JUNK_NAMES or name.endswith(JUNK_SUFFIXES)


def copy_filtered(src, dst):
    """Copies the tree at src into dst, leaving out OS and editor junk. Returns the number of files copied."""
    count = 0
    for dirpath, dirnames, filenames in os.walk(src):
        dirnames[:] = sorted(d for d in dirnames if not is_junk(d))
        target = dst / Path(dirpath).relative_to(src)
        target.mkdir(parents=True, exist_ok=True)
        for name in sorted(filenames):
            if not is_junk(name):
                shutil.copy2(Path(dirpath) / name, target / name)
                count += 1
    return count


def outside_repo(path):
    """The path, refused when it lies inside the repository (a copy there could replace the sources).

    The last part is not resolved: a development symlink pointing at the repository is a valid target.
    """
    path = path.expanduser()
    located = path.parent.resolve() / path.name
    if located == ROOT or ROOT in located.parents:
        raise PackageError(f"{path}: inside the repository; choose a folder outside it")
    return path


def remove_own_folder(path, what):
    """Deletes a folder this script made earlier; refuses anything else."""
    if path.is_symlink() or (path.exists() and not (path / MARKER).is_file()):
        raise PackageError(f"{path}: exists and was not made by tools/package.py; {what}")
    if path.exists():
        shutil.rmtree(path)


def build(out):
    """Builds <out>/TotalBlindness. Returns (item folder, number of files in Contents)."""
    out = out.expanduser().resolve()
    if out == ROOT / "Contents" or ROOT / "Contents" in out.parents:
        raise PackageError(f"{out}: cannot build inside Contents/")
    item = out / MOD_ID
    remove_own_folder(item, "choose another --out")
    count = copy_filtered(ROOT / "Contents", item / "Contents")
    for name in ITEM_FILES:
        if (ROOT / name).is_file():
            shutil.copy2(ROOT / name, item / name)
    (item / MARKER).write_text("Made by tools/package.py; it may replace this folder.\n", encoding="utf-8")
    return item, count


def png_size(path):
    data = path.read_bytes()[:24]
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", data[16:24])


def read_key_values(path):
    """key=value lines (mod.info, workshop.txt); repeated keys are kept as lists."""
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values.setdefault(key.strip(), []).append(value.strip())
    return values


def allowed_tags(game_media):
    """The tags the game offers (media/WorkshopTags.txt), or None when the game is not installed."""
    path = game_media / "WorkshopTags.txt"
    if not path.is_file():
        return None
    return {line.strip() for line in path.read_text(encoding="utf-8").splitlines() if line.strip()}


def workshop_problems(item, tags=None):
    """What the game's uploader would refuse in the Workshop item folder `item`, as readable lines."""
    problems = []
    contents = item / "Contents"
    if not contents.is_dir():
        return ["Contents/: missing"]
    entries = sorted(contents.iterdir())
    if not entries:
        problems.append("Contents/: empty")
    for entry in entries:
        if not (entry.is_dir() and entry.name in CONTENT_FOLDERS):
            problems.append(f"Contents/{entry.name}: only buildings/, creative/ and mods/ may be here")
    for path in sorted(contents.rglob("*")):
        if path.is_file() and path.name.endswith(FORBIDDEN_SUFFIXES) and not path.name.lower().endswith("pyramid.zip"):
            problems.append(f"{path.relative_to(item).as_posix()}: the Workshop refuses this file type")
    mods = contents / "mods"
    for mod in sorted(p for p in mods.iterdir() if p.is_dir()) if mods.is_dir() else []:
        folders = [mod / "common"] + sorted(p for p in mod.iterdir() if p.is_dir() and VERSION_DIR.match(p.name))
        ids = [read_key_values(f / "mod.info").get("id", [""])[0] for f in folders if (f / "mod.info").is_file()]
        if not ids:
            problems.append(f"Contents/mods/{mod.name}: no mod.info in common/ or in a version folder")
        elif not all(ids):
            problems.append(f"Contents/mods/{mod.name}: a mod.info has no id")
    preview = item / "preview.png"
    if not preview.is_file():
        problems.append("preview.png: missing")
    else:
        size = png_size(preview)
        if preview.stat().st_size > PREVIEW_MAX_BYTES:
            problems.append(f"preview.png: {preview.stat().st_size} bytes; the limit is {PREVIEW_MAX_BYTES}")
        if size is None:
            problems.append("preview.png: not a PNG")
        elif size[0] != size[1] or size[0] not in PREVIEW_SIDES:
            problems.append(f"preview.png: {size[0]}x{size[1]}; the Workshop takes 256x256 or 512x512")
    workshop = item / "workshop.txt"
    if not workshop.is_file():
        problems.append("workshop.txt: missing")
    else:
        info = read_key_values(workshop)
        for key in ("version", "title"):
            if not info.get(key, [""])[0]:
                problems.append(f"workshop.txt: no {key}")
        visibility = info.get("visibility", ["public"])[0]
        if visibility not in VISIBILITIES:
            problems.append(f"workshop.txt: visibility '{visibility}' is not one of {', '.join(sorted(VISIBILITIES))}")
        if tags is not None:
            for value in info.get("tags", []):
                for tag in (t.strip() for t in value.split(";")):
                    if tag and tag not in tags:
                        problems.append(f"workshop.txt: tag '{tag}' is not in the game's WorkshopTags.txt")
    return problems


def zip_item(item, path):
    """A zip of the item as TotalBlindness/..., to unzip into another player's Zomboid/Workshop."""
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
        for file in sorted(p for p in item.rglob("*") if p.is_file() and p.name != MARKER):
            archive.write(file, (Path(MOD_ID) / file.relative_to(item)).as_posix())
    return path


def install(item, target, replace_link=False):
    """Copies the built item to target (a Workshop item folder), replacing only what this script made."""
    target = outside_repo(target)
    if target.is_symlink():
        if not replace_link:
            raise PackageError(f"{target}: a symlink (the development setup); add --replace-link to swap it "
                               f"for a copy, and --relink puts it back")
        target.unlink()  # the link only; the folder it points to is untouched
    else:
        remove_own_folder(target, "move it away first")
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(item, target)
    return target


def relink(target):
    """Replaces a copy this script installed at target with a symlink to the repository."""
    target = outside_repo(target)
    if target.is_symlink():
        if target.resolve() == ROOT:
            return False
        raise PackageError(f"{target}: a symlink to somewhere else; remove it yourself")
    remove_own_folder(target, "move it away first")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.symlink_to(ROOT, target_is_directory=True)
    return True


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "build", help="build folder (default: build/)")
    parser.add_argument("--zip", action="store_true", help="also write <out>/TotalBlindness.zip")
    parser.add_argument("--install", type=Path, metavar="DIR", help="also copy the build to DIR")
    parser.add_argument("--replace-link", action="store_true", help="with --install: replace a symlink at DIR")
    parser.add_argument("--relink", type=Path, metavar="DIR", help="put the development symlink back at DIR")
    parser.add_argument("--no-validate", action="store_true", help="skip tools/validate.py")
    parser.add_argument("--game", type=Path, default=GAME_MEDIA, help="the game's media folder (for the tag list)")
    args = parser.parse_args(argv)
    try:
        if args.relink:
            changed = relink(args.relink)
            print(f"OK    {args.relink.expanduser()} -> {ROOT}" + ("" if changed else " (already linked)"))
            return 0
        if not args.no_validate:
            if subprocess.run([sys.executable, str(ROOT / "tools" / "validate.py")]).returncode != 0:
                print("FAIL  validation failed; nothing was built", file=sys.stderr)
                return 1
        item, count = build(args.out)
        tags = allowed_tags(args.game)
        problems = workshop_problems(item, tags)
        for problem in problems:
            print(f"FAIL  {problem}", file=sys.stderr)
        if problems:
            return 1
        size = sum(f.stat().st_size for f in item.rglob("*") if f.is_file())
        note = "" if tags is not None else " (tags not checked: the game is not installed here)"
        print(f"OK    {item}: {count} files in Contents, {size / 1024:.0f} KiB; Workshop checks passed{note}")
        if args.zip:
            print(f"OK    {zip_item(item, item.parent / (MOD_ID + '.zip'))}")
        if args.install:
            target = install(item, args.install, args.replace_link)
            print(f"OK    installed a copy at {target}; restore the live link with --relink {args.install}")
    except PackageError as error:
        print(f"FAIL  {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
