# Development

## Who does what, where

| Machine | Role |
|---|---|
| Mac (this repo) | Claude writes code, docs and tools; runs `tools/validate.py` and unit tests. The game is not installed here. |
| Windows PC | The owner runs the game, tests each phase, and sends back `console.txt` excerpts and screenshots. |

Changes travel through git: commit on the Mac, push, then `git pull` on the PC.

## One-time setup on the Windows PC

1. Clone the repo **into the Workshop folder**. The folder name `TotalBlindness` matters only for tidiness:

   ```powershell
   cd $env:USERPROFILE\Zomboid\Workshop
   git clone -b development https://github.com/gxddvn/total-blindness-pzmod.git TotalBlindness
   ```

   The mod folder is then `...\Zomboid\Workshop\TotalBlindness\Contents\mods\TotalBlindness`.
2. Make sure there is **no other copy** of the mod: nothing in `Zomboid\mods\TotalBlindness`, and no Workshop
   subscription to it. Copies with the same mod id clash silently.
3. Steam → Project Zomboid → Properties → Launch Options: `-debug`. This enables the debug menu and extra
   error output that the tests rely on.
4. Main menu → **Mods** → enable **Total Blindness**.

## Every test round

```powershell
cd $env:USERPROFILE\Zomboid\Workshop\TotalBlindness
git pull
```

Restart the game completely after pulling; don't rely on "Reset Lua". Then follow the phase's section in
[testing.md](testing.md).

## Checks on the Mac

```bash
python3 tools/validate.py            # structure, metadata, Lua structure, trait id consistency
python3 -m unittest discover -s tests
python3 tools/gen_images.py          # regenerate poster, preview and trait icon
```

`validate.py` has no dependencies. It does a real `luac -p` parse only if `luac` is on PATH; otherwise it does
a structural check (blocks, brackets, strings, non-5.1 syntax, banned Build 41 APIs). Passing it proves
nothing about in-game behaviour.

## Reference sources for the game API

In order of trust (details in [game-api.md](game-api.md)):

1. **Vanilla B42 Lua**: the [community mirror](https://github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua)
   (latest commit B42.20.2). The fastest search streams the tarball:
   `curl -sL https://codeload.github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua/tar.gz/main | ...`.
2. **Vanilla files not in the mirror** (`media/scripts`, translations): copy them from the PC
   (`<Steam>\steamapps\common\ProjectZomboid\media\scripts`) into `reference/` in this repo. That folder is
   git-ignored, because these are the game's files and not ours to publish.
3. **PZwiki**: it blocks plain HTTP fetches (403), so read it in a browser.
4. [Unofficial JavaDocs 42.20](https://demiurgequantified.github.io/ProjectZomboidJavaDocs/) and
   [PZEventDoc](https://github.com/demiurgeQuantified/PZEventDoc). These show what exists in Java, not what Lua uses.

## Conventions

- **Branches:** `development` for ongoing work, `master` for tested phase milestones.
- **Commits:** `<type>(<area>): <past-tense description>`, one line.
  Types are `feat`, `fix`, `ref`, `chore`, `docs` and `test`. One commit per phase at least.
- **Language:** English for code, identifiers, comments and docs.
- **Identifiers:** see [architecture.md](architecture.md#identifiers-never-change-once-shipped). Never
  rename them after they ship.
- **New module:** put it in `shared/TotalBlindness/` if the server could ever need it, otherwise in
  `client/TotalBlindness/`. Make it `return` a table, add it to the module table in architecture.md, and
  wire events only in `Main`.
- **New API use:** add it to game-api.md with its evidence tag before relying on it.
