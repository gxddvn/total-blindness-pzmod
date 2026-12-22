#!/usr/bin/env python3
"""Static checks for the Total Blindness mod. Standard library only.

Catches mistakes that would otherwise cost an in-game test round:
  - missing or misplaced files, wrong folder case, empty files
  - broken mod.info / workshop.txt / JSON, wrong image sizes
  - Lua: unbalanced blocks and brackets, non-5.1 syntax, Build 41 APIs
    (a structural check; real parsing too if `luac` is on PATH)
  - trait id drift between registries.lua, scripts, translations and the icon
  - unknown phase statuses in docs/phases.md

Passing this proves nothing about in-game behaviour; see docs/testing.md.

Usage: python3 tools/validate.py        (exit code 1 on any FAIL)
"""
import json
import re
import shutil
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_ID = "TotalBlindness"
MOD_DIR = ROOT / "Contents" / "mods" / MOD_ID
VERSION_DIR_PATTERN = re.compile(r"^\d+(\.\d+){0,2}$")
NEGATIVE_TRAITS = {"totalblindness:totalblindness"}
BANNED_LUA_NAMES = {
    "HasTrait": "Build 41 string trait check; use player:hasTrait(<CharacterTrait>)",
    "TraitFactory": "Build 41 trait API; B42 uses media/registries.lua + character_trait_definition",
    "loadstring": "removed in 42.20.4",
    "loadstream": "removed in 42.20.4",
}
KAHLUA_UNSUPPORTED_OPS = {"//", "::", "<<", ">>", "&", "~", "|"}
# What the game's Lua (Kahlua) has of Lua 5.1's library [bytecode: se/krka/kahlua/stdlib BaseLib, TableLib, StringLib,
# j2se/MathLib, and the game's own stdlib.lua]. Lua 5.1 has more, and the tests' Lua 5.1 has all of it: a call to
# what is missing fails only in the game (next() switched spatial memory off in game, 2026-10/11).
KAHLUA_MISSING_GLOBALS = {"next", "xpcall", "load", "loadfile", "dofile", "gcinfo", "newproxy", "module"}
KAHLUA_LIBRARIES = {
    "string": {"sub", "char", "byte", "lower", "upper", "reverse", "format", "find", "match", "gsub", "trim", "split",
               "sort", "contains", "len", "rep", "gmatch"},
    "table": {"concat", "insert", "remove", "newarray", "pairs", "isempty", "wipe", "ipairs", "sort"},
    "math": {"pi", "huge", "abs", "acos", "asin", "atan", "atan2", "ceil", "cos", "cosh", "deg", "exp", "floor", "fmod",
             "frexp", "ldexp", "log", "log10", "modf", "pow", "rad", "sin", "sinh", "sqrt", "tan", "tanh", "max", "min"},
}
LUA_KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil",
                "not", "or", "repeat", "return", "then", "true", "until", "while"}
# Kahlua's % is Java's remainder, a - (int)(a / b) * b (KahluaThread.primitiveMath): -1 % 8 is -1, not 7 as in Lua 5.1,
# and the tests' Lua 5.1 cannot show it. A left side that may go negative (a call's result, or a group with a minus)
# is an error: the mod wraps such values with FigureSprites.wrap.
REMAINDER_HINT = ("'%' in the game's Lua (Kahlua) is Java's remainder, negative for a negative left side: "
                  "use FigureSprites.wrap or keep the left side a plain name or a group without '-'")
# The game's Lua compiler keeps one byte per character of a literal (LexState.save), so "о" (U+043E) shows as ">";
# the tests' Lua 5.1 reads bytes and cannot show it (docs/game-api.md, "Non-ASCII text in Lua").
NON_ASCII_HINT = ("non-ASCII text in a string shows broken in the game's Lua (Kahlua): write its UTF-8 bytes as "
                  "decimal escapes, \"\\208\\156\" for \"М\" (tools/gen_strings.py lua_string)")
WRONG_CASE_DIRS = {"Common", "Media", "Lua", "Client", "Server", "Shared", "Scripts", "Textures", "Sound", "UI"}
PHASE_STATUSES = {"TODO", "IN PROGRESS", "BLOCKED", "COMPLETE"}

results = []


def report(level, message):
    results.append((level, message))


def rel(path):
    return path.relative_to(ROOT).as_posix()


