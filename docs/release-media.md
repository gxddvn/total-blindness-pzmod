# Release media: shot list

Stage 3 of [release.md](release.md). The owner records in the game; Claude crops, converts and places the files.
What sells this mod is motion: the wave spreading from the character and the picture fading again. Stills are
the backup, not the main act.

## Before recording

- **Resolution** 1920×1080, the game's default UI scale. Fullscreen or a borderless window, nothing else in frame.
- **A clean screen**: no debug windows, no test-kit menus, no Steam overlay, no cheat badges (god mode, ghost) in the
  frame. Stage a scene with the test kit (`tools/testkit`: zombies, a car, items), close its menus, then record.
- **Keep the picture lit** while recording: in the mod's options set Automatic echolocation on with the interval at
  0.5–1 s, so the scene redraws all the time. Turn it off for the shots that show a single manual click (K).
- **Capture**: stills and GIF frames come from the test kit's photo mode (below). Trailer clips: macOS
  `Cmd+Shift+5` records the screen or a part of it to `.mov`.
- **Where**: one folder, e.g. `~/Desktop/tb-media/`, with the file names below. Send the folder path; Claude does
  the rest (crops, GIFs, sizes). GIFs need `ffmpeg`, which this Mac doesn't have yet; Claude asks before installing it.

## Photo mode in the test kit (screenshots S1–S8 and GIF frames)

The test kit takes the stills and the GIF frames itself: right-click the world › **Total Blindness test** ›
**Photos for the release**, and pick the shot. Right-click where the staging should go: the car for S2, the zombies
for S3, S5 and the GIFs. The kit:

- puts the car or the zombies there;
- hides the interface (except for S8), the mod's debug numbers and automatic clicks;
- sends one click and waits until the wave has reached its full range;
- saves the frame with the game's own screenshot function into `~/Zomboid/Screenshots/` (for example
  `s1-room-123456.png`, or `g1-click-123456-001.png` and on for GIF frames);
- puts everything back and says how many photos it saved.

The kit raises Echolocation to level 10 for each shot (the widest wave, 16 tiles) and gives the character their
level back afterwards. Zoom the camera the way you want it before picking the shot.

Lessons from the first shoot (2026-11-06): the level was 1 then (a 5-tile wave, so G1 and G2 caught nothing),
which the kit now fixes itself. Beyond that:

- S1, S6 and G1 need a furnished house: in an open field the wave has nothing to show.
- S4 needs the camera zoomed in on the character.
- S8: close the debug menu first; it was over the inventory.
- G2: click a spot 4–6 tiles from you, inside the wave's reach.
- Run the game fullscreen at 1920×1080 if the Mac offers it; the shots come out at the game window's size.

S7 (fight) and the GIF bursts take a few seconds: keep playing while they run. S9 and S10 are menus outside the
game world: take those with `Cmd+Shift+4`. Retakes never overwrite: each run gets its own number.

**First time:** take S1 once and say "done". Claude checks the file in `~/Zomboid/Screenshots/` (that the game saved
it, that it is 1920×1080, without the interface) before you shoot the rest. The game's screenshot function is not
used by any vanilla Lua, so this one check comes first.

## Screenshots (8–10, for Steam, Nexus and the README)

| # | File | Scene | What must be visible |
|---|---|---|---|
| S1 | `s1-room.png` | Inside a furnished house, one manual click (K) | walls, door and window frames, furniture by kind, the floor in dimmer lines; the own character in the middle |
| S2 | `s2-street.png` | A street with a car, trees, a fence, a pole | the wave over open ground: the car's solid, trees, fences, poles, bushes |
| S3 | `s3-zombies.png` | 3–5 zombies in front of the character, one click | the frozen figures in black and white with the red outline |
| S4 | `s4-self.png` | Zoomed in on the own character with a weapon in hand | the character in their own look: hair, clothes, bag, the weapon, all in black and white |
| S5 | `s5-hearing.png` | A zombie groaning behind a wall, other noise around | the zombie's silhouette where it was heard, and the pulsing rings of an unknown sound |
| S6 | `s6-memory.png` | A house walked through 5–6 times, between clicks | faint remembered outlines and the dotted usual route |
| S7 | `s7-fight.png` | Hitting or stomping a zombie | the echo of the strike: the zombie reeling or falling |
| S8 | `s8-braille.png` | Inventory with a braille book; or a CD player with an audiobook | the braille edition's name, "Read" working; or the audiobook in the player |
| S9 | `s9-trait.png` | Character creation, traits screen | Total Blindness selected, its +12 and its tooltip |
| S10 | `s10-options.png` | Sandbox options, the Total Blindness page | the mod's settings |

Optional: `s11-car.png`, the echo of a running engine from inside a car; `s12-serum.png`, the Optic Nerve Serum
with its tooltip.

## Trailer (about 45 s, for YouTube, embedded on Steam and Nexus)

Record each clip separately, 5–10 s each, a little longer than its slot; Claude or the owner cuts them together.
Sound matters: keep the game's sound on, the clicks are part of the mod.

| Time | Clip file | What happens | On-screen text |
|---|---|---|---|
| 0:00–0:05 | `t1-first-click.mov` | Black screen. One click (K): the wave reveals a room, then it fades | "You are blind." |
| 0:05–0:12 | `t2-house.mov` | Walking through the house, clicking now and then: rooms appear and fade | — |
| 0:12–0:18 | `t3-street.mov` | Out of the door into the street: car, trees, fences in the wave | — |
| 0:18–0:26 | `t4-zombies.mov` | A click shows frozen zombies; they move in the dark; the next click shows them closer | "Seeing costs noise." |
| 0:26–0:32 | `t5-hearing.mov` | Standing still: a groan behind a wall shows a zombie's silhouette; rings of unknown sounds | "Listen." |
| 0:32–0:38 | `t6-fight.mov` | A fight: each strike's echo shows the zombie reel and fall | — |
| 0:38–0:43 | `t7-living.mov` | A braille book read, an audiobook on a CD player, the map refusing to open | — |
| 0:43–0:48 | title card (Claude makes it) | the icon, "Total Blindness", "Project Zomboid · Build 42 · Steam Workshop" | — |

## GIFs for the README (3, short loops)

| # | File | Clip | Length |
|---|---|---|---|
| G1 | `g1-click.mov` | One click in a room, from black to the fade | 3–4 s |
| G2 | `g2-frozen.mov` | Two clicks a few seconds apart: the zombies' figures jump to where they really are | 4–6 s |
| G3 | `g3-hearing.mov` | A zombie's silhouette and rings appearing from sounds, no click | 3–5 s |

Claude turns these into GIFs about 800 px wide, small enough for GitHub (under ~5 MB each).

## Cutting the trailer

Claude cuts it with `ffmpeg` (owner's choice, 2026-11-04): trims the clips to their slots, adds the on-screen
texts and the title card (made from `docs/art/`), keeps the game's sound, and exports a 1080p MP4 for YouTube.
`ffmpeg` gets installed (Homebrew) when the clips arrive.

## Open questions

- None for now.
