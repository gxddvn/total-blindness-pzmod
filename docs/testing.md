# Testing

In-game tests are run by the owner, normally on the Mac (see
[development.md](development.md#testing-on-the-mac-main-setup)). Static checks (`tools/validate.py`) are no
substitute for them.

## Before every test

1. Restart the game completely after any change. On Windows, run `git pull` first.
2. The game runs with `-debug`, and **Total Blindness** is enabled under Mods.

## What to send back

- **On the Mac:** just say the test is done. Claude reads `~/Zomboid/console.txt` itself. Do not relaunch
  the game before that, because a relaunch overwrites the file.
- **On Windows:** send `%USERPROFILE%\Zomboid\console.txt`, or at least its `TotalBlindness` lines:
  `Select-String -Path $env:USERPROFILE\Zomboid\console.txt -Pattern 'TotalBlindness'`.
- Screenshots of anything visual.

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
4. **Deaf** must now be gone from the negative list. Then check the reverse order: remove Total Blindness,
   add Deaf, and Total Blindness must be gone. Remove Deaf and add Total Blindness back.
5. Start the game with Total Blindness and wait until you can move. Nothing looks different yet; that is expected.
6. Esc → **Save and quit**. Load the same save again.
7. Start one more new game **without** the trait.

**Expected** in `console.txt`, in this order across the runs:

```
[TotalBlindness] exclusion with base:deaf is mutual                     <- at boot; the name may print differently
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