def png_size(path):
    data = path.read_bytes()[:24]
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", data[16:24])


# The game's Workshop uploader takes a square 256 or 512 preview (SteamWorkshopItem.validatePreviewImage, 42.21,
# mirrored in tools/package.py); the poster follows the same sizes.
SQUARE_IMAGE = ((256, 256), (512, 512))


def check_png(path, expected, level="WARN"):
    """expected: one (width, height) or a tuple of allowed ones."""
    allowed = expected if isinstance(expected[0], tuple) else (expected,)
    if not path.is_file():
        report(level, f"{rel(path)}: missing")
        return
    size = png_size(path)
    if size is None:
        report("FAIL", f"{rel(path)}: not a PNG")
    elif size not in allowed:
        report(level, f"{rel(path)}: {size[0]}x{size[1]}, expected " + " or ".join(f"{w}x{h}" for w, h in allowed))


def read_key_values(path):
    """Parse key=value files (mod.info, workshop.txt). Repeated keys are kept as lists."""
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values.setdefault(key.strip(), []).append(value.strip())
    return values


# --- Lua lexing -----------------------------------------------------------------------------

class LuaSyntaxError(Exception):
    def __init__(self, line, message):
        super().__init__(message)
        self.line = line
        self.message = message


LONG_BRACKET = re.compile(r"\[(=*)\[")
NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
NUMBER = re.compile(r"0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?")
OPS = sorted(["...", "..", "==", "~=", "<=", ">=", "//", "::", "<<", ">>", "+", "-", "*", "/", "%", "^",
              "#", "&", "~", "|", "<", ">", "=", "(", ")", "{", "}", "[", "]", ";", ":", ",", "."],
             key=len, reverse=True)


def lua_tokens(src):
    """Yield (kind, value, line) with kind in {name, number, string, op}. Comments are dropped."""
    i, line, n = 0, 1, len(src)
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c in " \t\r\f\v":
            i += 1
            continue
        if src.startswith("--", i):
            m = LONG_BRACKET.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, m.end())
                if j < 0:
                    raise LuaSyntaxError(line, "unterminated long comment")
                line += src.count("\n", i, j)
                i = j + len(close)
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j
            continue
        m = LONG_BRACKET.match(src, i)
        if m:
            close = "]" + m.group(1) + "]"
            j = src.find(close, m.end())
            if j < 0:
                raise LuaSyntaxError(line, "unterminated long string")
            yield "string", src[i:j + len(close)], line
            line += src.count("\n", i, j)
            i = j + len(close)
            continue
        if c in "'\"":
            start_line = line
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    if j + 1 < n and src[j + 1] == "\n":
                        line += 1
                    j += 2
                    continue
                if src[j] == "\n":
                    raise LuaSyntaxError(start_line, "unterminated string")
                j += 1
            if j >= n:
                raise LuaSyntaxError(start_line, "unterminated string")
            yield "string", src[i:j + 1], start_line
            i = j + 1
            continue
        m = NAME.match(src, i)
        if m:
            yield "name", m.group(), line
            i = m.end()
            continue
        m = NUMBER.match(src, i)
        if m and m.group():
            yield "number", m.group(), line
            i = m.end()
            continue
        for op in OPS:
            if src.startswith(op, i):
                yield "op", op, line
                i += len(op)
                break
        else:
            raise LuaSyntaxError(line, f"unexpected character {c!r}")


