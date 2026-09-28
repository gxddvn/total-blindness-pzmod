# Development

## Who does what, where

| Machine | Role |
|---|---|
| Mac (this repo) | Main setup. Claude writes code, docs and tools and runs the checks. The owner plays and tests here too. Project Zomboid 42.21.0 runs natively (arm64). |
| Windows PC | Optional second test machine. It also hosts the co-op server. |

## Testing on the Mac (main setup)

The game's Workshop folder holds a **symlink to this repo**, so every change is live after a game restart.
There is nothing to copy and nothing to pull:

```bash
ln -s /Users/gxddvn/GithubPersonal/total-blindness-pzmod ~/Zomboid/Workshop/TotalBlindness
```

- Launch option `-debug` is set in Steam (Properties → Launch Options).
- The log is `~/Zomboid/console.txt`. Claude reads it directly, so there is no need to send it.
- Vanilla game files for API lookups are at
  `~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media`.

## One-time setup on the Windows PC (optional)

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

1. **The installed game** (42.21.0) on the Mac: all vanilla `media/lua`, `media/scripts` and translations.
   Path above. Search it with `grep -rn`; never copy it into the repo.
2. **Vanilla B42 Lua mirror** ([GitHub](https://github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua),
   42.20.2). It is useful for diffing against the previous version.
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
