#!/usr/bin/env python3
"""Generates the mod's learning content for blind characters (spec v2 §42–45) from the installed game.

Braille books (§43): one braille edition of every vanilla skill book. The item copies the vanilla script
(skill, levels, pages, icon, models) with twice the weight, so it teaches exactly what the printed book does.
Audiobooks (§44–45): one audiobook per skill that has both a skill book and a media XP code, as recorded
media on retail CDs. Vanilla's own media system plays them on any CD player and gives XP to everyone who
hears a line (ISRadioInteractions), so shared listening needs no extra code.

Writes (all generated, do not edit by hand):
  42/media/scripts/TotalBlindness_BrailleBooks.txt           item scripts
  42/media/lua/shared/TotalBlindness/LearningData.lua        braille and audiobook lists for Lua
  and for each language in LANGUAGES (EN, UA), with book and skill names from the game's own translations:
  42/media/lua/shared/Translate/<LANG>/ItemName.json         braille book names ("… (Braille)"), other items
  42/media/lua/shared/Translate/<LANG>/Recorded_Media.json   audiobook names and lines
  and then 42/media/lua/shared/TotalBlindness/Strings.lua (tools/gen_strings.py), which copies those names

Usage: python3 tools/gen_learning_items.py [--check] [--game PATH]
  --check  compare with the committed files instead of writing; exit 1 on a difference.
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MEDIA = ROOT / "Contents" / "mods" / "TotalBlindness" / "42" / "media"
DEFAULT_GAME = Path.home() / ("Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                              "Project Zomboid.app/Contents/Java/media")

BRAILLE_PREFIX = "Braille"
WEIGHT_FACTOR = 2.0       # braille is bulky
AUDIOBOOK_SPAWNING = 2    # rare: vanilla has no rare CDs, so about 10 % of retail CDs are audiobooks
NARRATOR_COLOR = (0.80, 0.80, 0.60)

LANGUAGES = ("EN", "UA")
BRAILLE_SUFFIX = {"EN": "(Braille)", "UA": "(шрифт Брайля)"}

# Names of the mod's other items, written into the same ItemName.json.
EXTRA_ITEM_NAMES = {
    "EN": {"TotalBlindness.OpticNerveSerum": "Optic Nerve Serum (experimental)"},
    "UA": {"TotalBlindness.OpticNerveSerum": "Сироватка для зорового нерва (експериментальна)"},
}

# The audiobook's line codes. Lines 2-9 teach (media code +1 each, 50 XP in vanilla's doSkill, up to the
# sandbox media XP cutoff); the first and last only ease boredom, like vanilla CDs.
LINE_CODES = ["BOR-1"] + ["{code}+1"] * 8 + ["BOR-1"]

# Skill names that read badly in a title, by language and perk (the game's UA "Довга різальна" drops "зброя").
SKILL_NAME_OVERRIDES = {"UA": {"LongBlade": "Довга різальна зброя"}}

# The audiobook's texts; {skill} is the skill's name in that language, as the game's skills panel shows it.
AUDIOBOOK_TEXTS = {
    "EN": {
        "author": "Read by the Kentucky Library for the Blind",
        "extra": "Audiobook",
        "name": "Audiobook: {skill} for Beginners",
        "title": "{skill} for Beginners",
        "lines": [
            "Welcome to {skill} for Beginners, an audiobook for the blind and for anyone with busy hands.",
            "Chapter one. The basics of {skill}, and the words you will hear again and again.",
            "Chapter two. Tools and materials: what they feel like, and how to tell them apart without looking.",
            "Chapter three. Your first attempt at {skill}, step by step, slowly.",
            "Chapter four. Common mistakes, and how to notice them early by touch and by sound.",
            "Chapter five. Safety: what can hurt you, and how to avoid it.",
            "Chapter six. Practice routines you can repeat every day.",
            "Chapter seven. Taking care of your tools and your work.",
            "Chapter eight. Harder tasks, built from the simple ones.",
            "This concludes {skill} for Beginners. Thank you for listening.",
        ],
    },
    "UA": {
        "author": "Читає Бібліотека для незрячих штату Кентуккі",
        "extra": "Аудіокнига",
        "name": "Аудіокнига: {skill} для початківців",
        "title": "{skill} для початківців",
        "lines": [
            "Вітаємо! Це аудіокнига «{skill} для початківців» — для незрячих і для всіх, у кого зайняті руки.",
            "Розділ перший. {skill}: основи і слова, які ви чутимете знову й знову.",
            "Розділ другий. Інструменти й матеріали: які вони на дотик і як розрізнити їх, не дивлячись.",
            "Розділ третій. {skill}: перша спроба, крок за кроком, повільно.",
            "Розділ четвертий. Типові помилки і як помітити їх вчасно — на дотик і на слух.",
            "Розділ п'ятий. Безпека: що може вам зашкодити і як цього уникнути.",
            "Розділ шостий. Вправи, які можна повторювати щодня.",
            "Розділ сьомий. Як доглядати за інструментами й своєю роботою.",
            "Розділ восьмий. Складніші завдання, зібрані з простих.",
            "На цьому аудіокнига «{skill} для початківців» закінчується. Дякуємо, що слухали.",
        ],
    },
}

HEADER_SCRIPT = """/* Generated by tools/gen_learning_items.py from the installed game's skill books. Do not edit.
   Braille editions (spec v2 §43): same skill, levels and pages as the printed book, twice the weight.
   Only blind characters can read them, and they need no light (shared/TotalBlindness/BrailleReading.lua). */