def check_lua_source(src):
    """Return (errors, names_used). Errors are (line, message)."""
    errors, names = [], []
    blocks, brackets = [], []
    closing = {")": "(", "]": "[", "}": "{"}
    tokens, opened = [], {}  # opened: index of a ')' -> index of its '('
    try:
        for kind, value, line in lua_tokens(src):
            tokens.append((kind, value, line))
            if kind == "string" and any(ord(char) > 127 for char in value):
                errors.append((line, NON_ASCII_HINT))
            elif kind == "op":
                if value in "([{":
                    brackets.append((value, line, len(tokens) - 1))
                    if value == "(" and missing_global_called(tokens):
                        errors.append((line, f"'{tokens[-2][1]}' does not exist in the game's Lua (Kahlua)"))
                elif value in closing:
                    if brackets and brackets[-1][0] == closing[value]:
                        opened[len(tokens) - 1] = brackets.pop()[2]
                    else:
                        errors.append((line, f"unmatched '{value}'"))
                elif value in KAHLUA_UNSUPPORTED_OPS:
                    errors.append((line, f"operator '{value}' is not Lua 5.1 (Kahlua)"))
                elif value == "%" and remainder_may_go_negative(tokens, opened):
                    errors.append((line, REMAINDER_HINT))
            elif kind == "name":
                names.append((value, line))
                library = library_of(tokens)
                if library is not None and value not in KAHLUA_LIBRARIES[library]:
                    errors.append((line, f"'{library}.{value}' does not exist in the game's Lua (Kahlua)"))
                if value in ("function", "if", "do", "repeat"):
                    blocks.append((value, line))
                elif value == "end":
                    if blocks and blocks[-1][0] != "repeat":
                        blocks.pop()
                    else:
                        errors.append((line, "'end' without an open function/if/do block"))
                elif value == "until":
                    if blocks and blocks[-1][0] == "repeat":
                        blocks.pop()
                    else:
                        errors.append((line, "'until' without 'repeat'"))
                elif value == "goto":
                    errors.append((line, "'goto' is not Lua 5.1 (Kahlua)"))
    except LuaSyntaxError as e:
        errors.append((e.line, e.message))
        return errors, names
    errors += [(line, f"'{kw}' is never closed") for kw, line in blocks]
    errors += [(line, f"'{b}' is never closed") for b, line, _ in brackets]
    return errors, names


def not_a_member(tokens, index):
    """Whether the name at `index` stands on its own: not after '.' or ':' (a field or a method)."""
    return index < 0 or tokens[index][:2] not in (("op", "."), ("op", ":"))


def missing_global_called(tokens):
    """Whether the '(' just read calls a Lua 5.1 global the game's Lua lacks (not a field, a method or a definition)."""
    if len(tokens) < 2 or tokens[-2][0] != "name" or tokens[-2][1] not in KAHLUA_MISSING_GLOBALS:
        return False
    return not_a_member(tokens, len(tokens) - 3) and (len(tokens) < 3 or tokens[-3][:2] != ("name", "function"))


def library_of(tokens):
    """The library ("string", "table", "math") whose member the name just read is, or None."""
    if len(tokens) < 3 or tokens[-2][:2] != ("op", ".") or tokens[-3][0] != "name":
        return None
    library = tokens[-3][1]
    return library if library in KAHLUA_LIBRARIES and not_a_member(tokens, len(tokens) - 4) else None


def remainder_may_go_negative(tokens, opened):
    """Whether the left side of the '%' just read (the last token) is a call's result or a group with a minus."""
    close = len(tokens) - 2
    if close < 0 or tokens[close][:2] != ("op", ")") or close not in opened:
        return False
    start = opened[close]
    if any(t[:2] == ("op", "-") for t in tokens[start + 1:close]):
        return True
    before = tokens[start - 1] if start > 0 else None
    return before is not None and ((before[0] == "name" and before[1] not in LUA_KEYWORDS)
                                   or before[:2] in (("op", ")"), ("op", "]")) or before[0] == "string")


# --- checks ---------------------------------------------------------------------------------

def check_layout():
    if not MOD_DIR.is_dir():
        report("FAIL", f"{rel(MOD_DIR)}: mod folder missing")
        return []
    if not (MOD_DIR / "common").is_dir():
        report("WARN", f"{rel(MOD_DIR)}/common: missing (template keeps it with a .placeholder)")
    for path in MOD_DIR.rglob("*"):
        if path.is_dir() and path.name in WRONG_CASE_DIRS:
            report("FAIL", f"{rel(path)}: folder names are case-sensitive; use lowercase")
    version_dirs = sorted(p for p in MOD_DIR.iterdir() if p.is_dir() and VERSION_DIR_PATTERN.match(p.name))
    if not version_dirs:
        report("WARN", f"{rel(MOD_DIR)}: no version folder (e.g. 42/) yet; the game will not list the mod")
    return version_dirs


