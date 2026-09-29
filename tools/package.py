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

The script deletes or replaces only what it made itself, unchanged: every folder it makes holds a
.totalblindness-package marker listing its files and their hashes, and a folder whose files differ from that list
is kept (the game's uploader writes the Workshop id into workshop.txt, for one). A symlink at DIR (the development
setup) stays unless --replace-link is given; then the link itself is removed, never the repository it points to.
--no-validate skips tools/validate.py; --out DIR builds somewhere other than build/.
"""
import argparse
import hashlib
import json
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
ZIP_COMMENT = b"Made by tools/package.py"
GAME_MAJOR = 42  # version folders the game loads for Build 42: 42, 42.x (between the minimum and the running version)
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


def symlinked_folders(src):
    """Symlinked folders under src: os.walk does not enter them, so a copy would silently lack them."""
    found = []
    for dirpath, dirnames, _ in os.walk(src):
        found += [Path(dirpath) / name for name in dirnames if (Path(dirpath) / name).is_symlink()]
        dirnames[:] = [d for d in dirnames if not is_junk(d)]
    return found


def copy_filtered(src, dst):
    """Copies the tree at src into dst, leaving out OS and editor junk. Returns the number of files copied.

    A symlinked folder is refused, before anything is copied, rather than skipped.
    """
    links = symlinked_folders(src)
    if links:
        raise PackageError(f"{links[0]}: a symlinked folder would be left out; use a real folder")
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


def absolute(path):
    """An absolute path, with ~ expanded but links and .. kept (they are compared by identity, see `inside`)."""
    return Path(path).expanduser().absolute()


def inside(path, base):
    """Whether path is base or lies inside it.

    Existing folders are compared by identity (os.path.samefile), so every spelling of the same folder counts:
    another letter case on a case-insensitive disk, symlinks among the parents, "..". The last part is not
    followed when it is a symlink: the development link to the repository is a valid target, not the repository.
    """
    candidates = ([] if path.is_symlink() else [path]) + list(path.parents)
    return base.exists() and any(c.exists() and os.path.samefile(c, base) for c in candidates)


def outside_repo(path):
    """The path, refused when it lies inside the repository (a copy there could replace the sources)."""
    path = absolute(path)
    if inside(path, ROOT):
        raise PackageError(f"{path}: inside the repository; choose a folder outside it")
    return path


def file_hashes(folder):
    """{relative path: sha1} of every file in folder; symlinks (files or folders) are recorded by their target.

    The marker and OS junk are left out: Finder writes .DS_Store into any folder it shows, and that must not make
    a folder count as changed.
    """
    hashes = {}
    for dirpath, dirnames, filenames in os.walk(folder):
        for name in sorted(dirnames):
            if (Path(dirpath) / name).is_symlink():
                hashes[(Path(dirpath) / name).relative_to(folder).as_posix()] = "link:" + os.readlink(Path(dirpath) / name)
        dirnames[:] = [d for d in dirnames if not is_junk(d)]
        for name in filenames:
            path = Path(dirpath) / name
            key = path.relative_to(folder).as_posix()
            if key != MARKER and not is_junk(name):
                hashes[key] = ("link:" + os.readlink(path) if path.is_symlink()
                               else hashlib.sha1(path.read_bytes()).hexdigest())
    return hashes


def write_marker(folder, complete=True):
    """Marks folder as made by this script. An incomplete marker is written before a build copies anything, so an
    interrupted build is still recognised as the script's own and replaced by the next one."""
    record = {"made_by": "tools/package.py", "complete": complete, "files": file_hashes(folder) if complete else {}}
    (folder / MARKER).write_text(json.dumps(record, indent=1, sort_keys=True) + "\n", encoding="utf-8")


def changes_since_made(folder):
    """(added, removed, changed) file lists against the marker; () for an interrupted build of this script; None
    when the marker cannot be read."""
    try:
        record = json.loads((folder / MARKER).read_text(encoding="utf-8"))
        recorded = record["files"]
        complete = record.get("complete", True)
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return None
    if not complete:
        return ()
    now = file_hashes(folder)
    return (sorted(set(now) - set(recorded)), sorted(set(recorded) - set(now)),
            sorted(k for k in set(now) & set(recorded) if now[k] != recorded[k]))


def workshop_id_hint(folder):
    """When the game's uploader wrote a Workshop id the repository lacks, what to do with it."""
    try:
        found = read_key_values(folder / "workshop.txt").get("id", [""])[0]
        known = read_key_values(ROOT / "workshop.txt").get("id", [""])[0] if (ROOT / "workshop.txt").is_file() else ""
    except (OSError, UnicodeDecodeError):
        return ""
    if not found or found == known:
        return ""
    return (f" Its workshop.txt has id={found}, written by the game's uploader: add that line to the repository's"
            f" workshop.txt and commit it, so the next upload updates the same Workshop item.")


def remove_own_folder(path, what):
    """Deletes a folder this script made, if nothing in it changed since; refuses anything else."""
    if not path.exists() and not path.is_symlink():
        return
    if path.is_symlink() or not path.is_dir() or not (path / MARKER).is_file():
        raise PackageError(f"{path}: exists and was not made by tools/package.py; {what}")
    try:
        changes = changes_since_made(path)
    except OSError as error:
        raise PackageError(f"{path}: cannot be checked ({error}); delete it yourself") from error
    if changes is None:
        raise PackageError(f"{path}: its {MARKER} cannot be read (an older tools/package.py?); "
                           f"check the folder and delete it yourself")
    if any(changes):
        listed = "; ".join(f"{label}: {', '.join(names[:5])}{' …' if len(names) > 5 else ''}"
                           for label, names in zip(("added", "removed", "changed"), changes) if names)
        raise PackageError(f"{path}: changed since tools/package.py made it ({listed}), so it was kept."
                           f"{workshop_id_hint(path)} Save what you need, delete the folder yourself and run again.")
    shutil.rmtree(path)


