# Release media: shot list

Stage 3 of [release.md](release.md). The owner records in the game; Claude crops, converts and places the files.
What sells this mod is motion: the wave spreading from the character and the picture fading again. Stills are
the backup, not the main act.

## Before recording

- **Resolution** 1920×1080, the game's default UI scale. Fullscreen or a borderless window, nothing else in frame.
- **A clean screen**: no debug windows, no test-kit menus, no Steam overlay, no cheat badges (god mode, ghost) in the
  frame. Stage a scene with the test kit (`tools/testkit`: zombies, a car, items), close its menus, then record.
- **Keep the picture lit** while recording: in the mod's options set Automatic echolocation on with the interval at
  0.5–1 s, so the scene redraws all the time. Turn it off for the shots that show a single manual click (Z).
- **Capture**: stills and GIF frames come from the test kit's photo mode (below). Trailer clips: the test kit's
  director plays each one by itself (below) while macOS `Cmd+Shift+5` records the screen or a part of it to `.mov`.
- **Where**: one folder, e.g. `~/Desktop/tb-media/`, with the file names below. Send the folder path; Claude does
  the rest (crops, GIFs, sizes) with the Mac's own tools (below), no `ffmpeg`.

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

## Director: trailer scenes (clips t1–t7)

The owner asked for the clips to play themselves (2026-12-21): «щоб я зайшов, включив запис екрану, просто в дебазі
вибрав ... сценарій ... і гра і персонаж сам все зробив». The test kit's director does that: right-click the world ›
**Total Blindness trailer** › a scene › **Play**. A scene:

- takes the character to the place saved for it (or plays where they stand), waits until the world there has loaded
  and turns them to face the scene;
- dresses them in the trailer's clothes (jeans, black jacket, black shoes: the look of concept D11; what is worn
  already stays), gives a baseball bat for the fight, raises Echolocation to 10, switches automatic clicks and the
  mod's debug numbers off, turns god mode on and stops zombies from attacking (they come close and stand; t7 has
  no zombies and skips both, so their badges stay off its screen);
- switches the debug cheat **Invisible** off while it plays: with it on, zombies never see the character, so they
  stand where they appear and make no sound the mod could show;
- hides the interface (not for t7), plays its steps, then puts all of that back, removes the zombies it made and says
  how long it took. A movement key (WASD) stops a scene at once; so does "Stop the scene" in the same menu.

| Scene | Needs | What it plays |
|---|---|---|
| T1 First click | a place in a furnished room | 2 s of black, one click, 5 s for the wave and the fade |
| T2 House | a route through the house | a click, then walks the route with a click every 2.5 s, a last click |
| T3 Street | a route from the door into the street | the same, a click every 2 s |
| T4 Zombies | a place and a target | 4 zombies at the target; three clicks 3 s apart show them closer each time |
| T5 Hearing | a place and a target behind a wall | 3 zombies at the target walk up to the character, no click, 10 s of listening |
| T6 Fight | a place and a target | 2 zombies at the target, a click, then walks up (a click every 2 s), swings at standing ones and stomps fallen ones, up to 30 s |
| T7 Living blind | a place | interface on: reads a braille book for 6 s, then tries a paper map ("can't see the map") |

**Saving a place.** Stand where the camera should start, face the way the scene should look, and right-click the
square where the zombies should appear (T4–T6), then **Save the place**. Without a saved place a scene plays where
the character stands, with the zombies on the square right-clicked to open the menu, or 8 tiles ahead. **Teleport to
its place** goes there without playing; **Forget its place** clears it. Places and routes are kept in the character's
save.

