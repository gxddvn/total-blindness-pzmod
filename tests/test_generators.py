"""Generated files match what the generators would write from the installed game."""
import io
import os
import sys
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import gen_learning_items  # noqa: E402


class GeneratorTests(unittest.TestCase):
    @unittest.skipUnless(gen_learning_items.DEFAULT_GAME.is_dir(), "game not installed")
    def test_learning_items_are_up_to_date(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = gen_learning_items.main(["--check"])
        self.assertEqual(code, 0, out.getvalue())

    def test_braille_script_doubles_the_weight_and_keeps_the_rest(self):
        body = "\n        DisplayCategory = SkillBook,\n        Weight = 0.8,\n        SkillTrained = Cooking,"
        script = gen_learning_items.braille_script([("BookCooking1", body)])
        self.assertIn("item BrailleBookCooking1", script)
        self.assertIn("Weight = 1.6,", script)
        self.assertIn("SkillTrained = Cooking,", script)
        self.assertIn("imports", script)


if __name__ == "__main__":
    unittest.main()
