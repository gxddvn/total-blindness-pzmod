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