**Recording a route (T2, T3).** Stand at the start, **Record the route from here**, walk it the way the clip should
go (open the doors on the way and leave them open: the walk path-finds between the points), then
right-click › **Stop the route**. A point is kept every 3 tiles and on every floor change; the scene path-finds from
point to point. **Routes: walk / sneak** switches the tempo for both routes: sneaking is slower and shows the
crouching look (running can't be scripted: the game takes it from the keyboard every frame).

**Recording a clip.** Zoom the camera, start `Cmd+Shift+5` (in its Options, turn "Show Mouse Pointer" off), pick the
scene's Play, keep the hands off the keyboard until it says it is done, stop the recording. On Windows the Xbox Game
Bar records instead (`Win+Alt+R` starts and stops; one long recording for many scenes is fine, Claude finds each
take by the hidden interface and the "done after" line); it shows the game's own pointer, so move the mouse into a
corner right after Play. The black start and the end are trimmed when the trailer is cut. A scene removes its own
zombies and the bodies of those it killed; "Remove the zombies and bodies near me" clears anything else left between
takes.

**GIFs come from the same recordings**: G1 from T1, G2 from T4, G3 from T5 (no separate takes). The photo mode's GIF
frames stay as a fallback.

Swings are vanilla's own attack call (`DoAttack`, what a mouse click triggers), stomps the shove with a zombie on
the floor, walking vanilla's "Walk to" path-finding. `console.txt` has a line starting with
`[TotalBlindnessDirector]` for each step that can go wrong.

**First shoot, 2026-12-21 (Windows laptop, Game Bar, the first run of the director in the game).** T2 (the house
take), T3, T4 and T6 came out usable; Claude cut them into `~/Downloads/pzTrailerRef/cuts/`. What it taught:

- **Clear the area before every take** ("Remove the zombies and bodies near me"): zombies left from earlier tests
  stood in almost every scene, and T1 had five of them instead of its black start. T1 goes in a furnished room.
- **The cheat Invisible** was on: the zombies never came, and T5 stayed black for 10 s. The director now switches it
  off, and T5's zombies walk up to the character (a standing zombie is heard in 2 % of the mod's polls, a coming one
  in 35 %).
- **T7 shows the interface**, so the game runs in English, and the Lua console, the FPS counter and the debug
  cheats (Build, the extended health panel) are off. The coordinates and the version in the bottom-right corner of
  debug mode are covered in the cut. The book never opened in that take and nothing said why; the scene now logs
  the reading check and says "the book did not open" when it fails.
- Game Bar recorded about 23 frames a second; set its video frame rate to 60 if the game keeps up.

**Second shoot, the same day.** T1 (a furnished room, the click lights it up) and T5 (three zombies walk up, heard as
silhouettes) came out right: `t1-first-click_take2.mp4` and `t5-hearing_take2.mp4` in the same folder. T7 showed the
real fault: the book did open, but the progress bar and the text above the head ("I can't see a map.") were drawn
under the character's figure, at the height the game gives them, where the figure's head is. The mod's world is now
drawn in the game's text pass, under the game's own text above heads and the progress bar, and the bar is lifted
above the figure's head (`WorldLayer`). Text above the head shows over the top of the head. T7 was shot again after
this change (`t7-living_take3.mp4`, 9 s): the bar shows above the head while the book is read, and "I can't see a
map." over the head. The figure reads standing, with no book in its hands; a reading pose is in the backlog.

## Screenshots (8–10, for Steam, Nexus and the README)

| # | File | Scene | What must be visible |
|---|---|---|---|
| S1 | `s1-room.png` | Inside a furnished house, one manual click (Z) | walls, door and window frames, furniture by kind, the floor in dimmer lines; the own character in the middle |
| S2 | `s2-street.png` | A street with a car, trees, a fence, a pole | the wave over open ground: the car's solid, trees, fences, poles, bushes |
| S3 | `s3-zombies.png` | 3–5 zombies in front of the character, one click | the frozen figures in black and white with the red outline |
| S4 | `s4-self.png` | Zoomed in on the own character with a weapon in hand | the character in their own look: hair, clothes, bag, the weapon, all in black and white |
| S5 | `s5-hearing.png` | A zombie groaning behind a wall, other noise around | the zombie's silhouette where it was heard, and the pulsing rings of an unknown sound |
| S6 | `s6-memory.png` | A house walked through 5–6 times, between clicks | faint remembered outlines and the dotted usual route |
| S7 | `s7-fight.png` | Hitting or stomping a zombie | the echo of the strike: the zombie reeling or falling |
| S8 | `s8-braille.png` | Inventory with a braille book; or a CD player with an audiobook | the braille edition's name, "Read" working; or the audiobook in the player |
| S9 | `s9-trait.png` | Character creation, traits screen | Total Blindness selected, its +12 and its tooltip |
| S10 | `s10-options.png` | Sandbox options, the Total Blindness page | the mod's settings |

