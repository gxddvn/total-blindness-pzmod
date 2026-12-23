# Troubleshooting

## Logs

| File | Contents |
|---|---|
| `~/Zomboid/console.txt` (Mac) or `%USERPROFILE%\Zomboid\console.txt` (Windows) | Current or last session: our `[TotalBlindness]` lines and Lua errors |
| `~/Zomboid/Logs/` or `%USERPROFILE%\Zomboid\Logs\` | Earlier sessions |

Useful searches: `TotalBlindness`, `ERROR`, `STACK TRACE`, `Exception`.
With `-debug`, Lua errors also show an on-screen error counter.

## The mod is not in the Mods list

- **Wrong folder.** This file must exist:
  `%USERPROFILE%\Zomboid\Workshop\TotalBlindness\Contents\mods\TotalBlindness\42\mod.info`.
  The Workshop folder in the game install (`steamapps\common\ProjectZomboid\Workshop`) is the wrong one.
- **Duplicate copies.** Remove `Zomboid\mods\TotalBlindness`, unsubscribe from any Workshop copy, and make sure
  only one folder has `id=TotalBlindness`.
- **Folder name case.** It must be `common`, `media`, `lua`, all lowercase. `tools/validate.py` catches this.

## The trait is missing or looks wrong

- **Not in the list at all.** The trait script failed to load. Search `console.txt` for
  `character_trait_definition`, `TotalBlindness_Traits` or `registries`.
- **Deaf can still be picked together with it.** Look for `exclusion with ... is ONE-WAY` in the log. It means
  Deaf's exclusion list could not be extended at runtime (game-api.md §2).
- **On the Mac, the mod is missing from the Mods list.** Check that the symlink resolves:
  `ls ~/Zomboid/Workshop/TotalBlindness/Contents/mods/TotalBlindness/42/mod.info`. If the game does not follow
  symlinks, replace the link with a copy of `Contents/`.
- **Name shows as `UI_trait_totalblindness`.** The translation file was not found or is invalid. It must be
  `42/media/lua/shared/Translate/EN/UI.json`.
- **No icon.** Check that `42/media/ui/Traits/trait_totalblindness.png` exists.
- **"Reset Lua" from the debug menu** may re-run `media/registries.lua` and fail on a duplicate id. Restart the
  game instead of using Reset Lua.

## The echolocation picture looks wrong

- **The real world shows (normal colours, a dark vignette, a clear circle) instead of black.** The mod's
  `media/shaders/screen.frag` did not load or was overridden by another shader mod (e.g. ShadowZ): the vanilla
  shader is drawing the same parameters as a vignette. There is no fallback picture since spec v3 (design D7).
  Disable the other shader mod and send `console.txt`.
- **Only outlines, no black faces and no rows** (look G is a thin wireframe again). Either the game refused the quad
  call (`switching to renderlinef without fills` in `console.txt`) or the rows texture did not load (`echo rows
  textures not found`). Everything else keeps working. Send the line.
- **Black faces but no rows.** The rows texture is not ready or did not load: look for `echo rows textures not found`.
- **Rows that do not line up between objects, or blurred rows.** The texture's UVs differ from what the bytecode
  says (a padded texture); send a screenshot.
- **Text above your character hidden.** Black faces leave room for halo notes and speech while they show; if text is
  still covered, look for `reading a player's halo text failed`.
- **Lines drawn but some kinds missing** (e.g. no furniture, only walls). Look for `echolocation <kind> shapes
  failed`, `remembered <kind> shapes failed`, `heard <kind> shapes failed` or `reading furniture kinds failed` in
  `console.txt`: that kind switched itself off after an error, and the rest keeps working. Send the line.
- **Shapes jitter by a pixel while walking.** The line call fell back to `renderline`, which rounds to whole
  pixels (a `switching to renderline` warning). Send the line.
