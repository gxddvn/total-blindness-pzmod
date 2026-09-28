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

## Known log noise and limitations (observed 2026-09-28, 42.21.0)

- **`ERROR ... AdvancedAnimator$1.visitFileFailed ... NoSuchFileException ... media/AnimSets`** (and
  `actiongroups`), once per mod folder. The engine looks for animation folders the mod does not have.
  The load continues normally. Harmless.
- **Multiplayer (Host) with the symlinked mod** logs `NetChecksum$Checksummer.addFile ... NullPointerException
  ... absPath:null` on client and server, very likely because the mod's real path is outside `Zomboid/`.
  Test in **Solo**. For multiplayer tests, replace the symlink with a real copy of the repo.
- **`DisabledInMultiplayer = true` does not hide the trait** in 42.21 character creation
  (`CharacterCreationProfession:isTraitEnabled` ignores it), so it can be picked in a hosted game.
- **A hosted server logs `Missing translation "UI_trait_totalblindness"`.** The server process does not load
  translations; about 200 vanilla keys are missing there too. Harmless.

## Our log lines

| Line | Meaning | Action |
|---|---|---|
| `ERROR: require() did not return module tables` | The game's `require` does not return module values, so the module pattern is wrong | Send the log. The module layout needs to change (architecture.md → Module loading). |
| `WARN: module files ran more than once` | The game executes module files both on auto-load and on `require` | Send the log. Harmless now; it matters once modules keep state. |
| `ERROR: trait 'totalblindness:totalblindness' is not registered` | `CharacterTrait.get` found no trait: `media/registries.lua` did not run or failed | Send the log, including lines around `registries`. |
| `darkness on for player N` / `darkness off for player N` | The black canvas was switched on or off for that player | Informational. |
| `avatar on for player N` / `avatar off for player N` | The character model over the darkness was created or removed | Informational. |
| `ERROR: darkness drawing failed and is switched off: …` | Drawing the black canvas threw (e.g. a renderer API mismatch). The world stays visible for the session | Send the log line. |
| `ERROR: echo drawing failed and is switched off: …` | Drawing echo lines threw. Darkness keeps working; outlines are gone for the session | Send the log line. |
| `WARN: Events.OnWorldSound is not available` | This game version has no world-sound event; passive world-sound rings are off, zombie hearing still works | Send the log line. |
| `avatar calibration: …` | Output of the debug calibration keys | Send the last one. |
| `WARN: darkness with renderRect failed (…); switching to renderPoly` / `WARN: echo drawing with renderline failed (…); switching to renderPoly` | The primary drawing call has a different signature than documented; the fallback took over | Send the line. Nothing else to do if the picture looks right. |
| `ERROR: world-sound hearing failed and is switched off: …` / `ERROR: zombie hearing failed and is switched off: …` | Passive hearing threw; the rest keeps working | Send the log line. |
| `DEBUG: OnWorldSound sample: x=… radius=… volume=… source=…` | The first three world sounds, logged in `-debug` to confirm the event's argument order | Send them once. |