def check_mod_info(version_dir):
    path = version_dir / "mod.info"
    if not path.is_file():
        report("FAIL", f"{rel(path)}: missing")
        return
    info = read_key_values(path)
    for key in ("id", "name", "poster", "versionMin"):
        if key not in info:
            report("FAIL" if key != "versionMin" else "WARN", f"{rel(path)}: no '{key}='")
    if info.get("id", [None])[0] != MOD_ID:
        report("FAIL", f"{rel(path)}: id must stay '{MOD_ID}' (changing it breaks saves and dependencies)")
    config = version_dir / "media" / "lua" / "shared" / MOD_ID / "Config.lua"
    logged = re.search(r'VERSION = "([^"]*)"', config.read_text(encoding="utf-8")) if config.is_file() else None
    if logged and [logged.group(1)] != info.get("modversion"):
        report("FAIL", f"{rel(config)}: VERSION {logged.group(1)} (the line in console.txt) is not mod.info's modversion")
    for poster in info.get("poster", []):
        check_png(version_dir / poster, SQUARE_IMAGE, level="FAIL" if not (version_dir / poster).is_file() else "WARN")


def check_workshop():
    path = ROOT / "workshop.txt"
    if not path.is_file():
        report("WARN", "workshop.txt: missing (needed only for Workshop upload)")
    else:
        info = read_key_values(path)
        for key in ("version", "title", "visibility"):
            if key not in info:
                report("WARN", f"workshop.txt: no '{key}='")
    check_png(ROOT / "preview.png", SQUARE_IMAGE)


def check_files():
    for path in MOD_DIR.rglob("*"):
        if path.is_file() and path.stat().st_size == 0 and path.name != ".placeholder":
            report("FAIL", f"{rel(path)}: empty file")
    for path in MOD_DIR.rglob("*.json"):
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (ValueError, UnicodeDecodeError) as e:
            report("FAIL", f"{rel(path)}: invalid JSON: {e}")
            continue
        if "Translate" in path.parts:
            if not isinstance(data, dict) or not all(isinstance(v, str) for v in data.values()):
                report("FAIL", f"{rel(path)}: translation file must be a flat object of strings")
            if path.stem.endswith("_" + path.parent.name):  # e.g. UI_EN.json inside EN/
                report("WARN", f"{rel(path)}: since 42.15 the language code is not part of the file name")


DOCKER_IMAGE = "total-blindness-lua:latest"  # built from tools/lua/Dockerfile


def lua_parse_errors(paths):
    """Parse Lua files with a real Lua 5.1 compiler: local luac, else the Docker image.

    Returns (tool name, list of error lines), or (None, []) when no compiler is available.
    """
    if not paths:
        return None, []
    luac = shutil.which("luac5.1") or shutil.which("luac")
    relative = [rel(p) for p in paths]
    if luac:
        command, tool = [luac, "-p"], Path(luac).name
    else:
        docker = shutil.which("docker")
        if not docker or subprocess.run([docker, "image", "inspect", DOCKER_IMAGE],
                                        capture_output=True).returncode != 0:
            return None, []
        command = [docker, "run", "--rm", "-v", f"{ROOT}:/repo", "-w", "/repo", DOCKER_IMAGE, "luac5.1", "-p"]
        tool = f"luac5.1 in Docker ({DOCKER_IMAGE})"
    errors = []
    for path in relative:  # one file per call, so every broken file is reported
        proc = subprocess.run(command + [path], capture_output=True, text=True, cwd=ROOT)
        if proc.returncode != 0:
            errors.append(proc.stderr.strip() or proc.stdout.strip())
    return tool, errors


def check_lua():
    lua_files = sorted(MOD_DIR.rglob("*.lua"))
    for path in lua_files:
        src = path.read_text(encoding="utf-8")
        errors, names = check_lua_source(src)
        for line, message in errors:
            report("FAIL", f"{rel(path)}:{line}: {message}")
        for name, line in names:
            if name in BANNED_LUA_NAMES:
                report("FAIL", f"{rel(path)}:{line}: '{name}': {BANNED_LUA_NAMES[name]}")
    tool, parse_errors = lua_parse_errors(lua_files)
    for message in parse_errors:
        report("FAIL", message)
    parser = f"structural check + {tool}" if tool else "structural check only (no luac or Docker image)"
    report("OK", f"Lua: {len(lua_files)} file(s), {parser}")


def strip_script_comments(text):
    return re.sub(r"/\*.*?\*/", "", text, flags=re.S)


