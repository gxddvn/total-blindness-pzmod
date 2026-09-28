#!/usr/bin/env python3
"""Compile-check the mod's GLSL shaders with glslang (Docker toolchain image), before they reach the game.

A broken screen shader blacks out the game for everyone using the mod, so each shader is checked twice:
  1. as written (#version 330, compiled with the compatibility profile the game's code relies on:
     texture2D and gl_FragColor);
  2. as the game converts it for macOS OpenGL 2.1 (media/shaders/README-Shaders.txt): #version 120, no
     layout(location), vertex in/out -> attribute/varying, fragment in -> varying.
#include "util/x" is resolved from the installed game's media/shaders/util/x.glsl, like the game does.

Usage: python3 tools/check_shaders.py [--baseline]   (--baseline also checks vanilla screen.frag)
Exit code 1 if any shader fails.
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD_DIR = ROOT / "Contents" / "mods" / "TotalBlindness"
OUT_DIR = ROOT / "build" / "shader-check"
IMAGE = "total-blindness-lua:latest"
GAME_SHADERS = (Path.home() / "Library" / "Application Support" / "Steam" / "steamapps" / "common" / "ProjectZomboid"
                / "Project Zomboid.app" / "Contents" / "Java" / "media" / "shaders")


def inline_includes(source):
    def replace(match):
        include = GAME_SHADERS / (match.group(1) + ".glsl")
        if not include.is_file():
            raise FileNotFoundError(f"include not found: {include}")
        # Included files carry their own #version line; only the including shader's one may stay.
        return re.sub(r"^\s*#version[^\n]*$", "", include.read_text(encoding="utf-8"), flags=re.M)
    return re.sub(r'^\s*#include\s+"([^"]+)"\s*$', replace, source, flags=re.M)


def as_330(source):
    return re.sub(r"^#version 330\s*$", "#version 330 compatibility", source, count=1, flags=re.M)


def as_mac_120(source, stage):
    source = re.sub(r"^#version 330\s*$", "#version 120", source, count=1, flags=re.M)
    source = re.sub(r"layout\s*\(\s*location\s*=\s*\d+\s*\)\s*", "", source)
    if stage == "vert":
        source = re.sub(r"^(\s*)in(\s+)", r"\1attribute\2", source, flags=re.M)
        source = re.sub(r"^(\s*)out(\s+)", r"\1varying\2", source, flags=re.M)
    else:
        source = re.sub(r"^(\s*)in(\s+)", r"\1varying\2", source, flags=re.M)
    return source


def compile_check(path, label):
    stage = path.suffix.lstrip(".")
    source = inline_includes(path.read_text(encoding="utf-8"))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    failures = 0
    for variant, text in (("330", as_330(source)), ("mac-120", as_mac_120(source, stage))):
        out = OUT_DIR / f"{path.stem}.{variant}.{stage}"
        out.write_text(text, encoding="utf-8")
        proc = subprocess.run(["docker", "run", "--rm", "-v", f"{ROOT}:/repo", "-w", "/repo", IMAGE,
                               "glslangValidator", "-S", stage, out.relative_to(ROOT).as_posix()],
                              capture_output=True, text=True)
        status = "OK  " if proc.returncode == 0 else "FAIL"
        print(f"{status}  {label} [{variant}]")
        if proc.returncode != 0:
            failures += 1
            for line in (proc.stdout + proc.stderr).splitlines():
                if "ERROR" in line or "error" in line:
                    print(f"      {line.strip()}")
    return failures


def vanilla_drift(path):
    """For a modded copy of a vanilla shader: strip the marked mod parts and compare with the game's file."""
    text = path.read_text(encoding="utf-8")
    if "Total Blindness begin" not in text:
        return None
    vanilla = GAME_SHADERS / path.name
    if not vanilla.is_file():
        return f"no vanilla {path.name} to compare with"
    text = re.sub(r"//--- Total Blindness begin.*?//--- Total Blindness end[^\n]*\n\n?", "", text, flags=re.S)
    text = "".join(line for line in text.splitlines(keepends=True) if "//--- Total Blindness hook" not in line)
    if text != vanilla.read_text(encoding="utf-8"):
        return f"vanilla {path.name} has changed since the mod's copy was made: re-sync the copy"
    return None


def main():
    if not shutil.which("docker"):
        print("SKIP  docker not available")
        return 0
    if not GAME_SHADERS.is_dir():
        print(f"SKIP  game shaders not found at {GAME_SHADERS}")
        return 0
    failures = 0
    if "--baseline" in sys.argv:
        failures += compile_check(GAME_SHADERS / "screen.frag", "vanilla screen.frag (baseline)")
    shaders = sorted(p for p in MOD_DIR.rglob("*") if p.suffix in (".frag", ".vert"))
    for shader in shaders:
        failures += compile_check(shader, shader.relative_to(ROOT).as_posix())
        drift = vanilla_drift(shader)
        if drift:
            failures += 1
            print(f"FAIL  {shader.name}: {drift}")
        elif drift is None and "Total Blindness begin" in shader.read_text(encoding="utf-8"):
            print(f"OK    {shader.name} matches vanilla outside the mod's marked block")
    if not shaders:
        print("OK    no mod shaders")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
