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

**Expected** in `console.txt`: `darkness for player 0: on` and `avatar on for player 0` in blind games, and
none in the game without the trait.

### TF: full test (spec v2)

One session covers everything built so far. It supersedes the v1 plan and the S0 spike. Use **Solo** with
`-debug`, and allow about 45 minutes for A–I. Screenshots go straight into the chat. Don't relaunch the game
afterwards before Claude has read `console.txt`.

**A. Options and character**
1. Main menu → Options → **Mods** tab → **Total Blindness**. It lists the echolocation key (K), Automatic
   echolocation and Automatic interval (no picture choice any more). *Screenshot.*
2. New Game → Solo → Custom sandbox, if you want to see the **Total Blindness** settings page. Otherwise use
   any preset.
3. Traits screen: **Total Blindness** gives **+12**, and Deaf is excluded in both orders. Take it and start.
4. Open the skills panel. **Echolocation** is under **Survival** at level 0.

**B. Darkness and pulse**

5. Everything is black except your character and the UI. The bottom-left debug line shows
   `Echolocation 0 (range 4.0)`.
6. Press **K** indoors and outdoors near trees, a car and a fence. You hear a double click, and a soft white ring
   runs out from you along the floor, only where the wave can go: walls stop it, so indoors it takes the room's
   shape. What it passes appears in **look G** (design D8, the [concept](concept/concept-fg-room.png)), never the
   game's own picture:
   - every object is a simple solid: its faces black and covered with **level white rows** that line up across the
     whole screen, with thin outlines along every edge and corner (a soft glow on the near ones); nearer objects
     hide what is behind them;
   - walls are slabs; doorways have posts and the wall over them; windows a pane with a cross; fences posts and two
     rails;
   - furniture is of its kind (a table on legs, a chair with its back, a fridge with its doors, a stove with burners,
     a bookcase with books); trees a trunk under a crown; cars a body on wheels under a glass cabin;
   - surfaces **flash** as the wave reaches them, then settle.

   A wall appears tile by tile as the ring passes along it. Walls between you and the camera (south and east of you)
   are drawn low, so they never hide you. The ring **fades before it stops**: nothing marks the edge of the range.
   The picture holds about 1.5 s, then fades over 1.5 s. No textures, no colours but white (and red zombies), no
   circle of the real world.
   - *Screenshots: mid-pulse and at full reveal.*
   - When blindness starts, the screen goes straight to black, never a dark vignette with a clear circle.
   - Seeing **the real world in normal colours** (in a circle or anywhere) means the mod's shader did not load:
     note it and send `console.txt`. There is no fallback picture any more.
   - **Only thin outlines, no black faces or rows** means the game refused the quad call or the rows texture
     ([troubleshooting.md](troubleshooting.md#the-echolocation-picture-looks-wrong)). Note it; the rest still works.
7. Walls block the pulse: rooms behind a closed door stay black. Open the door and pulse again. Press K again
   while a picture is still up: the new wave sweeps through it instead of blanking the screen.

**C. Zombies (snapshot rule)**

8. Pulse near zombies. Each appears as a **solid red silhouette** with red rows across it: head, body, arms
   reaching forward the way it faced. It stands **where it was at the click** and stays there while fading, even
   though the real zombie keeps moving. A crawler lies low; an attacking one leans in. The real zombies must **not**
   be visible, not even flickering. Pulse again: the silhouettes jump to the new positions. Zombies nearby may hear
   the click and come. *Screenshot.*
   - If there are animals nearby (a farm), pulse at them too: white four-legged silhouettes at roughly their size
     (a chicken small, a cow tall). Note what you see.

**D. Skill, automatic mode, furniture**

9. Pulse manually about 30–50 times: Echolocation reaches **level 1**, and the range in the debug line grows.
10. Mods options → **Automatic echolocation** on, interval **0.5 s**: "ping ping ping", every half second
    (the debug line shows `auto every 0.5 s`). Each ping sweeps through the picture: it never goes black between
    pings, and silhouettes change only where the new wave has passed. XP barely moves. Set the interval to
    4 s: slower pings. In a world whose sandbox "Automatic echolocation: shortest interval" is 3, a 0.5 s choice
    gives pings every 3 s and the message "Automatic clicks: every 3.0 s (server minimum)". Type a sentence with
    "k" in the chat: no pulse. Pause the game (Esc) and press K: no pulse. Switch automatic mode off again.
11. In a furnished house, pulse in a kitchen, a living room and a bedroom. Check the shapes against what is
    really there (switch the trait off in debug, or look at a sighted save):
    - tables stand on four legs;
    - chairs and couches have their back on the side away from where they face;
    - a bed is a low long block; a fridge or wardrobe tall, with its doors and handles; a stove shows four burners
      (a washer does not); a bookcase shows its shelves and books;
    - a closed door shows panels and a handle in its frame, an open one its leaf standing into the room;
    - stairs are steps rising the way the stairs go.

    *Screenshot.* The debug line's `echo N solids, M draws, T ms` should stay around a few ms.

**E. Sounds**

12. Sounds (stand still, don't press K):
    - A zombie growling **close** to you: its red silhouette appears where it was, then fades. A zombie far away:
      only pulsing rings with a short upright line, not a silhouette.
    - Knock on / break a window or a door nearby (or let a zombie thump one): its frame appears on the wall
      where it is, for a moment (a door open or closed as it is). Zombies beating on a barricade: its planks.
      From far away: pulsing rings with a short bar.
    - A car horn or engine nearby (a car with a key, or one another player drives): a car's body and glass cabin,
      pointing the way the car stood. *Screenshot.*
    - A sound whose source the game does not name (e.g. thunder, if it comes): only pulsing rings, no shape.
    - Louder sounds send more rings and last longer. Your own footsteps and your own car make nothing.

**F. Memory (spec v2 §28–38)**

13. In a small house, pulse (K) 5–10 times from the same rooms. Then stop pulsing: dim **blue-grey** shapes stay,
    the same solids as a pulse but plain: faint outlines and sparser rows, doorways without their doors, windows with
    their cross, furniture of its kind, stairs as steps. They are much dimmer than a pulse, and zombies are never
    remembered. After a single pulse in a new place nothing stays. Text above your character (an XP note, something
    it says) stays readable over the walls behind you. *Screenshot after some pulses.*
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

In split-screen with two blind players, each one's pulses, sounds and memory must stay inside their own half of
the screen: nothing of player 1's drawing crosses into player 2's view.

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
- rough FPS while pulsing (step 6) and in automatic mode (step 10), and the debug line's `echo … ms` there.

**Expected log lines:**
- `darkness for player 0: on`;
- `avatar on`;
- `exclusion with base:deaf is mutual`;
- in `-debug`, `DEBUG: pulse (manual|auto): radius …, N shapes, M characters, noise …, T ms`;
- no `without fills`, no `echo rows textures not found` (look G draws its black faces and rows);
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