def check_traits(version_dir):
    media = version_dir / "media"
    registries = media / "registries.lua"
    registered = []
    if registries.is_file():
        registered = re.findall(r'CharacterTrait\.register\(\s*"([^"]+)"\s*\)', registries.read_text(encoding="utf-8"))
    definitions = {}
    for script in sorted((media / "scripts").rglob("*.txt")) if (media / "scripts").is_dir() else []:
        text = strip_script_comments(script.read_text(encoding="utf-8"))
        for trait_id, body in re.findall(r"character_trait_definition\s+(\S+)\s*\{(.*?)\}", text, flags=re.S):
            props = dict(re.findall(r"(\w+)\s*=\s*([^,\n]*?)\s*,", body))
            definitions[trait_id] = (script, props)
    if not registered and not definitions:
        return
    translation_path = media / "lua" / "shared" / "Translate" / "EN" / "UI.json"
    translations = {}
    if translation_path.is_file():
        try:
            translations = json.loads(translation_path.read_text(encoding="utf-8"))
        except ValueError:
            pass  # reported by check_files
    else:
        report("FAIL", f"{rel(translation_path)}: missing (trait names are looked up here)")

    for trait_id in registered:
        if trait_id not in definitions:
            report("FAIL", f"{rel(registries)}: '{trait_id}' is registered but has no character_trait_definition")
        if not re.fullmatch(r"[a-z0-9_]+:[a-z0-9_]+", trait_id):
            report("WARN", f"'{trait_id}': expected lowercase 'namespace:name'")
    for trait_id, (script, props) in definitions.items():
        where = rel(script)
        if trait_id not in registered:
            report("FAIL", f"{where}: '{trait_id}' is defined but not registered in media/registries.lua")
        if props.get("CharacterTrait") != trait_id:
            report("FAIL", f"{where}: CharacterTrait must equal the definition id '{trait_id}'")
        for key in ("UIName", "UIDescription"):
            value = props.get(key)
            if not value:
                report("FAIL", f"{where}: '{trait_id}' has no {key}")
            elif value not in translations:
                report("FAIL", f"{where}: {key} '{value}' is not in {rel(translation_path)}")
        try:
            cost = int(props.get("Cost", ""))
        except ValueError:
            report("FAIL", f"{where}: '{trait_id}' Cost is missing or not an integer")
        else:
            if trait_id in NEGATIVE_TRAITS and cost >= 0:
                report("FAIL", f"{where}: '{trait_id}' is a negative trait; Cost must be < 0 (got {cost})")
        icon = media / "ui" / "Traits" / f"trait_{trait_id.split(':')[-1]}.png"
        check_png(icon, (18, 18))

    # Lua code looks traits up by id string; every id in our namespace must be a registered one.
    namespaces = {trait_id.split(":")[0] for trait_id in registered}
    for lua_file in sorted((media / "lua").rglob("*.lua")) if (media / "lua").is_dir() else []:
        text = lua_file.read_text(encoding="utf-8")
        for line_no, line in enumerate(text.splitlines(), 1):
            for literal in re.findall(r"[\"']([a-z0-9_]+:[a-z0-9_]+)[\"']", line):
                if literal.split(":")[0] in namespaces and literal not in registered:
                    report("FAIL", f"{rel(lua_file)}:{line_no}: '{literal}' is not registered in media/registries.lua")
    report("OK", f"traits: {len(definitions)} defined, {len(registered)} registered")


