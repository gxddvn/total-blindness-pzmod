"""Generated files match what the generators would write from the installed game."""
import io
import os
import sys
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import gen_learning_items  # noqa: E402
import gen_strings  # noqa: E402


class GeneratorTests(unittest.TestCase):
    @unittest.skipUnless(gen_learning_items.DEFAULT_GAME.is_dir(), "game not installed")
    def test_learning_items_are_up_to_date(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = gen_learning_items.main(["--check"])
        self.assertEqual(code, 0, out.getvalue())

    def test_strings_are_up_to_date(self):
        """Strings.lua is the mod's copy of its translation files (gen_strings.py): edit those, then regenerate."""
        out = io.StringIO()
        with redirect_stdout(out):
            code = gen_strings.main(["--check"])
        self.assertEqual(code, 0, out.getvalue())

    def test_strings_have_both_languages_with_the_same_keys(self):
        english, ukrainian = gen_strings.texts("EN"), gen_strings.texts("UA")
        self.assertEqual(set(english), set(ukrainian))
        self.assertIn("ModDescription", english)
        self.assertIn("RM_TotalBlindness_Audiobook_Carpentry", english)
        self.assertNotIn("RM_TotalBlindness_Audiobook_Carpentry_Title", english)
        self.assertNotIn("RM_TotalBlindness_Audiobook_Author", english)
        self.assertEqual(gen_strings.lua_string('a "b"\\n'), '"a \\"b\\"\\\\n"')

    def test_non_ascii_text_is_written_as_utf8_byte_escapes(self):
        """The game's Lua keeps one byte per character of a literal: "Мова" as it is would show as "\\x1c>20"."""
        self.assertEqual(gen_strings.lua_string("Мова 2"), '"\\208\\156\\208\\190\\208\\178\\208\\176 2"')
        self.assertEqual(gen_strings.lua_string("…"), '"\\226\\128\\166"')
        self.assertTrue(gen_strings.strings_lua().isascii(), "Strings.lua must be ASCII only")

    def test_every_audiobook_line_has_a_translation(self):
        import json
        import re
        media = gen_learning_items.MEDIA
        data = (media / "lua" / "shared" / "TotalBlindness" / "LearningData.lua").read_text(encoding="utf-8")
        texts = json.loads((media / "lua" / "shared" / "Translate" / "EN" / "Recorded_Media.json").read_text(
            encoding="utf-8"))
        skills = re.findall(r'skill = "(\w+)"', data)
        block = data.split("audiobookLines = {")[1].split("\n    },")[0]
        lines = len(re.findall(r'^        "[^"]*",$', block, re.M))
        self.assertEqual(len(skills), 23)
        self.assertEqual(lines, 10)
        for skill in skills:
            base = f"RM_TotalBlindness_Audiobook_{skill}"
            for key in [base, base + "_Title"] + [f"{base}_{i:02d}" for i in range(1, lines + 1)]:
                self.assertIn(key, texts)
        self.assertIn("RM_TotalBlindness_Audiobook_Author", texts)

    def test_braille_script_doubles_the_weight_and_keeps_the_rest(self):
        body = "\n        DisplayCategory = SkillBook,\n        Weight = 0.8,\n        SkillTrained = Cooking,"
        script = gen_learning_items.braille_script([("BookCooking1", body)])
        self.assertIn("item BrailleBookCooking1", script)
        self.assertIn("Weight = 1.6,", script)
        self.assertIn("SkillTrained = Cooking,", script)
        self.assertIn("imports", script)


if __name__ == "__main__":
    unittest.main()
