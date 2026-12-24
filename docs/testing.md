# Testing

In-game tests are run by the owner, normally on the Mac (see
[development.md](development.md#testing-on-the-mac-main-setup)). Static checks (`tools/validate.py`) are no
substitute for them. Claude can play the same steps in a game of its own, off the screen
([tools/pzbridge](../tools/pzbridge/README.md)); how it feels, how hard it is, sound and multiplayer stay with people.

## Before every test

1. Restart the game completely after any change. On Windows, run `git pull` first.
2. The game runs with `-debug`, and **Total Blindness** is enabled under Mods.

## Test save

`tools/testkit/TotalBlindnessTestKit` is a small helper mod for test saves only; `tools/package.py` never packs it.
`~/Zomboid/mods/TotalBlindnessTestKit` links to it, and a save uses it once its `mods.txt` lists
`mod = TotalBlindnessTestKit,` (the owner's Sandbox save `2026-09-29_00-02-15` does since 2026-11-02; its copy
from before is in `~/Zomboid/SaveBackups/Sandbox/`).

- **On the first load** it lays four duffel bags at the character's feet; the loot window lists them by name:
  a weapon of each of the look's 31 classes, guns loaded, with ammo (5d, 5h); a garment of each of its 22 classes
  (5b); braille books, a printed book and a magazine, a CD player with batteries, two audiobook CDs and two plain
  ones, three serums, a map, the surgery tools (17–23, 27); a hammer, nails, planks, a saw and a sledgehammer (7a).
  It also turns god mode on (it stays as last set, across reloads).
- **Right-click anywhere → Total Blindness test:** Echolocation level 0–10 (5 reaches 10 tiles, for 5f); zombies at
  the clicked square: one, two, one knocked down (it gets up), a crawler; a car there with its key, a full tank and a
  charged battery; god mode; a serum in the inventory and forgetting the injections counted (21); **Eyes**, the state
  of each eye (T5); **Sandbox, at
  once** for the options the steps switch (click pause, automatic shortest interval, running-car tiles, the serum's
  chance and guaranteed injection, the surgery chance), changed at once and saved with the world. The debug
  menu's own sandbox editor reaches the mod only after a reload. "Lay the test bags again" gives a fresh set.
- **Right-click anywhere → Total Blindness trailer:** the director, which plays the trailer's clips by itself
  (`docs/release-media.md`, "Director: trailer scenes").
- Its lines in `console.txt` start with `[TotalBlindnessTestKit]` (the director's with `[TotalBlindnessDirector]`).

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
[TotalBlindness] v0.10.0 loaded (game 42.x.x)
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
2. **Expected:** the whole game view is **black**. The only things visible are **your own character**, as a
   white silhouette with rows (design D9), and the UI (inventory, health, hotbar, clock). There is no lit circle
   and no outline of the room. *Screenshot standing still, and one while walking.*
3. Walk, run, and turn in different directions. The silhouette stands where you are, faces where you face, and
   walks or runs with you. Scroll the zoom in and out. Clicks near the character still reach the world, for example
   right-clicking the floor next to you opens a context menu.
4. Esc → **Save and quit** → load the same save: black again, with the silhouette.
5. New game **without** the trait: normal visuals.

**Expected** in `console.txt`: `darkness for player 0: on` in blind games, and none in the game without the
trait.

### T5: the eyes (V32, stage 1)

A character **without** Total Blindness, in a save with the test kit. The kit's link in `~/Zomboid/mods` must point to
the checkout under test. Right-click the world → **Total Blindness test → Eyes** sets the states.

1. **Left eye: blind.** The Info tab of the character panel (J) has a new icon, two eyes with the left one grey and
   struck through, with its name and text on hover. The health panel (H) lists Head with "Left eye: blind", though
   nothing else is wrong there. The left side goes dark (T7).
2. **Left eye: lost.** The icon and the line change to the lost eye.
3. **Right eye: blind.** The world goes black at once, as with the trait, and a click (Z) shows the echo.
4. **Both healthy.** The world is back at once; the icons and the lines are gone.
5. **Left lost, right blind**, then a serum (sandbox: chance 1): the right eye sees again, the left stays lost.
6. **Both lost:** the serum's option is greyed out: "both eyes are gone".
7. Any state, save, quit to the menu, load: the same state.
8. An **old save** with the Total Blindness trait: everything as before, no eye lines in the health panel.
9. Character creation: the four eye traits are in no list.

**Expected log lines:** `eyes of <player>: left …, right …` at each change; no `the eyes in the health panel failed`.

**Played through the bridge (2026-12-24):** all nine steps; 7 with a full restart of the game, 8 on copies of two old saves.

### T6: losing sight and getting it back (V32, stages 3 and 5)

A character who **sees**, in a save with the test kit enabled, on foot and with free ground around. Right-click the world
→ **Total Blindness scenarios** and pick a scene. While it plays, that cause is certain (the world's chance is 100 %),
god mode is off, and clothes don't protect; after it the settings and god mode are back, the wounds are healed and **the
eyes stay as the scene left them**. With both eyes out, the next injury scene first gives both back.
"Both eyes healthy, wounds healed" starts afresh. A scene that ends with "IT DID NOT WORK" is a fault to report.

1. **Zombie scratches an eye** / **tears an eye out** / **scratches both eyes.** A zombie walks up and wounds the head:
   one eye blind; one eye gone; both blind and the world goes black, a click (Z) shows the echo.
2. **Run and fall on stones** / **on broken glass.** Hold Shift and run: after a moment you trip and fall on your face.
   Stones blind an eye, glass destroys it.
3. **Another player with a knife**, one eye or both. Somebody walks up with a hunting knife and stabs you in the head.
4. **A car hits you** (the hit only, without a car) and **Drink bleach** (both eyes blind).
5. **Serum, sure to work:** the blind eyes see again, a lost one stays lost.
6. **Cut an eye out of a zombie yourself.** You get the spoon and two eye containers, and a zombie drops dead next to
   you. Right-click it → **Cut out an eye**; the tooltip gives the chance to ruin it. The eye is in your inventory in a
   container; the body has a second one. For the scene you have First Aid 10; without it, half of the eyes are ruined.
7. **A doctor operates on you.** Someone comes, waits and operates, with the eye you cut out if you have one. **In the kit
   only** the first try works 1 in 2, the second 3 in 4, the third always. A new eye that stays blind is treated by the
   next try. With both eyes healthy, the scene first takes both.
8. **Be the doctor.** A patient lies down next to you, and you get the tools and an eye. Right-click the patient →
   **New left eye for Patient Test** and wait for the operation (about a minute). If the eye stays blind, the menu now
   offers **Eye surgery**, which works for sure here.

With one eye out, its side is dark (T7).

**Expected log lines:** `[TotalBlindnessScenarios] started: …`, then `[TotalBlindness] eyes of <player>: …`, `eye cut out
by …`, `eye transplant by …`; no line with `failed`.

**Played through the bridge (2026-12-24):** all 13 scenes once, each with the eyes it should leave. The protection of
every garment of the game, and the chances by 2000 blows of each kind: a zombie 10 %, a blade 24 %, a fall 9-10 %, a car
10 %, a deadly poison 20 % (always both eyes); both at once about 1 in 10. A closed helmet leaves 2 % of a zombie's blows,
goggles 4 %, glasses 8 %. Three faults were found and fixed: boxing headgear protected the eyes, a gas mask without its
filter did not, and a fall took the eye 0.4 s before the face reached the ground.

**T6 grew by two scenes** (stage 4, below): 15 in all.

### T7: one-eyed sight (V32, stage 2)

A character who **sees**, in daylight, with the test kit: **Total Blindness test → Eyes → Left eye: blind**.

1. **The dark side.** Ahead and to the right everything is as before; to the left and behind the left shoulder it is
   almost black, with a soft edge. The character's body is never covered.
2. **Turning.** Aim (right mouse button) and move the mouse around: the dark follows the look at once, without lagging or
   flickering, at every zoom.
3. **Zombies.** Put some around you (god mode on). One on the dark side is not to be seen, not even its shadow; it
   appears when you turn to it and is gone when you turn away. At arm's length it is always seen.
4. **Both healthy**, then **Right eye: blind**: the same on the other side.
5. **In a building, on the stairs, in a car:** the dark starts at the character there too.
6. **Both healthy:** nothing dark is left and every zombie is back. **Both blind:** black with the echo, as with the trait.
7. Text above heads and the bar of a timed action stay readable over the dark.

**Expected log lines:** `one-eyed sight for player 0: dark on the left`, `… off`; no `one-eyed sight is switched off`.

**Played through the bridge (2026-12-24):** all seven steps, at the zooms 0.5, 0.75, 1 and 1.25. The death
screen shows the whole picture again.

### T8: the infected eye (V32, stage 4)

A character who **sees**, with the test kit.

1. **Scenarios → Infected head wound, left alone.** An eye gets infected: a line above the head, a new trait icon (a red
   eye), and under Head "Left eye: infected, getting worse". The scene then runs 73 hours through at once: the eye is blind,
   not lost, and the serum helps it.
2. **Scenarios → Infected eye: antibiotics and drops cure it.** The character takes a pill, puts in drops, and two hours
   later the eye is clean.
3. **By hand:** Eyes → Left eye: infected, eye drops in the inventory → right-click → **Put in eye drops**. The panel says
   "held back by the drops"; right-click again: greyed out, "The last drops still work". With healthy eyes and no infected
   head wound: greyed out, "No infection for them to fight".
4. Save, quit, load: the eye is infected as far as it was, and the drops still last.

**Expected log lines:** `eyes of <player>: left healthy (infected), …`, `eye drops used by …`; no `eye injuries (infection)
failed`.

**Played through the bridge (2026-12-24):** all four, and the real thing at the game's own pace with time sped up: a wound
infected at a 50 % daily chance reached an eye within a day, went from 0.1 to blind in 72 hours without missing a step, and
one antibiotic with drops cured a fresh infection in about an hour. It showed that one wound infected both eyes within a
day, too often for "both 1 in 10": the second eye's chance is now multiplied by that setting.

### T9: the eyes on a server (V32, stage 6)

Two players on a dedicated server; through the bridge: [Multiplayer](../tools/pzbridge/README.md#multiplayer), one player
in English, one in Ukrainian.

1. **Each cause:** a zombie's scratch on the head, another player's knife, a car driven by the other player, a fall on the
   run over glass, bleach. With the chances at 1 every one takes an eye, and both players' health panels say the same.
2. **`EyeInjuryPvP` off:** the knife wounds the head, the eyes stay whole.
3. **Infection:** drops, then antibiotics. The doctor's panel shows the patient's course, each in their own language. While
   the drops work, "Put in eye drops" is greyed out with the hours left, also after leaving and coming back.
4. **Cures:** the serum; "Eye surgery on..." for someone blind since creation, in a medical room, the patient on the floor;
   an eye cut out of a zombie into the container; a transplant. The tools are used up on both sides.
5. **Death and a new character** with the trait: the other player sees them as blind.
6. **Leave and come back:** the eyes are as they were, and whoever comes in learns everybody else's.

**Expected log lines:** on the server `eyes of <player>: …`, `eye surgery by … on …`, `eye transplant by … on …`,
`eye cut out by …`; no `eye injuries (…) failed` anywhere.

**Played through the bridge (2026-12-24):** all six. The knife (off: two blows and a deep head wound, the eyes whole), a car at
22 km/h, glass, bleach, a zombie's scratch; drops, antibiotics, both injections, the surgery through the menu, the eye cut out
and the transplant; a death with a new blind character; leaving and coming back, a restart of the server. No error of the mod
in the three logs. Two faults were found and fixed on the way: a newcomer did not learn the others' eyes, and any nudge by a
car counted. Two more came from a review of the code, and their fixes were played too: the drops greyed out on a client for
the hours the server knows, also after coming back, and 60 requests at once answered once ([phases.md](phases.md)).

### TF: full test (spec v2)

One session covers everything built so far. It supersedes the v1 plan and the S0 spike. Use **Solo** with
`-debug`, and allow about 45 minutes for A–I. Screenshots go straight into the chat. Don't relaunch the game
afterwards before Claude has read `console.txt`.

**A. Options and character**
1. Main menu → Options → **Mods** tab → **Total Blindness**. It lists the echolocation key (Z), Automatic
   echolocation and Automatic interval (no picture choice any more). *Screenshot.*
2. New Game → Solo → Custom sandbox, if you want to see the **Total Blindness** settings page. Otherwise use
   any preset.
3. Traits screen: **Total Blindness** gives **+12**, and Deaf is excluded in both orders. Take it and start.
4. Open the skills panel. **Echolocation** is under **Survival** at level 0.

**B. Darkness and pulse**

5. Everything is black except your character and the UI. Your character is **you, as the game shows you, in black
   and white** with a white outline (design D11, the [concept](concept/concept-d11-2-own-look.png)): your body (a man's
   or a woman's), skin, hair, beard, hat, bag and clothes with their shapes, in the tones of what you wear (no
   patterns). For a moment after loading it may be the default man in a checked shirt; then it is you. Walk: it walks
   with the game's own stride and its feet keep pace with the ground (they do not slide). Run: the running stride.
   Stop, or push against a wall: it stands. Turn all the way round: it faces each of eight ways and never turns into a
   stick figure (the V24 bug). Sit on a chair, get into a car, sit on the ground: it sits. *Screenshot standing, one
   mid-stride, one sitting.* The bottom-left debug line shows `Echolocation 0 (range 4.0)`.
5a2. **Sharp up close** (design D12, the [concept](concept/concept-d12-sharper.png)): zoom all the way in: your
   figure stays sharp, its edges smooth, its face has eyes and a mouth, its clothes their folds; a pulse's zombie the
   same. *Screenshot zoomed in.*
5b. **Your look follows your clothes:** take off your jacket or shirt, put on a hat or a cap, a hoodie with the hood
   up (the hair goes under it), a backpack (behind you when you face the camera, on your back when you face away), a
   long coat, shorts. Each change shows within a second or two. *Screenshot two outfits.*
5d. **Swings** (design D14, the [concept](concept/concept-d14-combat.png)): with empty hands press attack: your
   figure shoves. Hold a bat (or a pipe, a knife, an axe, a spear, a gun): it shows in your right hand, walking and
   standing too, and each swing or shot shows raised, striking, gone through. Turn round while holding it and swing
   facing each way: it stays in the right hand, and the swing is the game's own every way. *Screenshot mid-swing.*
   Knock a zombie
   down and pulse: it lies on its back or front, as it lies. *Screenshot.*
5e. **Zombies that reel and fall** (design D15, the [concept](concept/concept-d15-1-zombie-hit.png)): hit a zombie
   that is coming at you (a bat or a shove) so it reels back: without clicking, a small ring runs out from the zombie
   itself and shows it flung back, arms up, with what stands next to it; if it falls, another ring a moment later
   shows it lying (on its back after reeling back). Knock one down outright (a heavy weapon, a shot) or kill it: it
   shows going down, then lying. A zombie that only flinches sends no ring; one lying already that you hit sends
   none; one getting up sends none. Shove two at once: two rings, the nearer first. A zombie hit by your car reels or
   falls the same way. In `console.txt` with `-debug`, `DebugOverlay`'s last pulse reads `reel`, `fall` or `land`.
   *Screenshot of the zombie flung back and of it lying.*
5g. **What stands outside** (design D16, the [concept](concept/concept-d16-street.png)): pulse in a street and a park:
   street lamps, stop signs, street and road signs, parking meters and flag poles show as thin posts (a lamp tall with a
   head, a sign with its plate, a meter short); bushes and hedges as rounded crowns on the ground, tall hedges higher;
   trash lying on the ground as two low heaps (a knocked-down stop sign too), while bins and dumpsters stay boxes;
   boulders as one rounded stone over their two or four squares, flat rocks low; gravestones in a cemetery as low slabs.
   No post stands in the middle of a fence. In memory (dim) the posts, bushes, stones and graves stay, the trash does
   not. *Screenshot a street and a stone.*
5h. **What you hold, and a zombie lying at your feet** (design D17, the
   [concept](concept/concept-d17-hands-stomp.png)): hold in turn a hand axe, an axe, a machete, a crowbar, a frying pan,
   a shovel and a shotgun (debug: spawn them): each shows in your right hand as itself (a hand axe with its head, a pan
   round), standing, walking and swinging; none looks like a knife. A weapon from another mod shows as the closest of
   the old seven. Knock a zombie down and, standing over it, press shove (or attack with empty hands): your figure
   raises its knee and stomps, also with a bat in hand. Attack it with a bat, a hammer, a knife, a spear and an axe in
   turn: each strikes down at the floor, bending over it, instead of swinging through the air; a gun still shoots. A
   swing at a zombie standing is the swing as before. *Screenshot the stomp and a strike at the floor.* Then click
   (echolocation) with remembered furniture around: no `MemoryMap` error in `console.txt` (it used to switch spatial
   memory off: «spatial memory (pulse) failed; learning is switched off»).
5f. **A running engine** (design D15, the [concept](concept/concept-d15-2-car-engine.png)): get in a car with Echolocation
   trained high (a click outside reaches 10 tiles or more): before starting it, a click shows that far; the car you
   sit in shows round you and moves with you (no copy of it stays where you clicked); getting in and out sends a
   small ring from the car's door, and once out the car shows where it stands. Start the engine: rings run out
   from the car twice a second, and you see about 4 tiles past the car's body, no further; click: no further either.
   Drive: the rings come faster (four a second from 40 km/h), the picture follows the car, and what you passed fades
   behind; the car never stays behind with you "driving in the air". Stop with the engine running: the rings go on.
   Turn the engine off: the rings stop and a click reaches as far as before. As a passenger with someone else
   driving the same; whoever sits with you shows sitting in the car, not standing behind it. Hit a zombie with the car
   while a ring from the engine is on screen: the zombie's own rings still show. In the sandbox options, `Echolocation in a running car: tiles around it` set to 1 shows only
   the car and a tile round it. *Screenshot driving and standing with the engine on.*
5c. **Crouching** (the [concept](concept/concept-d11-1-crouch.png)): sneak (crouch) standing still: the figure crouches.
   Sneak walking: it walks crouched, the feet keep pace. Crouch next to a wall or a counter: it goes low, as the game
   does by cover, and moves low along it. Run while crouched: it runs crouched. *Screenshot crouched still, sneaking,
   low by a wall.*
5a. **You among the furniture** (the [concept](concept/concept-d10-2-sitting.png)): pulse in a kitchen, then sit at
   the table on its far side (north or west of it) or stand behind a counter: the table or counter in front of you
   covers your legs, the chair's back behind you does not cover you. Sit on a couch: its back, when it is between you
   and the camera, covers you; its seat does not. Walk past a low (cut) wall south of you: it covers your feet. In a
   car you stay drawn over the car. *Screenshot sitting at the table.*
6. Press **Z** indoors and outdoors near trees, a car and a fence (press it twice quickly: a second press within
   0.8 s does nothing, the sandbox's `Echolocation click: pause between clicks`; set to 2 it takes two seconds). You
   hear a double click, and a soft white ring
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
   - surfaces **flash** as the wave reaches them, then settle;
   - the **floor** the wave went over carries the same rows, dimmer than anything standing on it, and fades out
     towards the edge of the range, so the edge is never drawn. Indoors you see the room's floor, outdoors a soft
     patch around you ([concept](concept/concept-g2-floor-room.png)).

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
7. Walls block the pulse: rooms behind a closed door stay black. Open the door and pulse again. Press Z again
   while a picture is still up: the new wave sweeps through it instead of blanking the screen.
7a. **Your own sounds** (design D9, the [concept](concept/concept-g2-sound-echo.png)), without pressing Z:
   - Open a door next to you: a small wave (about 3 tiles) runs out from the door, through it into the next room.
     Close it: a wave from the door on your side only. A window opened or closed: a wave from the window on your
     side (windows stop the wave, open or not). If a click's picture is still up, it stays: only the door's small
     circle is redrawn.
   - Smash a window (right-click → Smash, or hit it with a weapon): a larger wave (about 6 tiles) from the window.
     A zombie smashing or thumping one next to you while you only stand or read is a sound you hear (step 12), not
     a wave.
   - Hammer (barricade a window, build something), saw, break furniture with a sledgehammer: a wave from you,
     larger the louder, again and again while you work (at most twice a second).
   - Shoot (if you have a gun): the largest wave (8 tiles), also while walking. Hit a zombie or swing a weapon: a
     small wave from you.
   - Walking and running make **no** waves, and neither does shouting (Q) or whispering (Q while sneaking).
   - In `-debug` the debug line's `last pulse:` names what sent it: `door`, `window`, `barricade`, `object`,
     `action`, `swing`, `click`, `auto`. *Screenshot: a door's wave beside a click's picture.*

**C. Zombies (snapshot rule)**

8. Pulse near zombies. Each appears as **the game's zombie model in black and white with a red outline**: hunched,
   walking, standing, lunging with its arms out or crawling, facing the way it faced. Every zombie wears the same
   (a white T-shirt and jeans). It stands **where it was at the click** and stays there while fading, darker the
   farther it is, never see-through; a table or a car in front of it covers it. The real zombies must **not** be
   visible, not even flickering. Pulse again: the figures jump to the new positions. Zombies nearby may hear the
   click and come. *Screenshot.*
   - If there are animals nearby (a farm), pulse at them too: white four-legged silhouettes at roughly their size
     (a chicken small, a cow tall). Note what you see.

**D. Skill, automatic mode, furniture**

9. Pulse manually about 30–50 times: Echolocation reaches **level 1**, and the range in the debug line grows.
10. Mods options → **Automatic echolocation** on, interval **0.5 s**: "ping ping ping", every half second
    (the debug line shows `auto every 0.5 s`). Each ping sweeps through the picture: it never goes black between
    pings, and silhouettes change only where the new wave has passed. XP barely moves. Set the interval to
    4 s: slower pings. In a world whose sandbox "Automatic echolocation: shortest interval" is 3, a 0.5 s choice
    gives pings every 3 s and the message "Automatic clicks: every 3.0 s (server minimum)". Type a sentence with
    "z" in the chat: no pulse. Pause the game (Esc) and press Z: no pulse. Switch automatic mode off again.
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

12. Sounds (stand still, don't press Z):
    - A zombie growling **close** to you: its figure (the game's zombie, red outline) appears where you heard it, with
      a faint ring. While
      you keep hearing it, it **stays** and moves to each place it is heard (a short flash each time), turned the
      way it then stood; about 3 s after you last heard it, it fades out over 1.5 s
      ([concept](concept/concept-g2-heard-zombie.png)). Pulse while it is there: the pulse's silhouette of it
      replaces the heard one, and a later sound moves it again. Never two silhouettes of one zombie. A zombie far
      away: only pulsing rings with a short upright line, not a silhouette. The debug line counts the characters
      still heard (`N still heard`).
    - Let a zombie thump a window or a door nearby: its frame appears on the wall where it is, for a moment (a door
      open or closed as it is). Zombies beating on a barricade: its planks. From far away: pulsing rings with a
      short bar. (When you break or open one yourself, step 7a: your own sounds send a wave instead.)
    - A car horn or engine nearby (a car with a key, or one another player drives): a car's body and glass cabin,
      pointing the way the car stood. *Screenshot.*
    - A sound whose source the game does not name (e.g. thunder, if it comes): only pulsing rings, no shape.
    - Louder sounds send more rings and last longer. Your own footsteps and your own car make nothing.

**F. Memory (spec v2 §28–38)**

13. In a small house, pulse (Z) 5–10 times from the same rooms. Then stop pulsing: dim **blue-grey** shapes stay,
    the same solids as a pulse but plain: faint outlines and sparser rows, doorways without their doors, windows with
    their cross, furniture of its kind, stairs as steps. They are much dimmer than a pulse, and zombies are never
    remembered. After a single pulse in a new place nothing stays. Text above your character (an XP note, something
    it says) stays readable over the walls behind you. *Screenshot after some pulses.*
14. Walk the same way (e.g. door → kitchen → door) 5–6 times: a faint dotted path appears along it. Walk on a
    road for a while: a warmer, wider line appears along it.
15. Go upstairs: the ground floor's memory is not drawn there; upstairs starts empty. A pulse sent downstairs is
    not drawn upstairs either. Zombies on the floor above or below (you hear them through the game) are not drawn
    next to you, neither as figures nor as rings (design D13); one coming up the stairs shows once it reaches your
    floor.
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

21. Debug-spawn `TotalBlindness.OpticNerveSerum` (test save: Total Blindness test → Serum → One in my inventory). In
    the inventory it has its own icon, a small vial of teal liquid with an eye on it (not a question mark, not the
    antibiotics). Blind: right-click → "Inject the serum" (about 5 s). The first injection works one time in four
    (design D18), else "Nothing. Still dark."; **the second always works**: the world comes back blurry (Short
    Sighted), the trait list shows Short Sighted instead of Total Blindness, maps work. `console.txt` says
    `serum used by player …: no effect (injection 1, chance 0.25)`, then `cured (injection 2, chance 1)`. To try
    again: Serum → Forget my injections. A sighted character sees the option greyed out.
22. In a new world, loot a laboratory or a military storage room: a serum may be there (log line "serum 1
    placed in …"). Never more than two per world, even after reloading.

**I. Maps and lifecycle**

23. Press **M** or the map button: no map. The minimap does not appear. Right-click a paper map in the
    inventory → Check map: the character says "I can't see a map."
24. Save and quit, then load: black again, the character and Z still work, Echolocation XP is kept, and the
    remembered lines are back where they were.
25. New game **without** the trait: normal visuals, working maps, and Z only opens the seat window by a car. Zombies are visible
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
    початківців», and its chapters play in Ukrainian. Nothing shows a raw key such as `UI_TotalBlindness_…`, and
    nothing shows symbols in place of letters, such as `>2=0 A;V?>B0` for «Повна сліпота» (fixed 2026-12-21:
    `docs/game-api.md`, "Non-ASCII text in Lua").
29a. The mod's language (owner, 2026-12-21). Options › Mods › Total Blindness: the first line is "Language / Мова"
    (by default "Game language / Як у грі"). With the game in Ukrainian pick **English** and apply in a running
    game: the mod's options (once reopened), the halo texts, the context menus, the trait's and the skill's names
    and the mod's description in the Mods list are in English at once, while books and discs keep their names
    until the save is loaded again. Load it again: the braille books, the serum and the audiobook discs are in
    English, those already in the save too; the audiobooks still play in Ukrainian and the sandbox page stays
    Ukrainian. Then the game in English with **Українська** picked: the
    same, the other way round. Then the game in another language (e.g. Deutsch) with **Game language**: the mod is
    in English. `console.txt` in debug mode: `[TotalBlindness] language …` lines, and no line saying a hook was not
    found (`… not found; it stays in the game's language`).

**L. Gamepad (optional, a few minutes; any controller, or a second split-screen player)**

30. As a blind character with a gamepad, hold D-pad right: next to vanilla's entries the wheel shows "Echolocation
    click" and "Automatic echolocation: turn on", each with a sonar icon. Point at the click and release: one pulse,
    as with Z (again only after about a second). Turn automatic echolocation on: pulses start for that player only;
    the wheel now says "turn off". In split-screen, a blind player 2 can do all of this while player 1 keeps the
    keyboard's Z. A sighted character's wheel stays vanilla.

- **In a car** (design D10): get in **as the driver** (the left front door). The game's dashboard shows at the bottom
  of the screen as in a normal game: fuel, engine, speed, the ignition and the lights. As a passenger there is none,
  in vanilla too. `console.txt` says `player 0 in a vehicle: seat N, driver true/false, dashboard shown/hidden`, and
  `dashboard … shown again` if the mod had to show it. Also look at the hotbar, the clock, the moodles and the
  action bar over your head while you do something: all must show over the black.
- **The click key and cars** (0.9.1): next to a car, on foot, Z clicks and no seat window opens; V by the car ›
  **Enter Vehicle** still opens it, and Z then only closes it. Inside, Z opens and closes the seat window and never clicks,
  with the engine on or off. With the click on another key (or a side mouse button) both work everywhere. The FPS
  counter does not come on with a click.
- **A key saved by 0.9.0**: with `keybind|TotalBlindness|echoClick|37` in `~/Zomboid/Lua/ModOptions.ini` the options
  show Z; with another number there, that key. After the options are saved once the line is `echoKey`, and K picked
  then stays K after a restart.

**Send:**
- the screenshots from steps 1, 5, 5a, 6, 7a, 8, 11, 12 and 13, and one from the driver's seat;
- the step number of anything that looked wrong;
- rough FPS while pulsing (step 6) and in automatic mode (step 10), and the debug line's `echo … ms` there.

**Expected log lines:**
- `darkness for player 0: on`;
- `exclusion with base:deaf is mutual`;
- in `-debug`, `DEBUG: pulse (manual|auto): radius …, N shapes, M characters, noise …, T ms`;
- no `echoes of the player's own sounds failed`, `watching doors and windows … failed`, `echoes of weapon swings
  failed` or `drawing the player's silhouette failed`;
- no `figure frames not found` (the figures would be drawn by line), no `drawing pulses again in front of the player
  failed` or `drawing memory again in front of the player failed`;
- `player 0 in a vehicle: seat …` each time you take a seat;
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