def check_references(version_dir):
    """Files named in scripts exist; our getText keys exist in the English translations."""
    media = version_dir / "media"
    scripts = media / "scripts"
    for script in sorted(scripts.rglob("*.txt")) if scripts.is_dir() else []:
        text = strip_script_comments(script.read_text(encoding="utf-8"))
        for ref in re.findall(r"file\s*=\s*(media/[^,\s]+)", text):
            if not (version_dir / ref).is_file() and not (MOD_DIR / "common" / ref).is_file():
                report("FAIL", f"{rel(script)}: '{ref}' does not exist in 42/ or common/")
        # Icon = X shows the texture Item_X: the game's packs first, then media/textures/Item_X.png ([bytecode]).
        for icon in re.findall(r"^\s*Icon\s*=\s*([\w.]+)\s*,?\s*$", text, flags=re.M):
            pngs = [d / "media" / "textures" / f"Item_{icon}.png" for d in (version_dir, MOD_DIR / "common")]
            found = [png for png in pngs if png.is_file()]
            for png in found:
                check_png(png, (32, 32))
            if not found and icon.startswith(MOD_ID):
                report("FAIL", f"{rel(script)}: icon '{icon}' has no media/textures/Item_{icon}.png")
    keys = {}
    translate = media / "lua" / "shared" / "Translate" / "EN"
    for path in sorted(translate.glob("*.json")) if translate.is_dir() else []:
        try:
            keys.update(json.loads(path.read_text(encoding="utf-8")))
        except ValueError:
            pass  # reported by check_files
    for lua_file in sorted((media / "lua").rglob("*.lua")) if (media / "lua").is_dir() else []:
        for line_no, line in enumerate(lua_file.read_text(encoding="utf-8").splitlines(), 1):
            for key in re.findall(r'"((?:UI|IGUI)_TotalBlindness_\w+|UI_trait_totalblindness\w*)"', line):
                if key not in keys:
                    report("FAIL", f"{rel(lua_file)}:{line_no}: translation key '{key}' is missing from Translate/EN")


def placeholders(text):
    """The %1..%9 in a text, read left to right like the game's `%%|%([1-9])`: in "%%1" the 1 is literal."""
    return {digit for digit in re.findall(r"%%|%([1-9])", text) if digit}


# How the game shows each file's texts ([bytecode] Translator, MediaData). getText turns %1 into %1$s and formats
# the text with Java's String.format, so there a literal % is written %% ("%1%% full", as vanilla does). Item
# names and Mod.json are read as they are (getItemNameFromFullType, readModTranslation): there %% would show
# doubled. Recorded media is both: formatted in the player's language, raw as its English copy (getTextMediaEN).
RAW_FILES = {"ItemName.json", "Mod.json"}
MIXED_FILES = {"Recorded_Media.json"}


def translation_problems(values, english=None, name=""):
    """Problems in one translation file's {key: text}; `name` is the file name (see RAW_FILES).

    Given the English file of the same name, a key English lacks and placeholders that differ from the English
    text are problems too.
    """
    problems = []
    for key, text in values.items():
        if not isinstance(text, str):
            continue
        if name in RAW_FILES:
            if "%%" in text:
                problems.append(f"'{key}': the game shows this file as written, so %% stays doubled; write %")
        elif name in MIXED_FILES:
            if "%" in text:
                problems.append(f"'{key}': avoid %: the game shows this text both formatted and as written")
        elif "%" in re.sub(r"%%|%[1-9]", "", text):
            problems.append(f"'{key}': write a literal % as %%")
        if english is not None:
            if key not in english:
                problems.append(f"'{key}': not in the English file")
            elif isinstance(english[key], str) and placeholders(text) != placeholders(english[key]):
                problems.append(f"'{key}': placeholders differ from the English text")
    return problems