- **No floor under the picture.** The floor's rows are quads like the faces': with `without fills` or `echo rows
  textures not found` there is none. Otherwise look for `echolocation floor shapes failed`.
- **No wave when you open a door or hammer.** Look for `echoes of the player's own sounds failed`, `watching doors
  and windows for the player's own sounds failed` or `echoes of weapon swings failed`: that part switched itself off.
  In `-debug` the debug line's `last pulse:` names what sent the last wave (`door`, `window`, `action`, `swing`).
  Steps and the voice never send one (design D9).
- **Your character is missing, or stands still while walking.** It is drawn by the mod (the game's model in black and
  white, design D10); look for `drawing the player's silhouette failed` (or `reading whether the player sits (ground)`
  / `(furniture) failed`, after which it no longer sits that way). Send the line.
- **Your character is the default man in a checked shirt, not you** (design D11). For a moment after loading that is
  expected (your look's textures load). If it stays, look for `reading the player's look failed` or `putting the
  player's look together failed` (it is tried again every few seconds), `look layer texture not found` (a file missing
  from `media/ui/TotalBlindness/Look/`) or `look layer ... is not in LookFrames`; one failing item is left out
  (`reading a worn item's look failed`). Send the line.
- **Something you wear does not show, or shows as something else.** Every item draws as the closest of about twenty
  shapes; small things (glasses, jewellery, pads, gloves, scarves, masks) are left out on purpose, and patterns are
  not shown, only tones. If a big item is missing or plainly wrong (a coat drawn as a cap), send its name and a
  screenshot.
- **Your character does not swing, or holds nothing.** Look for `Events.OnWeaponSwing is not available` or
  `reading the player's swing failed` (no swings), `reading the player's look (weapon) failed` (nothing in hand).
- **The game stops for a moment when you put on something new or take up a weapon.** Its frames' textures load the
  first time (uncompressed, up to 32 MB each) and then stay loaded, as the game's own do; meanwhile you are the
  default figure. If it goes on happening, or the game runs short of memory after many changes of clothes, say so.
- **A zombie on the floor stands in the echo.** Look for `reading which side a character lies on failed` (they all lie
  on their back then) or `reading characters' poses failed`.
- **A zombie you hit does not reel back or fall in the echo, or sends no ring of its own** (design D15). Look for
  `reading whether a zombie reels or falls failed` (they are drawn as before then) or `echoes of zombies reeling and
  falling failed`. Only zombies you could hear (about 14 tiles, your floor) send rings; a flinch sends none.
- **In a running car the echo reaches as far as outside, no rings come from the car, or the car stays behind** (design
  D15). Look for `echoes of a running engine failed` (the engine sends nothing and nothing is cut then) or `drawing the
  car the player sits in failed` (the car is not drawn round you then).
- **Your character does not crouch.** Look for `reading the player's posture (sneaking)` or `(near a wall) failed`.
- **People and zombies are line figures, not the game's models.** Look for `figure frames (person) not found` or
  `(zombie)` (`media/ui/TotalBlindness_Figures_person.png` or `_zombie.png` is missing from the mod) or `without fills`
  (the game refused the quad call).
- **Figures look blocky or smeared up close.** Look for `loading textures uncompressed failed`: the frames then load as
  the game loads other textures, compressed when its texture compression option is on (Options, Display).
  Line figures only when facing some ways (north, north-east, north-west, west) were the first V24 build's bug (the
  game's `%`, docs/game-api.md §8), fixed since; if they come back, send a screenshot with the way the figure faced.
- **Furniture in front of you does not cover you** (or covers you when it is behind you). Look for `drawing pulses
  again in front of the player failed` or `drawing memory again in front of the player failed`; otherwise send a
  screenshot with where you stood.
- **No dashboard in a car.** Vanilla shows it only to the driver. `console.txt` says `player N in a vehicle: seat …,
  driver …, dashboard …` a second after you sit down; send that line.

## Known log noise and limitations (observed 2026-09-28, 42.21.0)

