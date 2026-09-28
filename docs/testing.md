# Testing

In-game tests are run by the owner on the Windows PC. Static checks (`tools/validate.py`) run on the
Mac and are no substitute. Setup: [development.md](development.md#one-time-setup-on-the-windows-pc).

## Before every test

1. `git pull` in `%USERPROFILE%\Zomboid\Workshop\TotalBlindness`, then restart the game completely.
2. The game runs with `-debug`, and **Total Blindness** is enabled under Mods.
3. Note the game version shown in the main menu corner (e.g. `42.21.0`).

## What to send back

- The **`[TotalBlindness]` lines** from `%USERPROFILE%\Zomboid\console.txt`. This file holds the current or
  last session; older sessions are in `Zomboid\logs\`.
  PowerShell: `Select-String -Path $env:USERPROFILE\Zomboid\console.txt -Pattern 'TotalBlindness'`
- Any error block that mentions `TotalBlindness`: lines with `ERROR`, `STACK TRACE`, `Exception`, or a file
  path from this mod, plus about 10 lines around them.
- Screenshots of anything visual.
- The game version from step 3.

## Tests

Each phase adds its test here.

### T2: the mod loads (Phase 2)

1. Main menu → **Mods**: **Total Blindness** is listed, with a black poster showing dashed walls. Enable it
   and go back.
2. Start a new singleplayer game with any character and wait until you can move.
3. Quit to the main menu and open `console.txt`.

**Expected** in `console.txt`:

```
[TotalBlindness] v0.1.0 loaded (game 42.x.x)
[TotalBlindness] player 0 entered the game
```

**Pass:** both lines are present; there is no `[TotalBlindness] ERROR` or `WARN`; there is no Lua error that
mentions `TotalBlindness`. The first line may appear more than once, because the game reloads Lua when mods
are toggled. That is fine.