"""


def read(path):
    return path.read_text(encoding="utf-8")


def skill_books(game):
    """Vanilla skill book scripts: [(name, body)] in file order."""
    text = read(game / "scripts" / "generated" / "items" / "literature.txt")
    books = []
    for name, body in re.findall(r"\n    item\s+(\w+)\s*\n    \{(.*?)\n    \}", text, re.S):
        if re.search(r"^\s*SkillTrained\s*=", body, re.M):
            books.append((name, body))
    if not books:
        raise SystemExit("no skill books found; has the game's literature.txt moved?")
    return books


def braille_script(books):
    out = [HEADER_SCRIPT, "module TotalBlindness\n{\n    imports\n    {\n        Base\n    }\n"]
    for name, body in books:
        def weight(match):
            value = float(match.group(2)) * WEIGHT_FACTOR
            return f"{match.group(1)}{value:g},"
        new_body, count = re.subn(r"(\n\s*Weight\s*=\s*)([0-9.]+),", weight, body)
        if count != 1:
            raise SystemExit(f"{name}: expected one Weight line")
        out.append(f"\n    item {BRAILLE_PREFIX}{name}\n    {{{new_body}\n    }}\n")
    out.append("}\n")
    return "".join(out)


def game_translation(game, language, name):
    return json.loads(read(game / "lua" / "shared" / "Translate" / language / f"{name}.json"))


def braille_names(game, books, language="EN"):
    """Braille edition names from the game's own book names in that language.

    A book the game has no name for in another language is left out, so it shows the English name.
    """
    vanilla = game_translation(game, language, "ItemName")
    names = {}
    for name, _ in books:
        base = vanilla.get(f"Base.{name}")
        if base is None:
            if language == "EN":
                raise SystemExit(f"no English name for Base.{name}")
            continue
        names[f"TotalBlindness.{BRAILLE_PREFIX}{name}"] = f"{base} {BRAILLE_SUFFIX[language]}"
    names.update(EXTRA_ITEM_NAMES[language])
    return names


def media_codes(game):
    """Media XP code for each perk, from vanilla ISRadioInteractions (Interactions.CRP = ... Perks.Woodwork)."""
    text = read(game / "lua" / "shared" / "RadioCom" / "ISRadioInteractions.lua")
    return {perk: code for code, perk in re.findall(r"Interactions\.(\w{3}) = function.*?doSkill\(.*?Perks\.(\w+)\)", text)}


def book_perks(game):
    """Perk for each skill book skill, from vanilla XPSystem_SkillBook.lua."""
    text = read(game / "lua" / "server" / "XpSystem" / "XPSystem_SkillBook.lua")
    return dict(re.findall(r'SkillBook\["(\w+)"\]\.perk = Perks\.(\w+)', text))


def perk_names(game, language="EN"):
    """Skill names by translation key suffix (IGUI_perks_<key>) in that language."""
    text = game_translation(game, language, "IG_UI")
    return {key[len("IGUI_perks_"):]: value for key, value in text.items() if key.startswith("IGUI_perks_")}


def skill_name(names, perk, skill):
    """A skill's display name: most perks are named by their id (Woodwork -> "Carpentry"); some by the book's
    skill (PlantScavenging's name is IGUI_perks_Foraging)."""
    return names.get(perk) or names.get(skill)


def audiobooks(game, books):
    """[(skill, perk, code)] for skills with a book series and a media code."""
    skills = []
    for _, body in books:
        skill = re.search(r"^\s*SkillTrained\s*=\s*(\w+)", body, re.M).group(1)
        if skill not in skills:
            skills.append(skill)
    perks, codes = book_perks(game), media_codes(game)
    result = []
    for skill in skills:
        perk = perks.get(skill)
        code = codes.get(perk)
        if perk and code:
            result.append((skill, perk, code))
    return result


def audiobook_translations(books_audio, language, names, english_names):
    """Audiobook names and lines; a skill the game has no name for in that language keeps its English name."""
    texts = AUDIOBOOK_TEXTS[language]
    out = {
        "RM_TotalBlindness_Audiobook_Author": texts["author"],
        "RM_TotalBlindness_Audiobook_Extra": texts["extra"],
    }
    for skill, perk, _ in books_audio:
        name = (SKILL_NAME_OVERRIDES.get(language, {}).get(perk) or skill_name(names, perk, skill)
                or skill_name(english_names, perk, skill) or skill)
        out[f"RM_TotalBlindness_Audiobook_{skill}"] = texts["name"].format(skill=name)
        out[f"RM_TotalBlindness_Audiobook_{skill}_Title"] = texts["title"].format(skill=name)
        for i, text in enumerate(texts["lines"], 1):
            out[f"RM_TotalBlindness_Audiobook_{skill}_{i:02d}"] = text.format(skill=name)
    return out


def learning_data(books, books_audio):
    lines = [
        "---Generated by tools/gen_learning_items.py from the installed game. Do not edit.",
        "---Braille editions of the vanilla skill books (spec v2 §43) and audiobooks (§44–45).",
        "return {",
        f"    braillePrefix = \"TotalBlindness.{BRAILLE_PREFIX}\",",
        "    ---Vanilla skill books that have a braille edition (TotalBlindness.Braille<name>).",
        "    brailleBooks = {",
    ]
    for name, _ in books:
        lines.append(f"        \"{name}\",")
    lines += [
        "    },",
        f"    audiobookSpawning = {AUDIOBOOK_SPAWNING},",
        f"    narratorColor = {{ {NARRATOR_COLOR[0]:.2f}, {NARRATOR_COLOR[1]:.2f}, {NARRATOR_COLOR[2]:.2f} }},",
        "    ---Line codes; {code} is the skill's media XP code (vanilla ISRadioInteractions).",
        "    audiobookLines = {",
    ]
    for code in LINE_CODES:
        lines.append(f"        \"{code}\",")
    lines += [
        "    },",
        "    ---{ skill, perk, media code } per audiobook.",
        "    audiobooks = {",
    ]
    for skill, perk, code in books_audio:
        lines.append(f"        {{ skill = \"{skill}\", perk = \"{perk}\", code = \"{code}\" }},")
    lines += ["    },", "}", ""]
    return "\n".join(lines)


def dump(values):
    return json.dumps(values, indent=4, ensure_ascii=False) + "\n"


def outputs(game):
    books = skill_books(game)
    books_audio = audiobooks(game, books)
    files = {
        MEDIA / "scripts" / "TotalBlindness_BrailleBooks.txt": braille_script(books),
        MEDIA / "lua" / "shared" / "TotalBlindness" / "LearningData.lua": learning_data(books, books_audio),
    }
    english_names = perk_names(game, "EN")
    for language in LANGUAGES:
        translate = MEDIA / "lua" / "shared" / "Translate" / language
        files[translate / "ItemName.json"] = dump(braille_names(game, books, language))
        files[translate / "Recorded_Media.json"] = dump(
            audiobook_translations(books_audio, language, perk_names(game, language), english_names))
    return files, books, books_audio


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--check", action="store_true", help="compare instead of writing")
    parser.add_argument("--game", type=Path, default=DEFAULT_GAME, help="the game's Contents/Java/media folder")
    args = parser.parse_args(argv)
    files, books, books_audio = outputs(args.game)
    stale = []
    for path, content in files.items():
        if args.check:
            if not path.is_file() or read(path) != content:
                stale.append(path)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
    if args.check:
        for path in stale:
            print(f"STALE {path.relative_to(ROOT)}")
        if stale:
            print("Run python3 tools/gen_learning_items.py to regenerate.")
            return 1
        print(f"OK    learning items match the installed game ({len(books)} braille books, "
              f"{len(books_audio)} audiobooks)")
        return 0
    print(f"wrote {len(books)} braille books and {len(books_audio)} audiobooks")
    # the mod's own copy of its texts, item and audiobook names included (the mod's language option)
    import gen_strings
    return gen_strings.main([])


if __name__ == "__main__":
    sys.exit(main())