**Both languages.** S8, S9 and S10 show the game's own interface: take each twice, with the game in English and in
Ukrainian (the language in the game's Options, then a restart), as `s8-braille-en.png` and `s8-braille-ua.png` and so
on. The other shots have no text in them and serve both languages.

For the losing-sight update (taken 2026-12-24 through the bridge, below):

| # | File | Scene | What must be visible |
|---|---|---|---|
| S11 | `s11-one-eye.png` | A street, the left eye lost | the dark side with its soft edge; zombies only on the seeing side |
| S12 | `s12-health-en.png`, `-ua.png` | The health panel | "Left eye: lost" under Head, the dark side behind |
| S13 | `s13-transplant.png` | Another player operates | the patient on the ground, half of the street still dark |
| S14 | `s14-options-eyes-en.png`, `-ua.png` | The sandbox options, scrolled to the eyes | "Eyes can be hurt" and the chances with their defaults |

Optional: `s15-car.png`, the echo of a running engine from inside a car; `s16-serum.png`, the Optic Nerve Serum
with its tooltip.

**S1–S8 taken from the trailer recordings (2026-12-21).** The clips are 1920×1080, so the photo mode was not needed
for the shots without text. `tools/media/still.swift` takes one exact frame as a PNG, blacks out the FPS counter and
debug lines, and crops. The files are in `docs/media/screenshots/`:

| # | Clip, second | Size | Note |
|---|---|---|---|
| S1 | `t1-first-click_take2`, 2.8 | 1920×1080 | the room at the wave's full reach |
| S2 | `t3-street_take1`, 25.0 | 1920×1080 | the car, a pole, fences, a café's tables, zombies |
| S3 | `t4-zombies_take1`, 7.2 | 1920×1080 | the frozen group with red outlines |
| S4 | `t7-living_take3`, 4.05 | 1280×720 | the figure up close; no weapon in hand, an empty progress bar above the head |
| S5 | `t5-hearing_take2`, 6.0 | 1280×720 | three zombies heard as they walk up |
| S6 | `t2-house_take2`, 0.6 | 1280×720 | the remembered outlines of the house, faint; no usual route in the frame |
| S7 | `t6-fight_take1`, 7.6 | 1920×1080 | a zombie falling under a tree in the strike's echo |
| S8 | `t7-living_take3`, 6.5 | 1280×720 | English only: the braille book and its tooltip, "I can't see a map." |

```sh
swiftc -O tools/media/still.swift -o /tmp/tb-still
C=~/Downloads/pzTrailerRef/cuts; O=docs/media/screenshots; F=0,0,60,22
/tmp/tb-still $C/t1-first-click_take2.mp4 $O/s1-room.png 2.8 --black $F
/tmp/tb-still $C/t3-street_take1.mp4 $O/s2-street.png 25.0 --black $F
/tmp/tb-still $C/t4-zombies_take1.mp4 $O/s3-zombies.png 7.2 --black $F
/tmp/tb-still $C/t7-living_take3.mp4 $O/s4-self.png 4.05 --crop 320,250,1280,720
/tmp/tb-still $C/t5-hearing_take2.mp4 $O/s5-hearing.png 6.0 --crop 380,160,1280,720
/tmp/tb-still $C/t2-house_take2.mp4 $O/s6-memory.png 0.6 --crop 290,50,1280,720
/tmp/tb-still $C/t6-fight_take1.mp4 $O/s7-fight.png 7.6 --black $F
/tmp/tb-still $C/t7-living_take3.mp4 $O/s8-braille-en.png 6.5 --black 479,110,250,17 --black 356,71,240,19 \
  --crop 300,0,1280,720
```

**The menus, from the owner's short recordings (2026-12-21, 18:06–18:33).** The menus are 1920×1080 and the FPS
counter is masked again. The sandbox screen's `*DEV*` preset button only shows in debug mode, so it is masked too.
In the braille shot, the debug `ID:` line of the tooltip is masked:

| File | Recording, second | Size |
|---|---|---|
| `s8-braille-ua.png` | `18-32-27`, 3.5 | 1280×720 |
| `s10-options-en.png` | `18-06-06`, 47.5 | 1920×1080 |
| `s10-options-ua.png` | `18-22-57`, 0.5 | 1920×1080 |

```sh
R=~/Downloads/pzTrailerRef/"Project Zomboid 2026-12-21"; O=docs/media/screenshots; F=0,0,60,22
/tmp/tb-still "$R 18-32-27.mp4" $O/s8-braille-ua.png 3.5 --black 530,161,222,16 --crop 300,0,1280,720
/tmp/tb-still "$R 18-06-06.mp4" $O/s10-options-en.png 47.5 --black $F --black 1092,1044,56,28
/tmp/tb-still "$R 18-22-57.mp4" $O/s10-options-ua.png 0.5 --black $F --black 1135,1044,56,28
```

**S9.** The Ukrainian traits screen recorded on 2026-12-21 (`18-23-31`) showed «Повна сліпота» as
`>2=0 A;V?>B0`. Its description in the tooltip and the mod's description in the Mods list (`18-33-37`) were broken
the same way. The cause was the mod's code: the game's Lua keeps one byte per character of a text written in a Lua
file (`docs/game-api.md`, "Non-ASCII text in Lua"). Fixed the same day (`185a58b`) and checked in the game that
evening: the trait, its tooltip and the Mods list read in Ukrainian (`19-56-30`, `19-57-31`). `s9-trait-ua.png` is
taken from that recording (1920×1080, Total Blindness picked, its +12 and its tooltip):

```sh
/tmp/tb-still "$R 19-57-31.mp4" $O/s9-trait-ua.png 10.5 --black $F
```

`s9-trait-en.png` comes from the owner's recording of 2026-12-22 (`09-14-15`, 30.0: the one moment when the
tooltip is up and the cursor does not cover the trait's name):

```sh
/tmp/tb-still ~/Downloads/pzTrailerRef/"Project Zomboid 2026-12-22 09-14-15.mp4" $O/s9-trait-en.png 30.0 --black $F
```

**S9 was taken again on 2026-12-24** through the bridge, in both languages: the tooltip now says "(Z)". The other stills and
the first trailer do not name the key.

**All of S1–S10 are taken.** The README shows eight of them, the English ones. The Mods list screen was not used: its
`Path` line shows the Windows user's folder, so mask it if that screen is ever needed.

## Trailer (about 45 s, for YouTube, embedded on Steam and Nexus)

Record each clip separately, 5–10 s each, a little longer than its slot; Claude or the owner cuts them together.
The director's scenes T1–T7 (above) play these clips; the file names stay as below.
Sound matters: keep the game's sound on, the clicks are part of the mod.

| Time | Clip file | What happens | On-screen text |
|---|---|---|---|
| 0:00–0:05 | `t1-first-click.mov` | Black screen. One click (Z): the wave reveals a room, then it fades | "You are blind." |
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

The trailer is cut with the Mac's own AVFoundation, no `ffmpeg` (owner's choice, 2026-12-21; the 2026-11-04 plan
was `ffmpeg`, which would have needed Homebrew). `tools/media/trailer.swift` reads `tools/media/trailer.json`: which
clip, from which second to which, the on-screen texts and the black boxes over debug text. It joins the clips with
short dips to black, keeps the game's sound with the same fades, and ends on the icon with
"Project Zomboid · Build 42 · Steam Workshop" under it (the icon already carries the name). The trailer is in English
only (the owner, 2026-12-21: «трейлер робимо на англ»).

