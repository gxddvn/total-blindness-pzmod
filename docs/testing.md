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

### T4: darkness (Phase 4)

Use **Solo**, not Host: multiplayer is not supported yet (troubleshooting.md).

1. **New Game** → Solo → traits screen. While you are there, finish T3 steps 3–4 (+12 points, and Deaf
   excluded in both orders). Then take Total Blindness and start.
2. **Expected:** the whole game view is **black**. The only things visible are **your own character**
   and the UI (inventory, health, hotbar, clock). There is no lit circle and no outline of the room.
   *Screenshot standing still, and one while walking.*
3. Walk, run, and turn in different directions. The character should stand where you are, face where you
   face, and walk or run in place of the real one. Scroll the zoom in and out. Clicks near the character
   still reach the world, for example right-clicking the floor next to you opens a context menu.
4. If the character is offset or the wrong size: hold **Shift** and press `[` / `]` (smaller or bigger),
   `;` / `'` (feet up or down), `,` / `.` (model zoom) until it matches. The values go to `console.txt`
   and Claude copies them into the config.
5. Esc → **Save and quit** → load the same save: black again, with the character.
6. New game **without** the trait: normal visuals.

**Expected** in `console.txt`: `darkness on for player 0` and `avatar on for player 0` in blind games, and
none in the game without the trait.

### S0: rendering spike for spec v2 (about 10 minutes, run this first)

Answers which technique the v2 "scanned world" is built on ([v2-assessment.md](v2-assessment.md) §3, §6).
It needs **Solo**, `-debug` and a character **with** Total Blindness. The keys work only in debug mode.

1. **F7 (shader scan mode).** The screen stays black and your character is visible. Now press **K** near
   buildings, trees, a road, and zombies if possible. Each K sends a wave from you. Inside it the world
   should appear **dark, with white horizontal scan lines and bright edges**, then fade after about 3 s.
   - Seeing **normal colours inside a clear circle** instead means the mod's shader did not load, which is
     an important result.
   - *Screenshots: one mid-wave, one at full reveal near trees or a house.*
2. **F9 (hide live zombies), with F7 still on.** Press K near zombies again. Do the zombies still appear in
   the scan? *Screenshot.* Press F9 again to switch it off.
3. **F7** again switches shader mode off, back to the black canvas. Then press **F8 (tile snapshot)**.
   Floors, walls, furniture and trees within 6 tiles should appear in their real look for 5 s and fade,
   without following anything that moves. *Screenshot.*
4. Say "done". Don't relaunch the game before `console.txt` has been read: the log says what each
   experiment did, how many sprites were drawn, and how fast.

**Answers needed:**
- (1) Did the scanned look appear, and are trees, roads, walls and zombies recognizable?
- (2) Were zombies hidden?
- (3) Did the tile snapshot draw correctly?
- Rough FPS during each.

### TF: full test (phases 3–12)

One session covers everything built so far. Use **Solo** with `-debug`, and allow about 20 minutes.
Screenshots go straight into the chat. Don't relaunch the game afterwards before Claude has read
`console.txt`.

**A. Character creation (Phase 3)**
1. New Game → Solo. On the traits screen, find **Total Blindness** among the negative traits (crossed-eye
   icon). Hover over it for the description, and take a screenshot.
2. Add it: points go **up by 12**.
3. **Deaf** must disappear from the list. Remove Total Blindness, add Deaf: Total Blindness must disappear.
   Remove Deaf and add Total Blindness again. Start the game.

**B. Darkness and your character (Phase 4)**

4. Everything is **black** except your character and the UI. The bottom-left corner shows the debug line
   `Total Blindness echoes … dashes …`.
5. Walk, run, turn and zoom. The character stays under you, faces your way, and walks or runs. If it is
   offset or the wrong size, hold **Shift** and use `9`/`0` (size), `;`/`'` (feet), `,`/`.` (model zoom).
6. Right-click the floor right next to you: the context menu still opens.

**C. Click echolocation (Phases 6–8, 12)**

7. Press **K** indoors. You hear a double click. White dashed outlines spread out from you over about half a
   second, then fade over 2–3 s: walls, doors (a frame with an opening), windows (a pane), furniture (boxes).
8. Nothing behind a wall appears. Open a door and click next to it: the wave now reaches the next room.
9. Go outside and click near trees (trunk and canopy), fences (low rectangles) and cars (blocky boxes).
10. Press K quickly several times: at most one click every 1.2 s.
11. Click near a zombie in the open. It shows as a brief dashed standing figure, and it hears the click
    and comes towards you.

**D. Hearing (Phases 9–11)**

12. Stand still while zombies wander nearby. Faint widening rings appear near them now and then, more
    often as one approaches. A zombie's ring has a short vertical tick.
13. Make world noise: slam a door, break a window, fire a gun if you have one. Each makes a ring near its
    source. Quiet or far sounds are fainter and land less precisely.

**E. Performance and lifecycle**

14. Click in a large building or a dense street. Note the FPS, and the debug line's `dashes` and
    `last click: … ms`.
15. Esc → **Save and quit** → load: black again, with the character, and K works.
16. New game **without** the trait: normal visuals, and K does nothing.

**Send:**
- screenshots from steps 1, 4, 7, 9 and 12;
- anything that looked wrong, with the step number;
- a rough FPS for step 14.

**Expected log lines:** `darkness on`, `avatar on`, `exclusion with base:deaf is mutual`, and in `-debug`
`DEBUG: click: N shapes in M ms` and three `DEBUG: OnWorldSound sample:` lines (step 13). There must be no
`ERROR` from `[TotalBlindness]`. A `WARN … switching to renderPoly` is acceptable if the picture looks right.

## Experiments

### E1: SearchMode as the darkness layer (no code needed)

Superseded by T4, which applies SearchMode automatically. It remains useful for trying values by hand
before they go into `Config.darkness`. Use any game; the trait is not needed.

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
