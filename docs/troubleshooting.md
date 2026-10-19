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
- **Figures much smaller or larger than your own character.** Silhouettes are about 0.72 of a floor level tall,
  and your character is a model sized by the avatar settings. Note which one looks right.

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
| `avatar on for player N` / `avatar off for player N` | The character model over the darkness was created or removed | Informational. |
| `ERROR: holding the black world failed and is switched off: …` | Re-setting the shader's black each frame threw; the black set when darkness came on stays | Send the log line. |
| `WARN: Events.OnWorldSound is not available` | This game version has no world-sound event; passive world-sound rings are off, zombie hearing still works | Send the log line. |
| `avatar calibration: …` | Output of the debug calibration keys | Send the last one. |
| `ERROR: echolocation <kind> shapes failed and are no longer drawn: …` (also `remembered <kind> shapes failed`) | Drawing one kind of shape (wall, door, window, box, tree, vehicle, figure, front…) threw; that kind switched itself off, the rest keeps working | Send the line. |
| `ERROR: heard <kind> shapes failed; such sounds are shown as partly recognized: …` | Drawing a recognized sound's source threw; those sounds show as rings with a sign instead | Send the line. |
| `ERROR: echolocation drawing failed and is switched off: …` | The pulse drawing itself threw outside any shape; pulses still teach memory and give XP | Send the line. |
| `WARN: reading furniture kinds failed; objects are plain blocks from now on: …` | Tile properties could not be read; furniture is drawn and remembered as plain blocks | Send the line. |
| `WARN: echolocation drawing with renderlinef with fills failed (…); switching to renderline with fills` (also `sound drawing`, `memory drawing`) | A drawing call has a different signature than documented; the next way of drawing lines took over | Send the line. Nothing else to do if the picture looks right. |
| `WARN: … switching to renderlinef without fills` | The game refused the quad call: black faces and rows are off, outlines stay | Send the line. |
| `WARN: echo rows textures not found (…)` | `media/ui/TotalBlindness_Rows5.png` or `_Rows10.png` did not load: surfaces are outlined only | Send the line and check that the files are in the mod. |
| `WARN: reading a player's halo text failed (…)` | The game's halo or speech check threw: text above the head may be covered by the echo | Send the line. |
| `WARN: Perks.Echolocation is missing …` | `media/perks.txt` did not load: the skill stays at level 0 (range = base) and gives no XP | Send the log lines around "perks". |
| `WARN: ISWorldMap.IsAllowed not found …` (or `ISMiniMap` / `onCheckMap`) | A vanilla map gate was renamed in this game version: that map path is not blocked | Send the line. |
| `DEBUG: pulse (manual/auto): radius …` | One line per pulse in `-debug` | Informational. |
| `ERROR: world-sound hearing failed and is switched off: …` / `ERROR: zombie hearing failed and is switched off: …` | Passive hearing threw; the rest keeps working | Send the log line. |
| `DEBUG: OnWorldSound sample: x=… radius=… volume=… source=…` | The first three world sounds, logged in `-debug` to confirm the event's argument order | Send them once. |