```sh
swiftc -O tools/media/trailer.swift -o /tmp/tb-trailer
R=~/Downloads/pzTrailerRef
M=~/"Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media/music"
afconvert "$M/theme2.ogg" $R/cuts/theme2.wav -f WAVE -d LEI16@48000
/tmp/tb-trailer tools/media/trailer.json $R/cuts $R/total-blindness-trailer-music.mp4
```

The cut (2026-12-21, liked by the owner on 2026-12-22, then given music), 53.6 s, 1920×1080, H.264 with AAC sound,
about 49 MB:

| Time | Clip, seconds used | Text |
|---|---|---|
| 0:00–0:05.7 | `t1-first-click_take2`, 0.2–5.9 | "You are blind." |
| 0:05.7–0:12.9 | `t2-house_take2`, 1.2–8.4 | — |
| 0:12.9–0:19.3 | `t3-street_take1`, 19.6–26.0 | — |
| 0:19.3–0:27.3 | `t4-zombies_take1`, 2.4–10.4 | "Seeing costs noise." |
| 0:27.3–0:34.1 | `t5-hearing_take2`, 1.8–8.6 | "Listen." |
| 0:34.1–0:40.5 | `t6-fight_take1`, 2.6–9.0 | — |
| 0:40.5–0:49.1 | `t7-living_take3`, 0.3–8.9 | — |
| 0:49.1–0:53.6 | the icon and the subtitle | — |