- **`ERROR ... AdvancedAnimator$1.visitFileFailed ... NoSuchFileException ... media/AnimSets`** (and
  `actiongroups`), once per mod folder. The engine looks for animation folders the mod does not have.
  The load continues normally. Harmless.
- **Multiplayer (Host) with the symlinked mod** logs `NetChecksum$Checksummer.addFile ... NullPointerException
  ... absPath:null` on client and server, very likely because the mod's real path is outside `Zomboid/`.
  Test in **Solo**. For multiplayer tests, swap the symlink for a copy:
  `python3 tools/package.py --install ~/Zomboid/Workshop/TotalBlindness --replace-link`, and put it back with
  `--relink` ([development.md → Packaging](development.md#packaging)).
- **The trait can be picked in a hosted game**, as intended since V9 (`DisabledInMultiplayer = false`). Even `true`
  would not hide it in 42.21 character creation: `CharacterCreationProfession:isTraitEnabled` ignores the flag.
- **A hosted server logs `Missing translation "UI_trait_totalblindness"`.** The server process does not load
  translations; about 200 vanilla keys are missing there too. Harmless.

## Our log lines

| Line | Meaning | Action |
|---|---|---|
| `ERROR: require() did not return module tables` | The game's `require` does not return module values, so the module pattern is wrong | Send the log. The module layout needs to change (architecture.md → Module loading). |
| `WARN: module files ran more than once` | The game executes module files both on auto-load and on `require` | Send the log. Harmless now; it matters once modules keep state. |
| `ERROR: trait 'totalblindness:totalblindness' is not registered` | `CharacterTrait.get` found no trait: `media/registries.lua` did not run or failed | Send the log, including lines around `registries`. |
| `darkness for player N: on` / `off` / `off (left the game)` | The black world was switched on or off for that player | Informational. |
| `ERROR: holding the black world failed and is switched off: …` | Re-setting the shader's black each frame threw; the black set when darkness came on stays | Send the log line. |
| `WARN: Events.OnWorldSound is not available` | This game version has no world-sound event; passive world-sound rings are off, zombie hearing still works | Send the log line. |
| `ERROR: echolocation <kind> shapes failed and are no longer drawn: …` (also `remembered <kind> shapes failed`) | Drawing one kind of shape (wall, door, window, box, tree, vehicle, figure, front…) threw; that kind switched itself off, the rest keeps working | Send the line. |
| `ERROR: heard <kind> shapes failed; such sounds are shown as partly recognized: …` | Drawing a recognized sound's source threw; those sounds show as rings with a sign instead | Send the line. |
| `ERROR: echolocation drawing failed and is switched off: …` | The pulse drawing itself threw outside any shape; pulses still teach memory and give XP | Send the line. |
| `ERROR: echoes of the player's own sounds failed and are switched off: …` | Judging the player's own world sounds threw: hammering, shots and smashing send no wave any more; doors and swings still do | Send the line. |
| `ERROR: watching doors and windows for the player's own sounds failed and is switched off: …` | Checking the doors and windows around the player threw: opening one sends no wave any more | Send the line. |
| `ERROR: echoes of weapon swings failed and are switched off: …` | Handling a weapon swing threw: shots and blows on the move send no wave | Send the line. |
| `WARN: reading whether a zombie reels or falls failed; they are drawn as before: …` | Reading a zombie's state threw: zombies no longer show reeling or falling, and send no rings for it | Send the line. |
| `ERROR: echoes of zombies reeling and falling failed and are switched off: …` | Checking the zombies around you threw: zombies send no rings of their own any more; their poses in other pulses still show | Send the line. |
| `ERROR: echoes of a running engine failed and are switched off: …` | An engine pulse threw: a running engine sends no rings any more; pulses in it are still cut | Send the line. |
| `ERROR: cutting pulses in a running car failed and is switched off: …` | Reading the car or its engine threw: pulses in a running car reach as far as outside | Send the line. |
| `ERROR: echoes of car doors failed and are switched off: …` | Getting in or out of a car sends no ring any more, and a car got into may stay behind in the picture until it fades | Send the line. |
| `ERROR: drawing the car the player sits in failed and is switched off: …` | Drawing your car round you threw: it is not drawn any more (pulses still leave it out) | Send the line. |
| `WARN: drawing the car the player sits in with … failed (…); switching to …` | A drawing call failed for the car; the next way of drawing took over | Send the line. |
| `ERROR: drawing the player's silhouette failed and is switched off: …` | Drawing your own character threw: it is not shown any more | Send the line. |
| `WARN: figure frames not found (…); figures are drawn by line` | `media/ui/TotalBlindness_Figures.png` did not load: people and zombies are the echo's line silhouettes | Check the file is in the mod; send the line. |
| `ERROR: drawing pulses again in front of the player failed and is switched off: …` (also `drawing memory again …`) | Drawing what stands in front of you over your figure threw: you are drawn over everything again | Send the line. |
| `WARN: ISVehicleMenu.onShowSeatUI not found; …` or `ERROR: the seat window's key check failed: …` | The game's seat window changed: next to a car the click key opens it as well as clicking | Send the line; another click key avoids it. |
| `player N in a vehicle: seat S, driver true/false, dashboard shown/hidden/missing` | A second after a blind player takes a seat: where they sit and whether the dashboard shows | Informational; send it if the dashboard is missing. |
| `dashboard for player N shown again: true/false` | The driver's dashboard was hidden, and the mod asked vanilla to show it | Send the line (false means it still did not show). |
| `WARN: checking the vehicle dashboard failed and is switched off: …` | The seat or dashboard check threw | Send the line. |
| `WARN: drawing the player's silhouette with … failed (…); switching to …` | A drawing call failed for the silhouette; the next way of drawing took over | Send the line. |
| `WARN: reading whether the player sits (ground) failed; their figure no longer sits so: …` (or `(furniture)`) | A posture check threw; the figure no longer sits that way | Send the line. |
| `WARN: reading furniture kinds failed; objects are plain blocks from now on: …` | Tile properties could not be read; furniture is drawn and remembered as plain blocks | Send the line. |
| `WARN: echolocation drawing with renderlinef with fills failed (…); switching to renderline with fills` (also `sound drawing`, `memory drawing`) | A drawing call has a different signature than documented; the next way of drawing lines took over | Send the line. Nothing else to do if the picture looks right. |
| `WARN: … switching to renderlinef without fills` | The game refused the quad call: black faces and rows are off, outlines stay | Send the line. |
| `WARN: echo rows textures not found (…)` | `media/ui/TotalBlindness_Rows5.png` or `_Rows10.png` did not load: surfaces are outlined only | Send the line and check that the files are in the mod. |
| `WARN: reading a player's halo text failed (…)` | The game's halo or speech check threw: text above the head may be covered by the echo | Send the line. |
| `WARN: Perks.Echolocation is missing …` | `media/perks.txt` did not load: the skill stays at level 0 (range = base) and gives no XP | Send the log lines around "perks". |
| `WARN: ISWorldMap.IsAllowed not found …` (or `ISMiniMap` / `onCheckMap`) | A vanilla map gate was renamed in this game version: that map path is not blocked | Send the line. |
| `DEBUG: pulse (manual/auto): radius …` | One line per click in `-debug` (a sound's wave shows in the debug line's `last pulse:` instead) | Informational. |
| `ERROR: world-sound hearing failed and is switched off: …` / `ERROR: zombie hearing failed and is switched off: …` | Passive hearing threw; the rest keeps working | Send the log line. |
| `DEBUG: OnWorldSound sample: x=… radius=… volume=… source=…` | The first three world sounds, logged in `-debug` to confirm the event's argument order | Send them once. |