def load_translation(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (ValueError, UnicodeDecodeError):
        return None  # reported by check_files
    return data if isinstance(data, dict) else None


def check_translations(version_dir):
    """Every language against English: known file names, no extra keys, the same placeholders, and %% for %.

    Mod.json (the mod list's name and description) has no English file: English comes from mod.info.
    """
    translate = version_dir / "media" / "lua" / "shared" / "Translate"
    if not (translate / "EN").is_dir():
        return
    english = {p.name: load_translation(p) or {} for p in sorted((translate / "EN").glob("*.json"))}
    for name, values in english.items():
        for problem in translation_problems(values, name=name):
            report("FAIL", f"{rel(translate / 'EN' / name)}: {problem}")
    for language in sorted(p for p in translate.iterdir() if p.is_dir() and p.name != "EN"):
        missing = 0
        files = sorted(language.glob("*.json"))
        for path in files:
            values = load_translation(path)
            if values is None:
                continue
            reference = english.get(path.name)
            if reference is None and path.name != "Mod.json":
                report("FAIL", f"{rel(path)}: there is no Translate/EN/{path.name} to translate")
                continue
            for problem in translation_problems(values, reference, path.name):
                report("FAIL", f"{rel(path)}: {problem}")
            missing += len(set(reference or {}) - set(values))
        for name in sorted(set(english) - {p.name for p in files}):
            missing += len(english[name])
        if missing:
            report("WARN", f"{rel(language)}: {missing} key(s) are not translated and show in English")
        else:
            report("OK", f"{rel(language)}: every English key is translated")


def parse_script_value(raw):
    raw = raw.strip()
    if raw in ("true", "false"):
        return raw == "true"
    try:
        return float(raw)
    except ValueError:
        return raw


def check_settings(version_dir):
    """sandbox-options.txt, Settings.DEFAULTS and the Sandbox translations agree; perks have names."""
    media = version_dir / "media"
    sandbox = media / "sandbox-options.txt"
    settings_lua = media / "lua" / "shared" / "TotalBlindness" / "Settings.lua"
    translate = media / "lua" / "shared" / "Translate" / "EN"
    if sandbox.is_file():
        text = strip_script_comments(sandbox.read_text(encoding="utf-8"))
        options = {}
        for name, body in re.findall(r"option\s+TotalBlindness\.(\w+)\s*\{(.*?)\}", text, flags=re.S):
            match = re.search(r"default\s*=\s*([^,\n]+)", body)
            options[name] = parse_script_value(match.group(1)) if match else None
        defaults = {}
        if settings_lua.is_file():
            lua = settings_lua.read_text(encoding="utf-8")
            block = re.search(r"Settings\.DEFAULTS\s*=\s*\{(.*?)\n\}", lua, flags=re.S)
            if block:
                defaults = {k: parse_script_value(v) for k, v in re.findall(r"(\w+)\s*=\s*([^,\n]+),", block.group(1))}
        for name in sorted(set(options) | set(defaults)):
            if name not in options:
                report("FAIL", f"{rel(settings_lua)}: '{name}' is not in media/sandbox-options.txt")
            elif name not in defaults:
                report("FAIL", f"{rel(sandbox)}: '{name}' has no default in Settings.DEFAULTS")
            elif options[name] != defaults[name]:
                report("FAIL", f"'{name}': sandbox default {options[name]} differs from Settings.DEFAULTS {defaults[name]}")
        keys = {}
        sandbox_json = translate / "Sandbox.json"
        if sandbox_json.is_file():
            try:
                keys = json.loads(sandbox_json.read_text(encoding="utf-8"))
            except ValueError:
                pass
        for key in ["Sandbox_TotalBlindness"] + [f"Sandbox_TotalBlindness_{n}" for n in options]:
            if key not in keys:
                report("FAIL", f"{rel(sandbox_json)}: missing translation '{key}'")
        report("OK", f"sandbox options: {len(options)} defined")
    perks = media / "perks.txt"
    if perks.is_file():
        ig_ui = {}
        if (translate / "IG_UI.json").is_file():
            try:
                ig_ui = json.loads((translate / "IG_UI.json").read_text(encoding="utf-8"))
            except ValueError:
                pass
        text = strip_script_comments(perks.read_text(encoding="utf-8"))
        for name, body in re.findall(r"perk\s+(\w+)\s*\{(.*?)\}", text, flags=re.S):
            match = re.search(r"translation\s*=\s*(\w+)", body)
            if not match:
                report("FAIL", f"{rel(perks)}: perk '{name}' has no translation")
            elif f"IGUI_perks_{match.group(1)}" not in ig_ui:
                report("FAIL", f"{rel(perks)}: 'IGUI_perks_{match.group(1)}' is missing from Translate/EN/IG_UI.json")


def check_phases():
    path = ROOT / "docs" / "phases.md"
    if not path.is_file():
        report("WARN", "docs/phases.md: missing")
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) == 4 and cells[0].isdigit() and cells[3] not in PHASE_STATUSES:
            report("FAIL", f"docs/phases.md: phase {cells[0]} has unknown status '{cells[3]}'")


def main():
    version_dirs = check_layout()
    for version_dir in version_dirs:
        check_mod_info(version_dir)
        check_traits(version_dir)
        check_references(version_dir)
        check_settings(version_dir)
        check_translations(version_dir)
    if MOD_DIR.is_dir():
        check_files()
        check_lua()
    check_workshop()
    check_phases()

    for level, message in results:
        print(f"{level:4}  {message}")
    fails = sum(1 for level, _ in results if level == "FAIL")
    warns = sum(1 for level, _ in results if level == "WARN")
    print(f"\n{'FAILED' if fails else 'PASSED'}: {fails} fail, {warns} warning(s)")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