The game's FPS counter was on during both shoots and sits in the top-left corner of every clip, so a black box
covers it (in T7 three narrow ones, around the interface's round button). T7 keeps the interface, so three more black
boxes cover what debug mode adds: the coordinates and the version in the bottom-right corner, the item ID line in the
book's tooltip, and an ID card whose name came out in Ukrainian in the English inventory. Turn the FPS counter off
before any new take. The texts are drawn into pictures first: a `CATextLayer` stays empty when AVFoundation renders
offline on macOS. The sound is the game's own, quiet (about −30 to −55 dB a second, the fight louder).

**Music** (the owner, 2026-12-22: the game's own music somewhere in the background). It is `theme2.ogg`, which the game
calls "EA: Theme 2": the Early Access music, a plain file in the game's `media/music`. The menu of 42.23 plays
something else, from an FMOD bank. The track starts at 0:00.9, so its loud entry (12.0 s into it) falls on the cut to
the street; it fades to almost nothing for "Listen." and comes back with the fight. The levels are in `trailer.json`
(`music`, dB by the trailer's second). The track itself stays out of this repository. The cut without music is kept
as `total-blindness-trailer.mp4`.

The game's terms (`terms and conditions.txt` in its folder, 2.2) allow its music in creative work that promotes the
game, if it is non-commercial and carries their wording. So: no monetisation on the video, the wording below in its
description, and a credit line on the last card.

**On YouTube** (Steam and Nexus show a trailer by its YouTube link): <https://youtu.be/V3sfhQjuX-4>, uploaded by the
owner on 2026-12-22 as Unlisted, with this title, description and cover. It stays Unlisted (the owner's decision, 2026-12-22): it plays
from the links and on the Steam page. Monetisation stays off. Title: `Total Blindness — Project Zomboid mod trailer (Build 42)`. Description:

```text
You are blind. Click your tongue and the echo draws the room for a moment. Zombies hear the clicks too.

Total Blindness is a free trait mod for Project Zomboid, Build 42.
Steam Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185
GitHub: https://github.com/gxddvn/total-blindness-pzmod

Music: Project Zomboid, The Indie Stone.
Thanks to The Indie Stone for creating Project Zomboid (https://projectzomboid.com/), which made this possible. This
is an unofficial fan production for non-commercial purposes made under the Indie Stone Terms:
https://projectzomboid.com/blog/support/terms-conditions/
```

The `Steam Workshop:` line was added here on 2026-12-22, after the upload; the owner adds it on YouTube.

The cover is `docs/art/youtube-cover-1280x720.png`: S3 with the icon's eye and the mod's name, drawn by
`tools/media/thumbnail.swift` (the owner asked for one, 2026-12-22). Its bottom right corner stays empty, because
YouTube puts the video's length there.

```sh
swiftc -O tools/media/thumbnail.swift -o /tmp/tb-thumbnail
/tmp/tb-thumbnail docs/media/screenshots/s3-zombies.png docs/art/icon-master-2048.png docs/art/youtube-cover-1280x720.png
```

**GIFs** come from the clips through `tools/media/gif.swift` (AVFoundation frames, ImageIO writes the GIF), 12 frames a
second, 800 px wide, looping, into `docs/media/` for the README:

```sh
swiftc -O tools/media/gif.swift -o /tmp/tb-gif
C=~/Downloads/pzTrailerRef/cuts
/tmp/tb-gif $C/t1-first-click_take2.mp4 docs/media/g1-click.gif 1.4 5.8 12 800 380 240 1280 720
/tmp/tb-gif $C/t4-zombies_take1.mp4 docs/media/g2-frozen.gif 3.0 7.8 12 800 32 18 1888 1062
/tmp/tb-gif $C/t5-hearing_take2.mp4 docs/media/g3-hearing.gif 2.4 7.4 12 800 320 180 1280 720
```

G1 is 1.5 MB, G2 1.1 MB, G3 0.1 MB. The last four numbers crop the frame (x, y, width, height) before scaling; every
crop leaves the FPS counter out.

## The trailer of the losing-sight update

Played, filmed and cut by Claude through `tools/pzbridge` (2026-12-24; the owner: «ти міг сам вже зробити і знімки, і
трейлер»). Nothing is staged with pictures: the zombie walks up, the fall is the game's own, the eye comes out of a body by
the mod's action. For the film only, the chances are certain, the character is a surgeon, the fog is off, and the wound
lands on the head when the zombie arrives. The surgeon is the test kit's person, for the bridge has no second player.

```sh
python3 tools/pzbridge/pz.py up --film --language EN && python3 tools/pzbridge/pz.py world --at 11930 6890 0
python3 tools/media/film_losing_sight.py                       # six clips to ~/Zomboid-bridge/Films, about 2 minutes
swiftc -O tools/media/trailer.swift -o /tmp/tb-trailer         # theme2.wav next to the clips, as above
/tmp/tb-trailer "$PWD/tools/media/trailer-losing-sight.json" <clips folder> build/media/trailer-losing-sight.mp4
```

| Time | Clip | Text |
|---|---|---|
| 0:00-0:08 | `claw`: a walk, a zombie, half of the world goes dark | "You can still see." |
| 0:08-0:15.5 | `one-eye`: turning; zombies come out of the dark side | "Lose an eye, lose half the world." |
| 0:15.5-0:18.3 | `fall`: running, broken glass, black | - |
| 0:18.3-0:26.2 | `echo`: clicks, a zombie coming closer; no music | "Lose both, and listen." |
| 0:26.2-0:30.2 | `harvest`: an eye out of a zombie's body | "There is a way back." |
| 0:30.2-0:36.3 | `surgery`: the dark half is gone | "It takes a zombie's eye and a friend's hands." |
| 0:36.3-0:40.8 | the icon and the subtitle | - |

40.8 s, 1920×1080, 60 fps, stereo, about 74 MB; `build/media/`, not in git. The music is the same track from its second 36,
under the same terms. `gain` in the JSON changes a clip's own sound: the echo's clicks are 7 dB louder, the strike and the
fall quieter, so that nothing clips.

## Open questions

- None for now.
