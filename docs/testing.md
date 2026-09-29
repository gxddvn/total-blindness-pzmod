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

### TF: full test (spec v2)

One session covers everything built so far. It supersedes the v1 plan and the S0 spike. Use **Solo** with
`-debug`, and allow about 45 minutes for A–I. Screenshots go straight into the chat. Don't relaunch the game
afterwards before Claude has read `console.txt`.

**A. Options and character**
1. Main menu → Options → **Mods** tab → **Total Blindness**. It lists the echolocation key (K), Automatic
   echolocation, Automatic interval, and Echolocation picture (Scanned world / Tile snapshot).
   *Screenshot.*
2. New Game → Solo → Custom sandbox, if you want to see the **Total Blindness** settings page. Otherwise use
   any preset.
3. Traits screen: **Total Blindness** gives **+12**, and Deaf is excluded in both orders. Take it and start.
4. Open the skills panel. **Echolocation** is under **Survival** at level 0.

**B. Darkness and pulse**

5. Everything is black except your character and the UI. The bottom-left debug line shows `shader`,
   `Echolocation 0 (range 4.0)`.
6. Press **K** indoors and outdoors near trees, a road, a car and a fence. You hear a double click, and a
   ring expands from you. Inside it the world should show **dark, with white scan lines and bright edges**:
   trees, roads, walls and cars recognizable, dimmer towards the edge. The rings **fade out before they stop**:
   no bright circle stays at the edge of the range. The picture fades after about 3 s.
   - *Screenshots: mid-pulse and at full reveal.*
   - At the moment of enabling (first frames of darkness) and when switching the picture technique, the screen
     should go straight to black, never show a dark vignette with a clear circle.
   - Seeing **normal colours in a clear circle** instead means the mod's shader did not load. Switch Mods
     options → Echolocation picture → **Tile snapshot** and repeat step 6. That is an important result.
7. Walls block the pulse: rooms behind a closed door stay black. Open the door and pulse again. Press K again
   while a picture is still up: the new wave sweeps through it instead of blanking the screen.

**C. Zombies (snapshot rule)**

8. Pulse near zombies. Each appears as a still figure with dark lines **where it was at the click**, in a
   standing pose (not arms spread in a T), and stays there while fading, even though the real zombie keeps
   moving. The real zombies must **not** be visible in the scan, not even flickering. Pulse again: the figures
   jump to the new positions. Zombies nearby may hear the click and come. *Screenshot.*
   - If there are animals nearby (a farm), pulse at them too: they should appear frozen at a natural size, or
     at least not live. Note what you see.

**D. Skill, automatic mode, tile picture**

9. Pulse manually about 30–50 times: Echolocation reaches **level 1**, and the range in the debug line grows.
10. Mods options → **Automatic echolocation** on, interval **0.5 s**: "ping ping ping", every half second
    (the debug line shows `auto every 0.5 s`). Each ping sweeps through the picture: it never goes black between
    pings, and frozen figures change only where the new wave has passed. XP barely moves. Set the interval to
    4 s: slower pings. In a world whose sandbox "Automatic echolocation: shortest interval" is 3, a 0.5 s choice
    gives pings every 3 s and the message "Automatic clicks: every 3.0 s (server minimum)". Type a sentence with
    "k" in the chat: no pulse. Pause the game (Esc) and press K: no pulse. Switch automatic mode off again.
11. Mods options → Echolocation picture → **Tile snapshot**. A pulse redraws the real tiles around you,
    frozen, for about 3 s; cars show as dark car-sized shapes with white lines. *Screenshot.* Switch back.

**E. Sounds**

