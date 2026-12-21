"""Unit tests for the Lua structural checker in tools/validate.py.

Run: python3 -m unittest discover -s tests
"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
from validate import check_lua_source, placeholders, translation_problems  # noqa: E402


def errors(src):
    return [message for _, message in check_lua_source(src)[0]]


class LuaStructureTest(unittest.TestCase):
    def test_valid_blocks(self):
        src = """
local M = {}
function M.f(a)
    for i = 1, 3 do
        while a do a = nil end
    end
    repeat local x = 1 until true
    if a then return 1 elseif not a then return 2 else return 3 end
end
local t = { g = function() do end end, [1] = "x" }
return M
"""
        self.assertEqual(errors(src), [])

    def test_missing_end(self):
        self.assertIn("'function' is never closed", errors("function f()\n  if x then\n  end\n"))

    def test_extra_end(self):
        self.assertIn("'end' without an open function/if/do block", errors("local x = 1\nend\n"))

    def test_remainder_that_may_go_negative(self):
        hint = "'%' in the game's Lua (Kahlua) is Java's remainder"
        for src in ("local d = math.floor(a / b + 0.5) % 8 + 1\n", "local j = (i - 2) % n + 1\n",
                    "local k = obj:method() % 4\n", "local k = (math.floor(k) - 1) % #frames\n"):
            self.assertTrue(any(m.startswith(hint) for m in errors(src)), src)
        for src in ("local j = i % n + 1\n", "local p = (phase + moved * 2) % TWO_PI\n",
                    "local b = ((k * 7 + 3) % 5) / 4\n", "if (a) % 2 == 0 then end\n",
                    "local s = string.format('%d %%', 3)\n"):
            self.assertEqual(errors(src), [], src)

    def test_library_the_game_lacks(self):
        missing = "does not exist in the game's Lua (Kahlua)"
        for src in ("if next(t) == nil then end\n", "local ok = xpcall(f, g)\n", "local r = math.random(3)\n",
                    "local a, b = table.unpack(t)\n", "local s = string.dump(f)\n"):
            self.assertTrue(any(missing in m for m in errors(src)), src)
        for src in ("local n = node.next(1)\n", "local n = list:next()\n", "local function next(t) end\n",
                    "local s = string.rep('-', 3) .. string.format('%d', #t)\n", "for w in string.gmatch(s, 'x') do end\n",
                    "table.sort(t)\nlocal e = table.isempty(t)\n", "local h = math.max(math.huge, 1)\n",
                    "local x = obj.math.random\n"):
            self.assertEqual(errors(src), [], src)

    def test_brackets(self):
        self.assertIn("'(' is never closed", errors("print((1)\n"))
        self.assertIn("unmatched '}'", errors("local t = 1 }\n"))

    def test_keywords_in_strings_and_comments_are_ignored(self):
        src = 'local s = "end if do"\n-- function end\n--[[ if\n do ]]\nlocal l = [==[ end ]==]\n'
        self.assertEqual(errors(src), [])

    def test_escaped_quotes(self):
        self.assertEqual(errors('local s = "a \\" end"\n'), [])

    def test_unterminated_string(self):
        self.assertIn("unterminated string", errors('local s = "abc\nlocal y = 1\n'))

    def test_non_51_syntax(self):
        self.assertIn("operator '//' is not Lua 5.1 (Kahlua)", errors("local x = 5 // 2\n"))
        self.assertIn("'goto' is not Lua 5.1 (Kahlua)", errors("goto continue\n"))

    def test_repeat_until(self):
        self.assertIn("'until' without 'repeat'", errors("until x\n"))

    def test_line_numbers(self):
        found = check_lua_source("local a = 1\n\nfunction f()\n")[0]
        self.assertEqual(found, [(3, "'function' is never closed")])

    def test_non_ascii_text_in_a_string(self):
        """The game's Lua shows "Мова" written as it is broken; its UTF-8 byte escapes and comments are fine."""
        hint = "non-ASCII text in a string shows broken in the game's Lua (Kahlua)"
        self.assertTrue(any(hint in m for m in errors('local a = "Language / Мова"\n')))
        self.assertTrue(any(hint in m for m in errors("local a = [[Мова]]\n")))
        self.assertEqual(errors('-- Мова\nlocal a = "\\208\\156\\208\\190\\208\\178\\208\\176" -- Мова\n'), [])
        self.assertEqual(check_lua_source('\nlocal a = { "x", "й" }\n')[0][0][0], 2)

    def test_names_are_collected(self):
        _, names = check_lua_source("player:hasTrait(t)\n")
        self.assertIn(("hasTrait", 1), names)


class TranslationTest(unittest.TestCase):
    def test_a_literal_percent_must_be_doubled(self):
        self.assertEqual(translation_problems({"a": "Chance: %1%%.", "b": "on %1", "c": "100%%"}), [])
        self.assertEqual(translation_problems({"a": "Chance: %1%."}), ["'a': write a literal % as %%"])
        self.assertEqual(translation_problems({"a": "10 %"}), ["'a': write a literal % as %%"])

    def test_keys_and_placeholders_follow_english(self):
        english = {"a": "Eye surgery on %1", "b": "Hello"}
        self.assertEqual(translation_problems({"a": "Операція на очах: %1"}, english), [])
        self.assertEqual(translation_problems({"a": "Операція на очах"}, english),
                         ["'a': placeholders differ from the English text"])
        self.assertEqual(translation_problems({"z": "Зайве"}, english), ["'z': not in the English file"])

    def test_placeholders_are_read_like_the_game_reads_them(self):
        self.assertEqual(placeholders("on %1, %2%% done"), {"1", "2"})
        self.assertEqual(placeholders("100%%1st"), set(), "%% is a literal percent; the 1 after it is text")

    def test_a_non_text_english_value_does_not_crash_the_check(self):
        self.assertEqual(translation_problems({"a": "%1"}, {"a": 5}), [])

    def test_files_the_game_does_not_format_keep_a_single_percent(self):
        self.assertEqual(translation_problems({"a": "Juice 100%"}, name="ItemName.json"), [])
        self.assertEqual(len(translation_problems({"a": "Juice 100%%"}, name="ItemName.json")), 1)
        self.assertEqual(len(translation_problems({"a": "50% off"}, name="Recorded_Media.json")), 1)
        self.assertEqual(len(translation_problems({"a": "50%% off"}, name="Recorded_Media.json")), 1)


if __name__ == "__main__":
    unittest.main()