def build(out):
    """Builds <out>/TotalBlindness. Returns (item folder, number of files in Contents)."""
    out = absolute(out)
    if inside(out, ROOT):
        (ROOT / "build").mkdir(exist_ok=True)  # git-ignored; a fresh clone has none yet
        if not inside(out, ROOT / "build"):
            raise PackageError(f"{out}: inside the repository; build into build/ (the default) or outside it")
    links = symlinked_folders(ROOT / "Contents")
    if links:
        raise PackageError(f"{links[0]}: a symlinked folder would be left out; use a real folder")
    item = out / MOD_ID
    remove_own_folder(item, "choose another --out")
    item.mkdir(parents=True)
    write_marker(item, complete=False)
    count = copy_filtered(ROOT / "Contents", item / "Contents")
    for name in ITEM_FILES:
        if (ROOT / name).is_file():
            shutil.copy2(ROOT / name, item / name)
    write_marker(item)
    return item, count


def png_size(path):
    data = path.read_bytes()[:24]
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", data[16:24])


def read_key_values(path):
    """key=value lines (mod.info, workshop.txt); repeated keys are kept as lists."""
    values = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():  # -sig: a BOM from a Windows editor is dropped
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
        # The game accepts version folders between its minimum and running version; for Build 42 that is 42(.x).
        folders = [mod / "common"] + sorted(p for p in mod.iterdir() if p.is_dir() and VERSION_DIR.match(p.name)
                                            and int(p.name.split(".")[0]) == GAME_MAJOR)
        ids = [read_key_values(f / "mod.info").get("id", [""])[0] for f in folders if (f / "mod.info").is_file()]
        if not ids:
            problems.append(f"Contents/mods/{mod.name}: no mod.info in common/ or in a {GAME_MAJOR}/ version folder")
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


def own_zip(path):
    try:
        with zipfile.ZipFile(path) as archive:
            return archive.comment == ZIP_COMMENT
    except (OSError, zipfile.BadZipFile):
        return False


def zip_item(item, path):
    """A zip of the item as TotalBlindness/..., to unzip into another player's Zomboid/Workshop.

    An existing file there is replaced only when it is a zip this script made (its comment says so).
    """
    if path.is_symlink() or (path.exists() and not own_zip(path)):
        raise PackageError(f"{path}: exists and was not made by tools/package.py; choose another --out")
    partial = path.with_name(path.name + ".partial")  # written aside, then swapped in: no half-written zip
    with zipfile.ZipFile(partial, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.comment = ZIP_COMMENT
        for file in sorted(p for p in item.rglob("*") if p.is_file() and p.name != MARKER):
            archive.write(file, (Path(MOD_ID) / file.relative_to(item)).as_posix())
    os.replace(partial, path)
    return path


def install(item, target, replace_link=False):
    """Copies the built item to target (a Workshop item folder), replacing only what this script made."""
    target = outside_repo(target)
    if target.is_symlink():
        # Only the link is replaced, so where it points does not matter: the development link points at the
        # repository, which holds the build itself.
        if not replace_link:
            raise PackageError(f"{target}: a symlink (the development setup); add --replace-link to swap it "
                               f"for a copy, and --relink puts it back")
        target.unlink()  # the link only; the folder it points to is untouched
    else:
        if inside(target, item) or inside(item, target):
            raise PackageError(f"{target}: that is where the build is; install it somewhere else")
        remove_own_folder(target, "move it away first")
    target.parent.mkdir(parents=True, exist_ok=True)
    try:
        shutil.copytree(item, target)  # the marker comes along, so the copy is known to be the script's
    except OSError as error:
        raise PackageError(f"{target}: the copy failed ({error}); delete what was copied there, "
                           f"then run --relink {target} to get the development link back") from error
    return target


def relink(target):
    """Replaces a copy this script installed at target with a symlink to the repository."""
    target = outside_repo(target)
    if target.is_symlink():
        if target.exists() and os.path.samefile(target, ROOT):
            return False
        raise PackageError(f"{target}: a broken symlink or one to somewhere else; remove it yourself")
    remove_own_folder(target, "move it away first")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.symlink_to(ROOT, target_is_directory=True)
    return True


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "build", help="build folder (default: build/)")
    parser.add_argument("--zip", action="store_true", help="also write <out>/TotalBlindness.zip")
    where = parser.add_mutually_exclusive_group()
    where.add_argument("--install", type=Path, metavar="DIR", help="also copy the build to DIR")
    where.add_argument("--relink", type=Path, metavar="DIR", help="put the development symlink back at DIR")
    parser.add_argument("--replace-link", action="store_true", help="with --install: replace a symlink at DIR")
    parser.add_argument("--no-validate", action="store_true", help="skip tools/validate.py")
    parser.add_argument("--game", type=Path, default=GAME_MEDIA, help="the game's media folder (for the tag list)")
    args = parser.parse_args(argv)
    if args.replace_link and not args.install:
        parser.error("--replace-link goes with --install")
    if args.relink and args.zip:
        parser.error("--relink only puts the link back; run --zip separately")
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
