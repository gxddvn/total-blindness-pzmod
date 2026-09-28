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
[TotalBlindness] player 0 entered the game; Total Blindness inactive
```

**Pass:** both lines are present; there is no `[TotalBlindness] ERROR` or `WARN`; there is no Lua error that
mentions `TotalBlindness`. The first line may appear more than once, because the game reloads Lua when mods
are toggled. That is fine.

### T3: the trait (Phase 3)

1. **New Game** → character creation → the traits screen.
2. In the **negative** traits list, find **Total Blindness** with a crossed-out eye icon. Hover over it: the
   tooltip shows the description.
   *Screenshot the list with the tooltip.*
3. Add it. Available points go **up by 12**.
4. Try to add **Deaf** as well. It should be refused, because the two traits are mutually exclusive.
5. Start the game with Total Blindness and wait until you can move. Nothing looks different yet; that is expected.
6. Esc → **Save and quit**. Load the same save again.
7. Start one more new game **without** the trait.

**Expected** in `console.txt`, in this order across the runs:

```
[TotalBlindness] new character for player 0; Total Blindness ACTIVE      <- step 5
[TotalBlindness] player 0 entered the game; Total Blindness ACTIVE       <- step 5
[TotalBlindness] player 0 entered the game; Total Blindness ACTIVE       <- step 6, after loading
[TotalBlindness] new character for player 0; Total Blindness inactive    <- step 7
[TotalBlindness] player 0 entered the game; Total Blindness inactive     <- step 7
```

**Pass:** steps 2–4 behave as described, the log matches (the order of the first two lines may differ), and
there are no `[TotalBlindness] ERROR` lines.

**If it fails**, the most useful things to send are: whether the trait was in the list, what its name looked
like (a raw key such as `UI_trait_totalblindness` means the translation file was not found), and any
console lines that mention `TotalBlindness`, `character_trait_definition` or `registries`.

## Experiments

### E1: SearchMode as the darkness layer (no code needed)

This checks whether the engine's foraging vignette can black out the world while keeping the character
visible. It decides how Phase 4 is built. Use any game; the trait is not needed.

1. In game (launched with `-debug`), open the **debug menu** from the debug button on the left edge of the
   screen → **General** → the **Search** tab.
2. Tick **Override**. If nothing changes, also tick the overlay/enable box at the top of the panel.
3. In the **Override** section:
   - every **Darkness** slider (exterior and interior) → **maximum**;
   - every **Radius** slider → **minimum**;
   - **Blur** and **Desaturation** → maximum.
4. Look around **outdoors in daylight**, **inside a building**, and **at night**. Night is quickest with the
   debug time controls.

**Send:** a screenshot for each of the three situations, plus answers to three questions. Is the world fully
black or only dim? Is your character visible? Is the UI (inventory, health) unaffected?
