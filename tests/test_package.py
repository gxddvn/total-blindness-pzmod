"""Tests for tools/package.py: the build is clean, the Workshop checks match the game's, and installing never
deletes anything the script did not make."""
import os
import struct
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import package  # noqa: E402


def png(width, height):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    rows = b"".join(b"\x00" + b"\x00\x00\x00" * width for _ in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(data, bytes):
        path.write_bytes(data)
    else:
        path.write_text(data, encoding="utf-8")


class BuildTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_the_repository_builds_into_an_item_the_workshop_accepts(self):
        item, count = package.build(self.dir)
        self.assertTrue((item / "Contents" / "mods" / "TotalBlindness" / "42" / "mod.info").is_file())
        self.assertTrue((item / "Contents" / "mods" / "TotalBlindness" / "common" / ".placeholder").is_file(),
                        "common/ keeps its placeholder: the Workshop does not upload empty folders")
        self.assertTrue((item / "preview.png").is_file() and (item / "workshop.txt").is_file())
        self.assertGreater(count, 50)
        self.assertEqual(package.workshop_problems(item, package.allowed_tags(package.GAME_MEDIA)), [])
        self.assertFalse(any(p.name in ("docs", "tools", "tests") for p in item.iterdir()))

    def test_rebuilding_replaces_its_own_output_only(self):
        package.build(self.dir)
        package.build(self.dir)  # its own folder: replaced
        foreign = self.dir / "other"
        (foreign / "TotalBlindness").mkdir(parents=True)
        with self.assertRaises(package.PackageError):
            package.build(foreign)

    def test_junk_is_left_out(self):
        src = self.dir / "src"
        for name in ("a.lua", ".DS_Store", "b.pyc", "c.lua~", "__pycache__/d.py", ".placeholder"):
            write(src / "sub" / name, "x")
        count = package.copy_filtered(src, self.dir / "dst")
        names = sorted(p.name for p in (self.dir / "dst").rglob("*") if p.is_file())
        self.assertEqual(names, [".placeholder", "a.lua"])
        self.assertEqual(count, 2)

    def test_zip_holds_the_item_folder_without_the_marker(self):
        item, _ = package.build(self.dir)
        with zipfile.ZipFile(package.zip_item(item, self.dir / "t.zip")) as archive:
            names = archive.namelist()
        self.assertIn("TotalBlindness/Contents/mods/TotalBlindness/42/mod.info", names)
        self.assertIn("TotalBlindness/preview.png", names)
        self.assertFalse(any(package.MARKER in n for n in names))


class WorkshopCheckTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.item = Path(self.tmp.name) / "Item"
        write(self.item / "Contents" / "mods" / "M" / "42" / "mod.info", "name=M\nid=M\n")
        write(self.item / "preview.png", png(256, 256))
        write(self.item / "workshop.txt", "version=1\ntitle=M\nvisibility=unlisted\ntags=Build 42;Traits\n")

    def tearDown(self):
        self.tmp.cleanup()

    def test_a_valid_item_passes(self):
        self.assertEqual(package.workshop_problems(self.item, {"Build 42", "Traits"}), [])

    def test_what_the_game_refuses_is_reported(self):
        write(self.item / "Contents" / "readme.txt", "x")
        write(self.item / "Contents" / "mods" / "M" / "42" / "run.sh", "x")
        write(self.item / "Contents" / "mods" / "N" / "42" / "media" / "x.lua", "x")  # no mod.info
        write(self.item / "preview.png", png(300, 300))
        write(self.item / "workshop.txt", "version=1\nvisibility=everyone\ntags=Build 42;Blind\n")
        problems = "\n".join(package.workshop_problems(self.item, {"Build 42"}))
        for expected in ("Contents/readme.txt", "run.sh", "mods/N: no mod.info", "300x300", "no title",
                         "visibility 'everyone'", "tag 'Blind'"):
            self.assertIn(expected, problems)

    def test_pyramid_zip_and_common_mod_info_are_allowed(self):
        write(self.item / "Contents" / "mods" / "M" / "42" / "media" / "maps" / "pyramid.zip", "x")
        write(self.item / "Contents" / "mods" / "C" / "common" / "mod.info", "id=C\n")
        self.assertEqual(package.workshop_problems(self.item), [])

    def test_mod_info_without_an_id_is_reported(self):
        write(self.item / "Contents" / "mods" / "M" / "42" / "mod.info", "name=M\n")
        self.assertIn("no id", "\n".join(package.workshop_problems(self.item)))

    def test_oversized_preview_is_reported(self):
        write(self.item / "preview.png", png(512, 512) + b"\x00" * package.PREVIEW_MAX_BYTES)
        self.assertIn("bytes; the limit", "\n".join(package.workshop_problems(self.item)))


@unittest.skipIf(os.name == "nt", "symlinks need extra rights on Windows")
class InstallTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        self.item, _ = package.build(self.dir / "out")
        self.target = self.dir / "Workshop" / "TotalBlindness"

    def tearDown(self):
        self.tmp.cleanup()

    def test_installs_and_replaces_its_own_copy(self):
        package.install(self.item, self.target)
        package.install(self.item, self.target)
        self.assertTrue((self.target / "Contents" / "mods" / "TotalBlindness" / "42" / "mod.info").is_file())

    def test_refuses_a_folder_it_did_not_make(self):
        write(self.target / "keep.txt", "mine")
        with self.assertRaises(package.PackageError):
            package.install(self.item, self.target)
        self.assertTrue((self.target / "keep.txt").is_file())

    def test_a_symlink_is_replaced_only_on_request_and_its_target_survives(self):
        linked = self.dir / "repo-like"
        write(linked / "source.lua", "x")
        self.target.parent.mkdir(parents=True)
        self.target.symlink_to(linked, target_is_directory=True)
        with self.assertRaises(package.PackageError):
            package.install(self.item, self.target)
        package.install(self.item, self.target, replace_link=True)
        self.assertFalse(self.target.is_symlink())
        self.assertTrue((linked / "source.lua").is_file(), "only the link is removed")

    def test_relink_swaps_the_copy_back_for_a_link_to_the_repository(self):
        package.install(self.item, self.target)
        self.assertTrue(package.relink(self.target))
        self.assertTrue(self.target.is_symlink())
        self.assertEqual(self.target.resolve(), package.ROOT)
        self.assertFalse(package.relink(self.target), "already linked")

    def test_relink_refuses_a_folder_it_did_not_make(self):
        write(self.target / "keep.txt", "mine")
        with self.assertRaises(package.PackageError):
            package.relink(self.target)

    def test_targets_inside_the_repository_are_refused(self):
        with self.assertRaises(package.PackageError):
            package.install(self.item, package.ROOT / "build" / "copy")
        with self.assertRaises(package.PackageError):
            package.relink(package.ROOT)


if __name__ == "__main__":
    unittest.main()