12. Sounds (stand still, don't press K):
    - A zombie growling **close** to you: a still zombie figure with dark lines appears where it was, then fades.
      A zombie far away: only pulsing rings with a short upright line, not a figure.
    - Knock on / break a window or a door nearby (or let a zombie thump one): the window or door itself
      appears in grey where it is, for a moment. From far away: pulsing rings with a short bar.
    - A car horn or engine nearby (a car with a key, or one another player drives): a dark car-sized shape with
      white lines, pointing the way the car stood. *Screenshot.*
    - A sound whose source the game does not name (e.g. thunder, if it comes): only pulsing rings, no shape.
    - Louder sounds send more rings and last longer. Your own footsteps and your own car make nothing.

**F. Memory (spec v2 §28–38)**

13. In a small house, pulse (K) 5–10 times from the same rooms. Then stop pulsing: faint **blue-grey
    lines** stay where walls are (doors and windows dashed, furniture as small squares), much dimmer than a
    pulse. After a single pulse in a new place nothing stays. *Screenshot after some pulses.*
14. Walk the same way (e.g. door → kitchen → door) 5–6 times: a faint dotted path appears along it. Walk on a
    road for a while: a warmer, wider line appears along it.
15. Go upstairs: the ground floor's memory is not drawn there; upstairs starts empty.
16. Break a wall or move furniture you remember (debug is fine), then pulse there 2–3 times: it fades.

**G. Reading and listening**

17. Blind: right-click any printed book or magazine → "Read" is greyed out ("You are blind: print …").
18. Debug-spawn `TotalBlindness.BrailleBookCarpentry1` (Items List, search "Braille"): it reads, even at night
    in a dark room, and the Carpentry XP multiplier appears as with the printed book. A sighted character
    cannot read it ("Written in braille").
19. Check a bookstore or library shelf (or several houses): braille books turn up, rarer than printed ones.
20. Debug-spawn a few `Base.Disc_Retail` (or loot a music store): now and then one is "Audiobook: … for
    Beginners". Play it in a CD player while blind: the subtitles read the chapters, and the skill gets XP
    ("+ Carpentry" halos) on the teaching lines.

**H. Serum**

21. Debug-spawn `TotalBlindness.OpticNerveSerum`. In the inventory it has its own icon, a small vial of teal
    liquid with an eye on it (not a question mark, not the antibiotics). Blind: right-click → "Inject the serum" (about 5 s). Most
    tries say "Nothing. Still dark."; set the sandbox chance to 1 in a test world to see a cure: the world comes
    back blurry (Short Sighted), the trait list shows Short Sighted instead of Total Blindness, maps work.
    A sighted character sees the option greyed out.
22. In a new world, loot a laboratory or a military storage room: a serum may be there (log line "serum 1
    placed in …"). Never more than two per world, even after reloading.

**I. Maps and lifecycle**

23. Press **M** or the map button: no map. The minimap does not appear. Right-click a paper map in the
    inventory → Check map: the character says "I can't see a map."
24. Save and quit, then load: black again, the character and K still work, Echolocation XP is kept, and the
    remembered lines are back where they were.
25. New game **without** the trait: normal visuals, working maps, and K does nothing. Zombies are visible
    normally (none stays invisible from the previous character).

**J. Two players (split-screen, or a friend on a server; optional, can be a later session)**

Split-screen on one machine works with the usual symlink. A hosted game or a server needs a real copy on every
machine ([development.md → Packaging](development.md#packaging)):
- on the Mac: `python3 tools/package.py --zip --install ~/Zomboid/Workshop/TotalBlindness --replace-link`;
- the other player unzips `build/TotalBlindness.zip` into their `Zomboid/Workshop` (no other copy of the mod there);
- afterwards, on the Mac: `python3 tools/package.py --relink ~/Zomboid/Workshop/TotalBlindness`.

26. One character reads a printed Carpentry 1; the other (blind) stands still next to them in the same room:
    "Listening to the reading" appears, and the listener's Carpentry multiplier grows with the reading.
    Walking away stops it. Both hear an audiobook played nearby and both get its XP.
27. Player B (sighted) right-clicks next to blind player A: "Eye surgery on A" is greyed out and lists what is
    missing, e.g. "First Aid at level 10 or higher." (the sandbox level). Give B First Aid 10 (debug), a scalpel, tweezers, a suture needle and alcohol wipes; go to a
    hospital room; A sits on the floor. The tooltip now reads "A long operation. Chance of success: 25%." (with the
    percent sign, not an error text). The option works: B operates for about a minute. Set the sandbox
    chance to 1 to see a success: A's world returns fully (no blur), the trait is gone.
28. On a server: pulses give Echolocation XP, and after reconnecting it is kept, and so is the memory. Note
    whether other players' name tags show through the darkness (a known limit of the shader picture; the
    server can turn names off).

**K. Ukrainian (optional, about 5 minutes)**

29. Main menu → Options → Language → Українська (restart the game if it asks). The Mods list describes the mod in
    Ukrainian; the trait reads «Повна сліпота»; the mod options, the sandbox page, the context menus and the halo
    texts («Я не бачу карти.») are Ukrainian. A braille book is «… (шрифт Брайля)», an audiobook «Аудіокнига: … для
    початківців», and its chapters play in Ukrainian. Nothing shows a raw key such as `UI_TotalBlindness_…`.

**L. Gamepad (optional, a few minutes; any controller, or a second split-screen player)**

30. As a blind character with a gamepad, hold D-pad right: next to vanilla's entries the wheel shows "Echolocation
    click" and "Automatic echolocation: turn on", each with a sonar icon. Point at the click and release: one pulse,
    as with K (again only after about a second). Turn automatic echolocation on: pulses start for that player only;
    the wheel now says "turn off". In split-screen, a blind player 2 can do all of this while player 1 keeps the
    keyboard's K. A sighted character's wheel stays vanilla.

**Send:**
- the screenshots from steps 1, 6, 8, 11, 12 and 13;
- the step number of anything that looked wrong;
- rough FPS while pulsing (step 6) and in automatic mode (step 10).

**Expected log lines:**
- `darkness for player 0: shader`, then `tiles` after the switch;
- `avatar on`;
- `exclusion with base:deaf is mutual`;
- in `-debug`, `DEBUG: pulse (manual|auto): radius …, N shapes, M characters, noise …, T ms`;
- in `-debug`, up to 8 `DEBUG: OnWorldSound sample: … source=… category=…` lines: they show which sources the
  game really passes. The debug line at the bottom counts sounds as recognized / partial / unknown;
- `spatial memory for player 0: N entries` when a blind character starts; after a reload N is the same as
  before (the debug line shows `memory N (… lines)`);
- `braille books added to N loot entries (ratio 0.5)` when a world loads (N in the hundreds);
- `serum K placed in <room>/<container> at x,y,z` when a serum spawns (at most twice per world).

There must be no `ERROR` from `[TotalBlindness]`. A WARN about `Perks.Echolocation` means `perks.txt` did not
load.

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
