# Game API (Build 42)

Project Zomboid APIs this mod relies on or may rely on, with the evidence for each. Research date:
2026-09-28. Analysis and decisions are in [technical-research.md](technical-research.md).

## Target version

- The dev Mac runs **42.21.0** natively (arm64, Java 25, "OpenGL 2.1 Metal"). This is the stable build and the
  primary test target. The owner's co-op server is on 42.20.2.
- The mod's `42/` folder targets both; no 42.21-only API is used yet.
- APIs verified before the game was installed are tagged against the 42.20.2 mirror.

## Evidence legend

| Tag | Meaning |
|---|---|
| `[install]` | Seen in the installed game files (42.21.0, `Project Zomboid.app/Contents/Java/media`), with `file:line`. Strongest evidence. |
| `[bytecode]` | Read from the installed game's `projectzomboid.jar` (42.21.0) with `tools/disasm_class.py`, as `Class.method`. Shows what the engine actually does; as strong as `[install]`. |
| `[vanilla]` | Seen in vanilla B42.20.2 Lua ([mirror](https://github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua)), with `file:line`. |
| `[wiki]` | PZwiki page marked as updated for 42.20.0. |
| `[javadoc]` | [Unofficial JavaDocs 42.20.0](https://demiurgequantified.github.io/ProjectZomboidJavaDocs/). Shows the method exists in Java; Lua exposure is likely but not proven. |
| `[stub]` | Community event stubs ([PZEventStubs](https://github.com/demiurgeQuantified/PZEventStubs)). |
| `[B41]` | Only known from Build 41 sources. |
| `[unverified]` | Secondary source or memory. Must be confirmed in-game before we depend on it. |

---

## 1. Packaging and loading

**Development layout** `[wiki]` ([Mod structure](https://pzwiki.net/wiki/Mod_structure)). The wiki recommends
developing inside the Workshop folder, where the outer folder can be the git repository:

```
Zomboid/Workshop/TotalBlindness/      <- repo root; the game ignores everything except Contents/
    Contents/mods/TotalBlindness/
        common/                       <- loaded first (large shared assets)
        42/                           <- version folder; overrides common/
            mod.info
            poster.png
            media/...
    workshop.txt
    preview.png                       <- 256x256 or 512x512, 8-bit colour
```

- Load order: `common/`, then the version folder closest to the game version. Folder names resolve to
  `major.minor`: `42` means 42.0, and `42.1.5` is treated as 42.1. At least one of the two must exist. `[wiki]`
- Keep one copy only. Copies in `Zomboid/mods/`, `Zomboid/Workshop/` or a Workshop subscription with the
  same mod id clash silently. `[wiki]`
- Folder and file names are case-sensitive on Linux and macOS: `common`, not `Common`. `[wiki]`
- `mod.info` fields in the community template [`pzmc-template`](https://github.com/Project-Zomboid-Community-Modding/pzmc-template):
  `id`, `name`, `description`, `poster`, `tags=Build 42`, `versionMin=42.0`. The template keeps an empty
  `common/.placeholder`. Poster and `preview.png` are 256×256 in the template; the game's uploader also takes a
  512×512 preview (`SteamWorkshopItem.validatePreviewImage`, `[bytecode]` 42.21, checked in `tools/package.py`). `workshop.txt` holds `version=1`, `title=`,
  repeated `description=` lines, `tags=` and `visibility=`.
- **Lua modules:** vanilla uses `require "Path"` only as a statement and never uses the return value
  (0 cases of `local x = require(...)`). Returning module tables comes from the PZwiki trait guide `[wiki]`,
  and `Main` checks it at runtime (architecture.md → Module loading).
- Cache folder contents: `Zomboid/console.txt`, `Zomboid/logs/`, `Zomboid/mods/`, `Zomboid/Workshop/`,
  `Zomboid/Lua/`. On Windows this is `C:\Users\<you>\Zomboid\`. `[wiki]`
- Debug mode: `-debug` Steam launch option. The main menu then has "Reset Lua", and F11 opens single-file
  reload. `[unverified]` (third-party B42.19 article)
- `loadstring` was removed in 42.20.4 and added back in 42.21.0. Do not use it. `[wiki]`
- A literal `%` in display text must be written `%%`: translation texts are Java format strings (§2 →
  Translation). `[bytecode]`

**Item icons** `[bytecode]` (`Item.DoParam`, `Texture.trygetTexture`, 42.21). `Icon = X` in an item script names the
texture `"Item_{}"` (`Item_X`). `trygetTexture` looks it up among the loaded textures (the game's packs) first, then
as a file `"media/textures/{}"` + `".png"` resolved through the mods (`ZomboidFileSystem.getString`); with neither,
the item shows `media/inventory/Question_On.png`. So a mod's own icon is `media/textures/Item_X.png`; the icons in
subscribed Build 42 mods on this Mac are 32×32 (2 273 of 2 292 files). The flat ground sprite is
`media/inventory/world/WItem_X.png`, which items with a `WorldStaticModel` do not need.

**Workshop upload checks** `[bytecode]` (`SteamWorkshopItem`, 42.21). The uploader takes an item folder from
`Zomboid/Workshop/`: its content folder is `<item>/Contents` and its preview `<item>/preview.png` (string templates
`"{}{}Contents"`, `"{}{}preview.png"`). Only these two are uploaded (`SteamWorkshop.SubmitWorkshopItem` passes
them to `n_SetItemContent` and `n_SetItemPreview`), so `docs/`, `tools/` and `tests/` beside `Contents/` never reach
the Workshop. Before uploading, `validateContents` refuses:
- a missing or empty `Contents/`, or anything in it other than the folders `buildings`, `creative` and `mods`
  (`MissingContents`, `EmptyContentsFolder`, `FolderNotAllowedInContents`, `FileNotAllowedInContents`);
- a file at any depth whose name ends in `.exe`, `.dll`, `.bat`, `.app`, `.dylib`, `.sh`, `.so` or `.zip`
  (case-sensitive; `pyramid.zip` excepted) (`validateFileTypes` → `FileTypeNotAllowed`);
- a mod folder without a `mod.info` in `common/` or in a version folder between the minimum and the running game
  version, or a `mod.info` without `id=` (`validateModFolder`, `validateModDotInfo`);
- a preview that is missing, over 1 024 000 bytes, not a PNG, not square, or neither 256 nor 512 px wide
  (`validatePreviewImage` → `PreviewNotFound`, `PreviewFileSize`, `PreviewFormat`, `PreviewDimensions`).

`workshop.txt` keys (`readWorkshopTxt`): `version`, `id`, `title`, repeated `description`, `tags` separated by `;`,
and `visibility`: `public`, `friendsOnly`, `private` or `unlisted` (`getVisibilityInteger`). The in-game uploader
writes the file back: the title, description, tags and visibility when you leave its first page, and the new
item's `id` once Steam creates it (`WorkshopSubmitScreen.lua:346-350` and `:1157-1158`, `writeWorkshopTxt`)
`[install]`. Without that id, the next upload creates a second item. The tag list is
`media/WorkshopTags.txt` `[install]` (among others `Build 42`, `Traits`, `Hardmode`, `Multiplayer`, `WIP`).
`tools/package.py` runs the same checks on its build.

## 2. Traits

The B42 trait system replaced the B41 `TraitFactory.addTrait` API; the change landed around 42.13.

**Registration** `[wiki]`. Sources: [Registries](https://pzwiki.net/wiki/Registries), which quotes the
official TIS example, and [Creating a trait mod](https://pzwiki.net/wiki/Creating_a_trait_mod).
Registries were introduced in 42.13. `media/registries.lua` must have exactly this name and location, and the
game runs it **before all Lua files and scripts**:

```lua
-- media/registries.lua
CharacterTrait.register("totalblindness:totalblindness")
```

**Lookup by id** `[vanilla]` (`shared/Foraging/forageSystem.lua:1718`, `client/OptionScreens/LastStandPlayerSelect.lua:187`):

```lua
local trait = CharacterTrait.get(ResourceLocation.of("totalblindness:totalblindness"))  -- nil if unknown
```

Vanilla guards the result with `trait and ...`. The same `X.get(ResourceLocation.of(id))` pattern is used for
`ItemTag`, `ItemBodyLocation`, `CharacterProfession` and `Brochure`.

**Definition script** `[wiki]` (as shipped in `media/scripts/TotalBlindness_Traits.txt`):

```
module TotalBlindness
{
    character_trait_definition totalblindness:totalblindness
    {
        CharacterTrait = totalblindness:totalblindness,
        UIName = UI_trait_totalblindness,
        UIDescription = UI_trait_totalblindnessDesc,
        Cost = -12,
        IsProfessionTrait = false,
        DisabledInMultiplayer = false,
        MutuallyExclusiveTraits = base:deaf,
    }
}
```

Translation keys are free-form. The TIS example uses `UI_trait_<name>` and `UI_trait_<name>Desc`.

- **Negative trait means a negative `Cost`.** `[vanilla]` Character creation lists traits with
  `getCost() < 0` as negative (`client/OptionScreens/CharacterCreationProfession.lua:912`) and those with
  `getCost() > 0` as positive (`:901`).
- The script file lives in `media/scripts/` (standard location). The exact file name is free. `[unverified]` for B42
- Other fields: `GrantedRecipes`, `GrantedTraits`, `XPBoosts` (list separator `;`). `[wiki]`
- Vanilla trait definitions are in `media/scripts/generated/characters/character_traits.txt` (`module Base`).
  `[install]` Relevant ones:

  | Id | Cost | MutuallyExclusiveTraits | Line |
  |---|---|---|---|
  | `base:deaf` | −12 | `base:hardofhearing;base:keenhearing` | 226 |
  | `base:hardofhearing` | −4 | `base:deaf;base:keenhearing` | 413 |
  | `base:keenhearing` | +6 | `base:deaf;base:hardofhearing` | 600 |
  | `base:shortsighted` | −2 | `base:eagleeyed` | 844 |
  | `base:eagleeyed` | +4 | `base:shortsighted` | 270 |

  Vanilla translation keys are `UI_trait_deaf` / `UI_trait_deafdesc` (`media/lua/shared/Translate/EN/UI.json:419`).
- **Exclusions are checked one way.** `[install]` Character creation hides a trait if **its own** list
  excludes a selected trait (`CharacterCreationProfession:isTraitExcluded`, `client/OptionScreens/CharacterCreationProfession.lua:688`).
  When a trait is added, only **its** list is used to remove others (`doTestForMutuallyExclusiveTraits`, `:666`).
  Vanilla therefore lists every pair in both directions. Our trait can't edit `base:deaf`'s script, so
  `TraitSetup` appends our trait to Deaf's `getMutuallyExclusiveTraits()` list at boot and logs whether it
  worked. `add` on that Java list is `[unverified]` (no vanilla use), so it is guarded by `pcall`.
- Lua alternative: `CharacterTraitDefinition.addCharacterTraitDefinition(trait, name, cost, desc, bool, bool)`
  in `Events.OnGameBoot`. `[wiki]`
- Icon: `media/ui/Traits/trait_<id without namespace>.png`, 18×18. `[wiki]`

**Checking a trait on a player** `[vanilla]`:

```lua
player:hasTrait(CharacterTrait.HANDY)                      -- e.g. BuildingObjects/TimedActions/ISBuildAction.lua:269
player:hasTrait(TotalBlindnessRegistries.traits.TotalBlindness)
```

- There are 69 `hasTrait(` call sites in vanilla. The old string form `HasTrait("X")` has **0** call sites, so it
  is gone in B42. `[vanilla]`
- Definitions: `CharacterTraitDefinition.getCharacterTraitDefinition(trait)` and
  `CharacterTraitDefinition.getTraits()` (`client/ISUI/PlayerStats/ISPlayerStatsChooseTraitUI.lua:24`). `[vanilla]`
- Saving and loading, and multiplayer sync of custom traits: `[unverified]`. To be tested in Phase 3.
- `DisabledInMultiplayer` is **not** checked by character creation in 42.21: `isTraitEnabled` only special-cases
  sleep traits (`client/OptionScreens/CharacterCreationProfession.lua`). `[install]` Our trait was selectable in a
  hosted game (observed 2026-09-28).

**Balance reference** (UI "points gained", 42.20.4) `[unverified]` ([pzfans](https://pzfans.com/traits/)):
Deaf +12 (the largest vanilla negative), Illiterate / Puny / Unfit +10, Thin-skinned +8, Hard of Hearing +4, Short Sighted +2.

**Translation** `[wiki]` ([Translation](https://pzwiki.net/wiki/Translation)): since 42.15 the files are JSON with
no language code in the file name, e.g. `media/lua/shared/Translate/EN/UI.json`:

```json
{ "UI_trait_totalblindness": "Total Blindness",
  "UI_trait_totalblindnessDesc": "..." }
```

The `Mod` translation type (`Mod.json`) localizes the `mod.info` fields `name` and `description`.

**How mod translations load** `[bytecode]` (`Translator`, 42.21):
- Path template `"%s/media/lua/shared/Translate/%s/%s.json"`: the mod's `common/` and version folder, the language
  code, the file name (`tryFillMapFromMods`, `tryFillMapFromFile`). Each file is read as UTF-8 text and parsed with
  org.json; a parse error throws `JSON Error in: <file>`, so a broken JSON stops the load.
- Languages are stacked (`forLanguageStack`): English first, then the language's base, then the chosen language,
  each overriding the one before. A key missing in Ukrainian therefore shows its English text.
- `readModTranslation` reads `Mod.json` the same way and takes its `name` and `description` for the mod list,
  keeping `mod.info`'s where a key is missing.
- Ukrainian is the language code `UA` (`Translate/UA/language.json`: `"language_name": "Ukrainian"`) `[install]`.
  The game's own UA files give the braille book and audiobook skill names (`tools/gen_learning_items.py`). The
  Foraging skill's name is `IGUI_perks_Foraging`, not `IGUI_perks_PlantScavenging` (its perk id) `[install]`.

**Translation texts are Java format strings** `[bytecode]` (`Translator.formatFixer`,
`reportMissingArgumentsFromPastAbuse`). When a file loads, the pattern `%%|%([1-9])` rewrites `%1`…`%9` to
`%1$s`… and keeps `%%`; `getText(key, args)` then formats the text with `String.formatted(args)`, which turns `%%`
into `%`. Lua's `getText` has a single varargs signature (`LuaManager$GlobalObject.getText(String, Object[])`), so a
call without arguments formats the text too. A lone `%` breaks the formatting: the engine logs `ERROR: Formatting "…"` and retries after a regex
repair that leaves `%.` broken. Vanilla writes a literal percent as `%%` (`"%1%% full (%2%% or more required)."`,
`Translate/EN/IG_UI.json` `[install]`). Not every file goes through `getText`, though:
- item names are read as written (`getItemNameFromFullType`, `getDisplayItemName`: a plain map lookup), and so is
  `Mod.json` (`readModTranslation`): there `%%` would show doubled;
- recorded media is both: `MediaData.getTranslated*` and `MediaLineData.getTranslatedText` use `getText`, while the
  English copies (`getTitleEN`, `getTextMediaEN`) are plain lookups, so a `%` there is best avoided.

`tools/validate.py` checks each language with the rule of each file.

**A language the game does not show** `[bytecode]` (42.23, for the mod's language option): the game loads its own
language's files only, so another language's texts must come from the mod itself (`Strings.lua`). Where the game's
translated texts can be reached:
- `getText` of a text that is not a key gives that text back (in debug mode it logs `Missing translation` once).
- Item names: an item takes `scriptItem.getDisplayName()` when it is made or loaded, or, for a disc with recorded
  media, `MediaData.getTranslatedItemDisplayName()` (`getText` of its `itemDisplayName`) in `setRecordedMediaIndex`,
  which `load` calls. `Item:setDisplayName` and `Item:setTooltip` exist. The media list is read from Lua's
  `RecMedia` by `RecordedMedia.init`, from `ZomboidRadio.Init` when a world loads; a multiplayer client builds its
  own and gets only the ids' order from the server (`receiveRequestData`).
- Kept once, no setter: a trait definition's `displayName` (`Translator.getText` in its constructor), a perk's
  `name`. `CharacterTraitDefinition.setDescription` exists. The screens that show them are Lua (`getLabel` in 7
  files, `perk:getName()` and `PerkFactory.getPerkName` in the skill screens), and B42 mods replace a Java method
  for Lua callers in `__classmetatables[X.class].__index` (workshop mods Bicycle and Gunworks do).
- The mod list reads `mod.info` again each time (`getModInfo` → `ChooseGameInfo.readModInfo`) and shows
  `modInfo:getDescription()` (`ModInfoPanelDesc`, Lua).
- **Non-ASCII text in Lua** `[bytecode]` (42.23, `org/luaj/kahluafork/compiler/LexState`). Lua files are read as
  UTF-8 (`IndieFileLoader.getStreamReader`), but the compiler keeps one byte per character of a literal
  (`save(int)`: `i2b` into a `byte[]`) and decodes the bytes as UTF-8 at the end (`newstring`). A Cyrillic letter
  therefore shows as the low byte of its code: «Повна сліпота» became `>2=0 A;V?>B0` (owner's videos, 2026-12-21;
  «П», U+041F, became the invisible 0x1F). A `\ddd` escape (up to 255, `read_string`) goes through `save` as that
  byte, so UTF-8 bytes written as escapes come out whole: `"\208\156"` is «М», in the game and in real Lua 5.1 alike.
  `tools/gen_strings.py` writes `Strings.lua` that way, and `tools/validate.py` fails any string with non-ASCII text.
  Comments are not kept, so non-ASCII there is harmless. The unit tests' Lua 5.1 reads bytes and cannot show this.
- A mod cannot write its own files: Lua's file writer writes under `~/Zomboid/Lua/` only (no `getModFileWriter` in
  B42).
- Mod options: `PZAPI.ModOptions:load()` runs when the options screen is built (`MainOptions:addModOptionsPanel`),
  which then names each option with `getText(option.name)`; a combobox shows no tooltip; `onChangeApply(option,
  index)` comes before `option.selected` changes. Saved in `GameFile.MOD_OPTIONS` (`~/Zomboid/Lua/`).

### Traits as saved state, and vanilla's panels (V32, 42.23)

- `CharacterTraits.save/load/write/read` use the ids as strings; an id nobody registers loads as null
  `[bytecode]`. **With the mod switched off, a character who has one of its traits does not load whole:**
  `CharacterTraits.load` adds that null and throws, and `PlayerDB.loadPlayer` goes on with what it has read so far: no
  clothes, no skills, Strength 0. A short session like that did not overwrite the saved character: with the mod back on
  they were whole again `[game run]`. So a player must not go on in such a world without the mod (true of Total Blindness
  since the first release).
- `CharacterTraitDefinition.isFree()` returns `isProfessionTrait` `[bytecode]`: with `IsProfessionTrait = true` and
  `Cost = 0` a trait is in no list of character creation, as vanilla's `base:axeman`.
- `sendSyncPlayerFields(player, 0x00000002)` acts only on the server (elsewhere it does nothing) and
  `GameServer.sendSyncPlayerFields` sends the packet to that player's own client only `[bytecode]`. **Other clients do
  not get it**: on a surgeon's client every remote player has no traits at all `[game run]`. So whatever another client
  must know about a player's traits, the mod sends itself (`EyesServer`).
- The character panel (`ISCharacterScreen.setDisplayedTraits`) shows every known trait that has a texture and reloads
  when the traits change `[vanilla]`.
- The health panel (`ISHealthPanel.lua`) `[vanilla]`: `getDamagedParts` returns a Lua table of the injured parts in
  `BodyPartType` order (from `getBodyDamageRemote()` for a remote patient); `doDrawItem(y, item, alt)` draws a part's
  lines 15 px in and returns where the next part starts, 5 px under its last line.

### Wound infection and medicine (V32, 42.23)

- `BodyPart:isInfectedWound()`, `getWoundInfectionLevel()` (0..10); `setWoundInfectionLevel(x)` also sets the flag, by
  `x > 0` `[bytecode]`. Left alone the level grows by about 0.1 an hour, ten times that with glass in the wound.
- Antibiotics are `Food` with `ReduceInfectionPower = 50`; eating adds it to `getReduceInfectionPower()` of the character
  (`BodyDamage.JustAteFood`), and it wears off with or without an infected wound: about 4 hours of the game a dose, 13 an
  hour with an infected wound, 11 without `[game run]`.
- `DrainableComboItem`: `UseDelta = 0.1` is ten uses; `UseAndSync()` takes one, on a server too; `getCurrentUses()`.
- `Events.EveryTenMinutes` misses no step at 25 times the speed with a 6-minute day `[game run]`. For tests:
  `getGameTime():setMinutesPerDay(m)` and `setMultiplier(x)`.

### The field of view (V32, 42.23)

`[bytecode]`; the alpha and the look direction also `[game run]`.

- `LightingJNI.updatePlayer` hands the native lighting one look vector (`IsoPlayer.getLookVector`) and one cone width
  (`calculateVisionCone`: tiredness, drink, panic, darkness, Eagle Eyed). The cone is symmetric, and there is no value for
  one side, so Lua cannot bend what the game counts as seen.
- `getLookVector` follows the animation's angle plus the upper body's twist, so it is where the character aims. Lua reads
  it without a `Vector2` as `getLookDirectionX()` and `getLookDirectionY()` (no vanilla Lua caller).
- `setAlphaAndTarget(playerIndex, a)` sets both alphas of a character for one player; `getAlpha(playerIndex)` reads the
  current one. No vanilla Lua caller. When it may be set: "Character alpha per player" in §8. Set in `OnTick`, it holds
  until the frame is drawn: in 266 frames of turning around, no zombie in full darkness was above 0.01 `[game run]`.
- `IngameState.updateInternal` runs `IsoWorld.update` and then `onTick` (`Events.OnTick`), before the frame is drawn.

### Wounds, falls and bodies (V32, 42.23)

`[bytecode]` unless marked. The wound timers, the falls and the drinking also work in a running game (the test kit's
scenes, 2026-12-24).

- `getAttackedBy()` is set by a zombie's attack (`Bite.process`, `AttackState`), by `Hit` (the weapon's holder) and by a
  car. `IsoGameCharacter.Hit` fires `OnWeaponHitCharacter(attacker, target, weapon, damage)`, then
  `OnPlayerGetDamage(target, "WEAPONHIT", damage)`, both **before** the wound; a car fires `OnPlayerGetDamage(player,
  "CARHITDAMAGE", damage)` and nothing in god mode or without PvP.
- A wound is seen by its timer growing: `getScratchTime/getCutTime/getDeepWoundTime/getBiteTime` of the `BodyPart`.
- A trip on the run: `setBumpFall(true)` + `setBumpType(...)`; `pushedFront` falls on the back, the others on the face.
  `fallenOnKnees()` never hurts the head.
- Under the feet: `square:getBrokenGlass()`, `getWorldObjects()`, the floor sprite's property `FootstepMaterial`.
- `FluidContainer:getPoisonEffect()` ends in `Deadly`; `ISDrinkFluidAction:updateEat` drinks, in single player and on the
  server `[Lua]`.
- What covers the eyes: `getWornItem(ItemBodyLocation.X)` with `EYES`, `MASK_EYES`, `MASK_FULL`, `FULL_HAT`,
  `FULL_SUIT_HEAD`, `SCBA`; `getScratchDefense()` is 50-100 for full helmets and hard masks, 5-10 for cloth, 0 for glasses.
- A body: `square:getDeadBodys()`, `isZombie()`, `isSkeleton()`, `getDeathTime()` (world age in hours); its modData is
  saved with it.
- `Food` ages by `age` in days: `setAge(days)`, `isFresh()` is `age < DaysFresh`; a working fridge multiplies the time by
  0.2 with the default sandbox. `DaysFresh` is a whole number. `CantEat = true` takes "Eat" out of the menu `[Lua]`.
- A timed action in multiplayer: `NetTimedAction.set` reads the parameter names of the action's `new` and sends the
  **fields of the same names**, so the two must match.
- `IsoPlayer.new(getCell(), desc, x, y, z)` + `setNpc(true)` makes a player nobody plays. `OnPlayerUpdate` fires for them,
  with player index 0: handlers must ask `isLocalPlayer()`.
- In single player such a person is not drawn: `FBORenderCell.renderMovingObject` skips the class `IsoPlayer`, and only
  the players on the screen are drawn apart. `person:render(x, y, z, square:getLightInfo(0), true, false, nil)` in
  `RenderOpaqueObjectsInWorld` (once a frame) draws them; in the text pass, `OnRenderTick` or later it does not
  `[bytecode, game run]`.
- `IsoPlayer.updateLOS` of such a person hides from player 0 what the person does not see, the player's own figure too.
  `getPlayer():setAlphaAndTarget(0, 1)` every tick puts it back. `dressInRandomOutfit()` does nothing for them;
  `setWornItem` works `[bytecode, game run]`.
- With `Zombies = 6` (none) `addZombiesInOutfit` returns an empty list; `ZombieConfig.PopulationMultiplier = 0` keeps the
  map empty and still lets it work `[game run]`.

### A dedicated server (V32 stage 6, 42.23)

`[game run]` with a local dedicated server and two players, unless marked.

- It starts from the game's own files: `zombie.network.GameServer` with `-nosteam -servername -ip -port -udpport
  -adminpassword -cachedir`. Its log is `server-console.txt`.
- **Events there.** `OnTick` and `OnTickEvenPaused` fire about ten times a second (an earlier note here said they do not),
  and so do `OnPlayerMove`, `EveryOneMinute`, `EveryTenMinutes`, `OnClientCommand`, `OnWeaponHitCharacter` and
  `OnPlayerGetDamage`. **`OnPlayerUpdate` does not**, and neither does `OnPlayerDeath` for the players
  (`IsoPlayer.OnDeath` returns at once on a server `[bytecode]`): ask `isDead()`.
- **What it knows of a player.** Wounds: the `BodyDamage` timers grow in the tick of the attack, and `getAttackedBy()` is
  the zombie, half a tile away. The traits, what they wear and hold, `isRunning()`. **Not a fall**: the bump type and
  `isBumpFall()` stay on the player's client, so the client has to tell.
- `sendServerCommand(player, module, command, args)` reaches one client, without `player` all of them; there it is
  `Events.OnServerCommand(module, command, args)`. `sendClientCommand` fires `OnClientCommand(module, command, player,
  args)`.
- `HaloTextHelper` called on the server sends a ready text, in the server's language. To let each player read their own,
  send the text's key (`Notice`).
- **What a client sends at `OnCreatePlayer` is lost** when it has just joined: the server does not know the player yet. Two
  seconds later it arrives. Ask again until there is an answer (`ServerNews`).
- A car's impact on a player: damage 0 at 2 m/s up to 10 at 20 m/s, one event an impact. Over a body lying under the
  wheels the same event comes every tick with less than 0.1 `[bytecode]`; 13 km/h by
  `getCurrentSpeedKmHour()` gave 0.10, 22 km/h 1.22.
- A blow between players needs the server's `PVP` and lands from about 0.65 of a tile. `OnWeaponHitCharacter` fires on
  both sides.
- A new character after death keeps the online id, and the traits picked for them are on the server at once.
- **A mod that is a symlink** breaks the file check on joining (`NetChecksum`, a null path); a copy passes.
- `setGodMod(true)` from Lua does not stay on on the server.

## 3. Input and key bindings

**Gamepad** `[install]`. Lua gets no event for a gamepad button in play (only connect/activate events). Extra
actions live on vanilla's radial wheels: D-pad right calls `ISDPadWheels.onDisplayRight(joypadData)` through the
table on every press (`client/ISUI/Gamepad/JoyPadSetup.lua:820`), which fills `getPlayerRadialMenu(player)` and
shows it (`client/ISUI/ISDPadWheels.lua:63`); nothing is built while the game is paused. `ISRadialMenu:addSlice(text,
texture, command, arg…)` also updates a menu already on screen (`javaObject:addSlice`, `ISRadialMenu.lua:44`); the
chosen slice calls `command(arg…)`. So a mod can wrap `onDisplayRight` and add its own slices after vanilla's.

- `PZAPI.ModOptions:create(modOptionsID, name)` (`client/PZAPI/ModOptions.lua:247`) `[vanilla]`
- `options:addKeyBind(id, name, key, tooltip)` (`client/PZAPI/ModOptions.lua:182`). The default `key` is a
  `Keyboard.KEY_*` constant. `[vanilla]`
- Read the bound key with `option:getValue()`. `[wiki]` ([ModOptions](https://pzwiki.net/wiki/ModOptions))
- Events: `Events.OnKeyPressed`, `Events.OnKeyStartPressed` and `Events.OnKeyKeepPressed` all have vanilla
  users, e.g. `client/Chat/ISChat.lua:1178`. `[vanilla]` The handler argument is the key code. `[B41]`
- `OnKeyPressed` fires when a key is **released**, and not at all while a text field is being typed in
  (`Core.currentTextEntryBox.isDoingTextEntry()`), so chat never triggers mod keys. It does fire while the game
  is paused; vanilla handlers check `isGamePaused()` themselves (`Foraging/ISSearchManager.lua:1462`).
  `[bytecode]` (`GameKeyboard.update`)
- 42.21.0 adds a `KeybindId` registry and `isKeyPressed` variants that take it. `[wiki]` Relevant only if we target 42.21.
- Which keys are free, the mouse's side buttons and the seat key: section 7, "Input and options".

## 4. Lifecycle events

| Event | Args | Evidence |
|---|---|---|
| `OnGameBoot` | none | `[vanilla]` (14 users, e.g. `shared/NPCs/MainCreationMethods.lua:6364`) |
| `OnGameStart` | none | `[vanilla]` (36 users, e.g. `client/Chat/ISChat.lua:1186`) |
| `OnNewGame` | `player`. Fires for every new character, not only new worlds | `[vanilla]` (`shared/Items/SpawnItems.lua:299`); args `[wiki]` |
| `OnCreatePlayer` | `playerIndex` first (e.g. `ISPlayerData.lua:158`, `createPlayerData(id)`) | `[vanilla]` |
| `OnPlayerUpdate` | `player`. Local players only, every tick. Fires inside the player's update **before** its line-of-sight pass (`IsoPlayer.updateInternal1`: `updateInternal2` → `updateLOS`) | `[install]` (`client/Tutorial/Steps.lua:1919,1922`); order `[bytecode]` |
| `OnTick` | none. Once per update, **after** the world update (players, zombies) and before rendering; not while paused | `[install]` (22 users, e.g. `server/Foraging/forageServer.lua:502`); order `[bytecode]` (`IngameState.updateInternal`: `IsoWorld.update` then `onTick`) |
| `OnRenderTick` | not confirmed | `[unverified]` |

Helpers used with these events `[vanilla]`:
- `getSpecificPlayer(index)` (587 uses)
- `player:getPlayerNum()` (467 uses)
- `isDebugEnabled()`: true when launched with `-debug` (41 uses)
- `getCore():getVersion()`: the game version string (`client/OptionScreens/MainScreen.lua:1668`)

## 5. Sound

**Emitting a noise zombies react to** `[vanilla]`:

```lua
addSound(source, x, y, z, radius, volume)
-- vanilla: client/BuildingObjects/TimedActions/ISBuildAction.lua:103
addSound(self.character, self.character:getX(), self.character:getY(), self.character:getZ(), worldSoundRadius, worldSoundRadius)
```

- There are 47 vanilla call sites. `radius` is the reach in tiles. From B41 decompiled source, a zombie's
  attraction weight is `volume * (1 - dist/radius)`, and zombies choose the highest-weighted sound.
  The semantics are `[B41]`; the signature is `[vanilla]`.
- `WorldSoundManager.addSound` has overloads with `stressHumans`, `zombieIgnoreDist`, `sourceIsZombie`, `doSend`
  and `remote` flags. `[javadoc]` Whether Lua can call them is `[unverified]`.
- Zombie hearing is scaled by the sandbox Hearing setting (`getHearingMultiplier`). `[javadoc]`

**Vanilla shout** `[vanilla]`: `playerObj:Callout()` (`client/ISUI/ISDPadWheels.lua:137`) and
`self.character:Callout(false)` (`client/ISUI/ISEmoteRadialMenu.lua:162`). The loudness logic is in Java.
This is the closest vanilla analogue to our click.

**Playing a clip on the character** `[vanilla]`:

- `character:getEmitter():playSound("Name")` plays a positional sound (40 vanilla call sites, e.g. `ISBuildAction.lua:83`).
- `character:playSoundLocal("Name")` plays for the local player only (15 call sites, e.g. `ISUI/Maps/ISMap.lua:210`).
- Playing a sound and attracting zombies look like **separate** mechanisms: vanilla build actions call both
  `playSound` and `addSound`. For the click we call both explicitly.
- Custom sound definition in a script, confirmed for 42.21 in §7:
  `sound TB_Click { category = Player, clip { file = media/sound/tb_click.ogg, distanceMax = 10, } }`.
  `distanceMax` is how far players hear it, not how far zombies hear it.

**Observing sounds** `[stub]`:

- `Events.OnWorldSound(x, y, z, radius, volume, source)` fires for WorldSoundManager noises, i.e. everything
  created through `addSound`. It has **no vanilla Lua users**. Whether it fires on the client or the server, and
  in SP, is `[unverified]`. This is a critical in-game test.
- **Its arguments** `[bytecode]` (`WorldSoundManager$WorldSound.init`): the event fires when a world sound is
  created, with integers `x, y, z, radius, volume` and the `source` object exactly as passed to `addSound`.
- **Sources seen in the engine** `[bytecode]` (callers of `WorldSoundManager.addSound` that pass `this`):
  `IsoDoor.Thump`, `IsoWindow.smashWindow` / `Thump` / `WeaponHit`, `IsoThumpable.Thump` / `WeaponHit` /
  `animalHit`, `IsoBarricade.Thump` / `WeaponHit`, `IsoGenerator.update`, `BaseVehicle.onHornStart` /
  `update` (engines through `addSoundRepeating`, which creates a new world sound, and so a new event, on every
  call). Characters pass themselves (`addSound(self.character, …)` in vanilla Lua; `WorldSound` also
  records `sourceIsZombie` and `sourceIsPlayer`). The source can be nil. The mod classifies it with
  `instanceof` (`Hearing.categoryOf`); anything else is an unknown sound.
- Recognized sources are drawn with verified calls: player-built doors and windows are `IsoThumpable` with
  `isDoor()` / `isWindow()` (`server/ISObjectClickHandler.lua:164`) `[install]`; an object's `getSprite()` and
  `getSquare()`; a vehicle's footprint from `vehicle:getScript():getExtents()` (x = width, z = length,
  `client/Vehicles/ISUI/ISVehicleSeatUI.lua:206`) `[install]` and `vehicle:getWorldPos(localX, localY, localZ,
  Vector3f)`. That last call rotates a vehicle-local point (x right, y up, z forward) by the vehicle's
  transform and returns world x, y and level `[bytecode]`. `Vector3f.new()` with `:x()` / `:y()` is used by
  vanilla Lua (`shared/TimedActions/ISRestAction.lua:218`) `[install]`. `getAngleY()` is **not** a heading: it
  is the middle Euler angle (±90°) `[bytecode]`.
- **The player's own sounds** (design D9, `OwnSounds`), checked 2026-10-19 with switches decoded by
  `tools/disasm_class.py`, over every world-sound call site in the jar `[bytecode]`:
  - **Doors and windows opening or closing make no world sound.** `IsoDoor.ToggleDoorActual` plays the door's sound
    through the character's emitter (`playDoorSound(chr.getEmitter(), "Open" / "Close")`) and calls no
    `WorldSoundManager.addSound`; no window toggle does either. Doors make world sounds only when thumped or hit
    (`IsoDoor.Thump`, `WeaponHit`). So the mod watches the doors and windows around the player instead:
    `IsoDoor:IsOpen()` `[install]`, `IsoWindow:IsOpen()` (`ISOpenCloseWindow.lua:26`) and `isSmashed()`
    (`ISRemoveBrokenGlass.lua:6`) `[install]`, `IsoThumpable:isDoor()` / `isWindow()` `[install]` and `IsOpen()`
    `[bytecode]`, `getNorth()` for the edge.
  - **Steps are world sounds** with the character as the source: `IsoGameCharacter.DoFootstepSound` adds one at the
    character's square with radius = volume = `ceil(v × 10)` on about every second step (sneaking far less often),
    halved indoors, where v comes from the gait (sneak walk 0.2, walk 0.5, run 1.3, sprint 1.8) × 1.4 and the traits
    (graceful 0.6, clumsy 1.2, no shoes 0.5, Lightfoot, Nimble). Only while moving, so a standing player's own world
    sound is not a step.
  - **A shout** (`IsoGameCharacter.Callout`) adds its world sound (radius 30, 90 with a megaphone; 6 or 18
    sneaking: a whisper) and then calls `SayShout`, so the player is speaking (`isSpeaking()`) right after the
    sound. The mod decides a standing player's sound on the next update and drops it if they speak.
  - **Attacks.** `IsoLivingCharacter.DoAttack` adds a world sound with the weapon's `getSoundRadius()` and
    `getSoundVolume()`. Shots: vanilla `ISReloadWeaponAction` calls `character:addWorldSoundUnlessInvisible(
    weapon:getSoundRadius() × FirearmNoiseMultiplier (× 0.5 indoors), weapon:getSoundVolume(), true)` `[install]`.
    `Events.OnWeaponSwingHitPoint(character, weapon)` fires at a swing's hit point; vanilla uses it for shots
    (`ISReloadWeaponAction.onShoot`, `:470`, `:542`) `[install]`.
  - **A smashed window** (`IsoWindow.smashWindow`): `addSound(window, x, y, z, radius 10, volume 20, …)`. Smashing it
    from the context menu is the timed action `ISSmashWindow` (`complete` → `window:WeaponHit(character, nil)`)
    `[install]`. `player:isDoingActionThatCanBeCancelled()` says a timed action is under way (vanilla's
    `isPlayerDoingActionThatCanBeCancelled`, `MainScreen.lua:1689`) `[install]`; it is also true while reading or
    eating. The action itself is `ISTimedActionQueue.getTimedActionQueue(character).queue[1]`
    (`client/TimedActions/ISTimedActionQueue.lua:148`; vanilla reads `.queue[1]` in `ISExtinguishCursor.lua:59`)
    `[install]`, and actions keep what they work on in their fields (`ISSmashWindow.window`,
    `ISBarricadeAction.item`) `[install]`, so the mod counts an object's sound as the player's only when they just
    swung at it or their current action holds it.
  - Vanilla timed actions add world sounds with the character as the source: building (`ISBuildAction.lua:103`),
    barricading, unbarricading, destroying furniture (20, 10), digging, plowing (10, 1), fishing (20, 1), picking up
    glass (20, 1) and others `[install]`.
- `Events.OnAmbientSound(name, x, y)` covers sound meta events and alarms.
- There are **no** dedicated Lua events for footsteps, zombie vocalizations, doors or vehicles.
- Multiplayer: zombie AI is server-authoritative. `sendClientCommand` and `sendServerCommand` are available. `[javadoc]`

## 6. Rendering, projection and geometry

### Darkness candidates

**SearchMode**, the engine vignette used by foraging "search mode". It is the strongest candidate.

- `getSearchMode()` returns the manager. `sm:setOverride(playerIndex, bool)` and `sm:setEnabled(playerIndex, bool)`
  are used at `client/DebugUIs/DebugMenu/General/ISSearchMode.lua:268-270`. `[vanilla]`
- It has per-player parameters: radius, gradient, blur, desaturation and darkness, each with **exterior**
  and **interior** values, plus a fade time. The debug panel exposes all of them
  (`ISSearchMode.lua:72-135`). Vanilla sets targets with `sm:getDarkness():setTargets(a, b)` and
  `sm:getRadius():setTargets(a, b)` (`client/Foraging/ISSearchManager.lua`). `[vanilla]`
- There are 174 vanilla references. It is a real, maintained B42 system.
- Unknown: whether darkness reaches **full black** outside the radius, and whether the player sprite stays
  visible inside it. `[unverified]` This can be tested with no code (see technical-research.md, E1).
- The full API is on `SearchMode` `[javadoc]`: `getSearchModeForPlayer(i)`, `isEnabled/setEnabled(i, b)`,
  `isOverride/setOverride(i, b)` (direct values instead of targets), `isOverrideSearchManager/setOverrideSearchManager(i, b)`,
  and `getFadeTime/setFadeTime`.
- Per-player parameters are `getRadius()`, `getGradientWidth()`, `getBlur()`, `getDesat()` and `getDarkness()`.
  Each has `getMin()`, `getMax()`, `getStepsize()` and `setTargets(exterior, interior)` (`ISSearchManager.lua:1078-1082`).
  Direct values are `setExterior`/`setInterior` (debug panel). `[install]`
- **Vanilla foraging drives the overlay every update.** `ISSearchManager:updateOverlay` (`ISSearchManager.lua:1055`)
  sets the targets and `setEnabled(player, isSearchMode)`, so a mod that only calls `setEnabled` gets switched
  off again. The handover is `setOverrideSearchManager(i, true)` **plus** a direct call to vanilla's
  `ISSearchManager.handleOverride(state, playerNum)` (`:1450`). That handler sets `manager.isOverride`, which makes
  `updateOverlay` return early (`:1056`). It also leaves search mode, and `checkShouldDisable` keeps foraging off
  while the override lasts (`:1102`). `[install]`
- `setOverrideSearchManager` only sets a Java flag. `Events.OnOverrideSearchManager` is registered, and vanilla
  listens to it, but nothing in the engine or in vanilla Lua raises it. `[bytecode]` (`SearchMode`,
  `LuaEventManager.AddEvents`) So the direct call is required. It needs a live player: `getManager(nil)` would
  create a manager for no character.
- A new player object gets a new search manager (`ISSearchManager.createUI` on `OnCreatePlayer`, `:1395`),
  which does not know about an earlier override. `Darkness` therefore releases and re-applies it on player creation.
- Implemented in `client/TotalBlindness/Darkness.lua` (Phase 4).

**Other options** (weaker):

- `ClimateManager`: `getClimateManager()` is used widely `[vanilla]`. `setNightStrength`, `setAmbient` and
  `setDayLightStrength` exist `[javadoc]`. Full black is `[unverified]`. It is global, not per-player.
- Full-screen UI overlay: `ISUIElement:drawRect(x, y, w, h, a, r, g, b)` `[vanilla]`. It draws after the
  world, so it also covers the player sprite. It could be used with a hole around the player.
- Per-object alpha: `IsoObject:setAlpha(playerIndex, a)`, `setTargetAlpha(playerIndex, a)`. It would need a
  per-tile sweep and would fight the engine's own fading. For characters, see §8.
- Shaders: no proven Lua path. `[unverified]`

### Render hooks

- `Events.OnPostUIDraw` and `Events.OnRenderTick` both have vanilla users, e.g. `LastStand/LastStandSetup.lua:22`
  and `ISUI/Gamepad/JoyPadSetup.lua:1262`. `[vanilla]`
- `OnPreUIDraw`, `OnPostRender` (no args) and `OnPostFloorLayerDraw(z)` are documented. `[stub]`
  ([PZEventDoc](https://github.com/demiurgeQuantified/PZEventDoc/blob/develop/docs/Events.md))

### Drawing primitives

- UI element methods `[vanilla]` (`client/ISUI/ISUIElement.lua`):
  - `drawLine2(x, y, x2, y2, a, r, g, b)` (`:1229`, used by the seam editor)
  - `drawLine(tex, x, y, x2, y2, thickness, a, r, g, b)`
  - `drawPolygon(...)`
  - `drawRect(...)`
- In these UI methods **alpha comes first**. In SpriteRenderer calls it comes last.
- `getRenderer()` returns a SpriteRenderer `[vanilla]`. Its methods, per the 42.21 bytecode (`SpriteRenderer`,
  `GenericSpriteRenderState`) `[bytecode]`:
  - `renderlinef(tex, x1, y1, x2, y2, r, g, b, a, w1, w2)`, all floats. The quad is offset by ±w in both x and y at
    each end, so the visible width is about 2w (up to 2.8w on a diagonal). The mod draws its lines with it.
  - `renderlinef(tex, x1, y1, x2, y2, r, g, b, a, int w)`
  - `renderline(tex, int x1, int y1, int x2, int y2, r, g, b, a[, w])`: coordinates rounded down to whole pixels.
  - `renderPoly(x1..y4, r, g, b, a)`: one quad in one colour (a null texture, as `renderlinef(nil, …)`).
  - `renderPoly(tex, x1..y4, r, g, b, a)`: the whole texture on the quad.
  - `renderPoly(tex, x1..y4, r, g, b, a, u1, v1, u2, v2, u3, v3, u4, v4)`: the texture with a UV per corner, in corner
    order (`GenericSpriteRenderState.renderPoly` sets `TextureDraw.u0..u3`, `v0..v3`); skipped while the texture is
    not ready (`isReady`). Look G (design D8) draws every face's rows with it: one 8×4096 texture of 1-px rows, v taken
    from the screen y, so a face is one call and all rows fall on the same screen rows.
  - A texture's UVs run from `getXStart()`/`getYStart()` to `getXEnd()`/`getYEnd()`; a power-of-two image has 0..1.
  - `renderRect(int x, int y, int w, int h, r, g, b, a)`.
- The only vanilla `renderPoly` call is in a WIP file whose event hook is commented out
  (`server/ISBuildingBlueprintManager.lua:1,52`), so no vanilla code proves it at run time. The mod guards it: if it
  throws, faces and rows switch off, outlines stay (`LinePainter.fallBack`, logged once). Not yet seen in the game.
- UI textures load with `getTexture("media/ui/<file>.png")` (625 vanilla uses); a mod's own `media/ui` files are found
  the same way. `[install]`
- **Text above heads** `[bytecode]`: `IsoGameCharacter.getHaloTimerCount()` is the halo note's clock
  (`haloNote.getInternalClock()`, 0 when none shows; HaloTextHelper texts end up there), and `isSpeaking()` calls
  `IsSpeaking()`. No vanilla Lua caller; the mod reads them in pcall. That text is drawn in the text pass (frame
  order, §8): over the mod's layer there, under it when the layer falls back to `OnPreUIDraw`; the echo's black faces
  leave room above the player's head while it shows. The game places it (and the progress bar) 128 pixels above the
  feet at zoom 1 (`renderlast`: `getNameCoords(…, offsetY + 128, zoom)`), about the top of the mod's figure's head.
- A dashed line is many short segments, one draw call per dash. Every overlay caps its lines and quads per frame.

### World → screen projection `[vanilla]`

```lua
isoToScreenX(playerIndex, x, y, z)   -- client/Foraging/ISBaseIcon.lua:167, Fishing/TensionUI.lua:11
isoToScreenY(playerIndex, x, y, z)
getCore():getZoom(playerIndex)
getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex)   -- split-screen offsets
```

`screenToIsoX/Y` and `IsoUtils.XToScreen` also exist. `[javadoc]`

### Blank canvas (Phase 4)

- **`Events.OnPreUIDraw`** fires after the world is drawn and before UI elements. Vanilla draws there
  (`client/erosion/debug/DebugDemoTime.lua:117,178`). `[install]`
- `getRenderer():renderRect(x, y, w, h, r, g, b, a)`. Only a disabled vanilla file uses it
  (`server/ISBuildingBlueprintManager.lua:41`), so it is proven at runtime by T4. `[install]`
- `getPlayerScreenLeft/Top/Width/Height(playerIndex)` give the viewport (split-screen aware), with 100+
  vanilla uses. `isoToScreenX/Y` return absolute screen coordinates: `ISBaseIcon:getScreenDelta` subtracts
  the viewport origin only because its parent sits there (`client/Foraging/ISBaseIcon.lua:390`). `[install]`
- **`ISUI3DModel`** (`client/ISUI/ISUI3DModel.lua`) is a UI element wrapping Java `UI3DModel`. Methods:
  - `setCharacter(character)` copies the look of a live character
  - `setIsometric(bool)`
  - `setDirection(IsoDirections)`
  - `setState(state)`
  - `setAnimSetName`
  - `setVariable`
  - `setZoom`, `setXOffset`, `setYOffset`, where vanilla's default is 0 (`ISDebugAvatarUI.lua:316`)

  The default anim set's states, listed in `media/AnimSets/player-avatar/`, are `idle`, `walk`, `run` and
  `ext`. Vanilla uses it for avatars (`ISMakeUpUI.lua:26`, `ISDebugAvatarUI.lua`). `[install]`
  The mod used it for the player's own body until V23; in the game the model stood still, and Lua cannot reach its
  `AnimatedModel` (`UI3DModel` has no getter for it) to tint it, so the body is now the echo's own silhouette
  (design D9). Sitting: `isSitOnGround()` (`ISHandcraftAction.lua:42`), `isSittingOnFurniture()`
  (`ISMoveableCursor.lua:518`), `getVehicle()` `[install]`.
- **The game's character files** `[install]` (read by `tools/xmodel.py`, design D10): models and animations are text
  DirectX files (`xof 0303txt`): `media/models_X/Skinned/MaleBody.x` (617 vertices, 916 triangles, 28 skinned bones,
  y up, about 0.98 units tall, facing -z: the toes point that way, the left side +x), clothes that are meshes in
  `models_X/Skinned/Clothes/` (`Bob_Trousers.x`) and hair in `models_X/Skinned/Hair/`; animations in `media/anims_X/Bob`
  and `/Zombie` (4800 ticks a second; `Bob_Walk` and `Bob_Run` cycles 3200 ticks, a walk about 1.2 tiles, a run about
  1.6). Animation keys are scale, rotation (w x y z) and translation; the rotation is the conjugate of what
  `D3DXMatrixRotationQuaternion` takes (a frame's bind matrix and its key agree only so). Clothes that are textures
  (`m_BaseTextures` in `media/clothing/clothingItems/*.xml`: T-shirts, shirts, shoes) are laid over the skin texture.
  UI images live in texture packs: `media/texturepacks/*.pack` start with `PZPK`, a version (1) and a page count, then
  per page its name, entries (name, x, y, w, h, offset x, offset y, full w, full h) and a PNG of the page.
- **Swings and what is held** (design D14):
  - `Events.OnWeaponSwing(character, weapon)` `[bytecode]`: `SwipeStatePlayer` triggers it as a player's swing,
    shot or shove starts; no vanilla Lua listens to it. `OnWeaponSwingHitPoint` fires at the hit,
    `OnPlayerAttackFinished` at the end.
  - The player's animation set picks a swing by the animation variable `Weapon` (`AnimSets/player/melee/1handed`,
    `2handed`, `heavy`, `ranged/handgun`, `firearm`: `1handed`, `knife`, `2handed`, `spear`, `heavy`, `handgun`,
    `firearm`) and shoves on `bDoShove` (`shove/ShoveDefault.xml`: `Bob_Shove`). Lua reads them with
    `getVariableString` / `getVariableBoolean` `[install]` (`ISInventoryPaneContextMenu`: `PerformingAction`). The
    swings: `Bob_Attack1Hand01_Hit`, `Bob_AttackKnife01_Hit`, `Bob_AttackBat01_Hit`, `Bob_AttackSpear02_Hit`,
    `Bob_Attack2H_Heavy01_Hit` (2.5 s), `Bob_AttackHandgun`, `Bob_AttackRifle`.
  - Weapons are static models (`media/scripts/generated/models_weapons.txt`: `mesh = weapons/2handed/Baseballbat`)
    held at the right hand's prop bone `Bip01_Prop1`, their own origin in the grip; `attachment Bip01_Prop2` places
    the off hand's. `Events.OnEquipPrimary(player, item)` `[install]` (`FishingHandler.lua`).
  - **The variable `Weapon`** `[bytecode]` (`WeaponType.getWeaponType`, set by `IsoGameCharacter.setPrimaryHandItem`
    and `setSecondaryHandItem`; `IsoPlayer.getWeaponType` reads `throwing` for a while after a throw): `SwingAnim`
    `Stab` is `knife`, `Heavy` `heavy`, `Throw` `throwing`; a ranged weapon `firearm` when two-handed and held in both
    hands, else `handgun`; anything else (`Bat`, `Spear`, `Stone`) `1handed`, or `2handed` (`Spear`: `spear`) when a
    two-handed weapon is held in both hands; `Chainsaw` by its type; nothing, or what is no `HandWeapon`, is `""`.
- **What is held, by its model** (design D17): weapon items (`ItemType = base:weapon` in
  `media/scripts/generated/items/weapon.txt`) name their model by `WeaponSprite` or, one per variant,
  `WeaponSpritesByIndex` (no `StaticModel`) `[install]`; `HandWeapon.getStaticModel()` returns the variant's model,
  else the static model, else the weapon sprite `[bytecode]`, and `ModelManager` draws that one on `Bip01_Prop1`
  (`Bip01_Prop2` for a different item in the off hand). Vanilla Lua calls `getPrimaryHandItem()` 268 times and
  `:getStaticModel()` 29 (`ISMultiStageBuild.lua:22` on the hand item) `[install]`. ~450 weapon models in
  `models_weapons.txt` (plus throwables in `models_items.txt`) use ~356 meshes in `models_X/weapons/{1handed,2handed,
  firearm}`; a few are `.fbx` only (`PipeBomb`, `EntrenchingTool`).
- **Stomping and striking at the floor** (design D17) `[install]` + `[bytecode]`:
  - `AnimSets/player/stomp/StompDefault.xml`: `Bob_AttackFloorStamp` (1.233 s at speed 1.28; `AttackCollisionCheck`
    `Stomp` at 33 %), chosen by `isStompAnim` (`shove/ShoveDefault.xml` requires it false); variants by `Weapon`:
    `_2Hheavy` (heavy), `_Bat` (2handed, spear), `_Hgun` (handgun), `_Rifle` (firearm).
  - `melee/*/*OnFloor.xml` extend each kind's default node with `AimFloorAnim` true: `Bob_AttackFloor1Hand` (1.0 s),
    `Bob_AttackFloorStab` (1.367 s), `Bob_AttackFloorBat` (1.0 s), `Bob_AttackFloorSpear` (1.1 s),
    `Bob_AttackFloor2H_Heavy` (2.0 s), at `CombatSpeed`; none for guns or the chainsaw.
  - `SwipeStatePlayer.enter`: `OnWeaponSwing` is triggered (offset 281) **before** the swing's kind is set:
    `setAimAtFloor` (350), the stomp when the target lies within 0.6 tiles and stomping is not disabled
    (`setShoveStompAnim`, 548; `IsoGameCharacter` exposes it as the boolean variable `isStompAnim`), and
    `setVariable("AimFloorAnim", ...)` (565, not for a remote player). `bDoShove` is already set and stays true for a
    stomp. So a listener reads `isStompAnim` and `AimFloorAnim` a frame later (`PlayerAvatar` reads them for 200 ms).
    No vanilla Lua reads either.
- **Lying on the floor** (design D14): `isOnFloor()` `[install]` (`XpUpdate.lua`), on the front `isFallOnFront()`
  `[bytecode]`; `IsoZombie.isProne()` is on the floor, crawling or eating. The game's own idles:
  `Zombie_Idle_FloorOnBack`, `Zombie_Idle_FloorOnFront`.
- **A zombie reeling back or going down** (design D15): B42 runs a zombie by action states
  (`media/actiongroups/zombie/<state>/`, transitions on animation variables such as `bStaggerBack`, `bDead`,
  `bOnFloor`) and keeps a `State` for each: `IsoZombie.initializeStates` `[bytecode]` maps `staggerback`,
  `staggerback-knockeddown`, their `-ragdoll` forms and `vehicleCollision-staggerback` to `StaggerBackState`;
  `falldown` (and its `-headleft`, `-uppercut`, `-knifedeath`... forms), `knockeddown-*`, `hitreaction-shothead-*` and
  `vehicleCollision-falldown` to `ZombieFallDownState`; `hitreaction*` (a flinch) to `ZombieHitReactionState`;
  `onground` to `ZombieOnGroundState`; `getup*` to `ZombieGetUpState`. `StaggerBackState`, `ZombieFallDownState`,
  `ZombieOnGroundState` and `ZombieGetUpState` are exposed to Lua (`LuaManager$Exposer.exposeAll` `[bytecode]`),
  `ZombieHitReactionState` is not; vanilla compares `getCurrentState() == ZombieOnGroundState.instance()` `[install]`
  (`Tutorial/Steps.lua:928`), and `IsoZombie.isIdleOrStaggering` does the same with `StaggerBackState`. No vanilla Lua
  reads `isStaggerBack`, `isKnockedDown` or `getActionStateName` (all three exist `[bytecode]`). A zombie a blow kills
  stays an `IsoZombie` (`isDead()`) through its fall, then becomes a body.
  The clips: `staggerback` plays `Zombie_StaggerBack`, `Zombie_ShoveStagger_2m` (and `Left`/`Right`, `_Small`),
  `Zombie_PushedFwd_FromBehind`; `staggerback-knockeddown` `Zombie_StaggerBackFall`; `falldown` `Zombie_Death`,
  `Zombie_DeathBehind` `[install]` (`AnimSets/zombie`). Every zombie action state has a `to_falldown` transition on
  `bDead` `[install]`: a zombie the blow kills goes down through `ZombieFallDownState`. Their root bone (`Bip01`) travels: `Zombie_StaggerBack` goes
  0.63 units back, `Zombie_StaggerBackFall` 1.04 and ends as `Zombie_Idle_FloorOnBack` lies (root at the origin, height
  0.079); walking and idle clips keep it within 0.03 `[install]` (read by `tools/xmodel.py`). The game moves the
  character by that travel, so frames of these clips are rendered with the root pinned (`render_figure.pinned`).
- **A car's engine and speed** (design D15): `vehicle:isEngineRunning()` `[install]` (38 uses, `Vehicles.lua`),
  `vehicle:getCurrentSpeedKmHour()` `[install]` (10 uses), negative in reverse; on a client it is the speed the server
  sent when someone else drives `[bytecode]`. `player:getVehicle()` is the car a player sits in, driver or passenger.
  Getting in (`BaseVehicle.enter`: `setPassenger`, `setVehicle`, `setCollidable(false)`) `[bytecode]` leaves the
  character on its square among the moving objects, so a scan finds people sitting in cars. The seats:
  `vehicle:getMaxPassengers()` and `vehicle:getCharacter(seat)` (0-based) `[install]` (`Vehicles.lua:817`).
- **Loading a texture** `[bytecode]`: `getTexture(path)` is `Texture.getSharedTexture(path)`, which loads with flags
  4 (compressed: `GL_COMPRESSED_RGBA` when the driver has `GL_ARB_texture_compression`) whenever
  `TextureID.useCompression` is on, the game's texture compression option (`textureCompression` in `options.ini`, on by
  default). `Texture.getSharedTexture(path, flags)` takes the flags: 1 nearest minifying, 2 nearest magnifying,
  4 compressed, 64 mipmaps; 0 is uncompressed and smooth. `Texture` is exposed to Lua (vanilla calls its static
  `Texture.getWhite()`); nothing in vanilla Lua passes flags, so the mod asks in `pcall` (`FigureSprites`). A texture
  is shared by path: whoever loads it first decides its flags. Flag 32 clamps its edges (`GL_CLAMP_TO_EDGE`); without
  it the texture wraps round (`GL_REPEAT`, `TextureID`), so smoothing at a frame on the right or bottom edge of an
  atlas would pull in the far side: the generators keep frames a pixel apart and off those edges.
- **What a character looks like** (design D11, read by `PlayerLook`):
  - `player:getHumanVisual()`: `getSkinTextureIndex()` (0-based; the skins are `textures/Body/MaleBody01..05`,
    `FemaleBody01..05`) `[install]` (`CharacterCreationMain.lua:1796`), `getHairModel()` and `getBeardModel()` give the
    style's name (`ISCharacterScreen.lua:196`, `ISWearClothing.lua:124`) and `getHairColor()` an `ImmutableColor`
    (`getRedFloat()`...) `[install]`; `getBeardColor()` `[bytecode]`.
  - `player:getWornItems()`: `size()`, `get(i):getItem()`, `get(i):getLocation()` `[install]`. The item:
    `getClothingItem()`, `getClothingItemName()`, `getVisual():getTint(clothingItem)` (`ISInventoryPage.lua:1576`),
    `getVisual():getTextureChoice()` and `getBaseTexture()`, the index of the texture worn `[install]`. The string
    forms taking the clothing item, and `getTint(clothingItem)`, pick (and keep) a random choice when none is set yet
    `[bytecode]`; vanilla's inventory calls `getTint(clothingItem)` all the time, the mod reads only the indices.
    `ClothingItem:hasModel()` `[install]`, `getModel(female)` and `isHat()` `[bytecode]`.
  - Clothing items (`media/clothing/clothingItems/*.xml`): `m_MaleModel` / `m_FemaleModel` are skinned meshes
    (`Bob_` and `Kate_` versions) or, with `m_Static`, a model carried by `m_AttachBone` in that bone's own space (hats
    on `Bip01_Head`); `textureChoices` for meshes, `m_BaseTextures` for clothes laid over the skin; `m_HatCategory`
    (`Group01`..`05`, `default`, `nohair`, `nohairnobeard`, hoods and balaclavas included; `nobeard` on 34 masks hides
    the beard only); `m_Masks`, the body's
    parts hidden under the item, numbered as `CharacterMask$Part` `[bytecode]`: 0 Head, 1 Torso, 2 Pelvis, 3 LeftArm,
    4 LeftHand, 5 RightArm, 6 RightHand, 7 LeftLeg, 8 LeftFoot, 9 RightLeg, 10 RightFoot, 11 Dress, 12 Chest, 13 Waist,
    14 Belt, 15 Crotch. A mesh is often thinner than the body it hides: drawn over the whole body, the legs show
    through trousers.
  - Hair styles (`media/hairStyles/hairStyles.xml`): per sex, a name, a model and, for each hat category, the style
    worn under such a hat (`<alternate category="Group01" style="CrewCut" />`; `Hat`, `HatLong`... are short versions);
    beards in `beardStyles.xml`. 1795 clothing items use 474 models; 555 have none (textures on the body).
  - The player's animation set takes `Bob_` and `Kate_` animations (`AnimSets/player.xml`); the mod's frames use
    `Bob_` ones for both.
- **The car's dashboard** `[install]`: `ISVehicleDashboard` is created for every player (`ISPlayerDataObject.lua:124`)
  and shown when its driver gets in (`ISVehicleDashboard.onEnterVehicle`, `Events.OnEnterVehicle`), only for the driver
  (`vehicle:isDriver(character)`), at the bottom middle of the player's view; its panel is the dark-grey `dashboard`
  of `UI2.pack` with gauges and icons. Nothing in it reads the lighting or the screen shader. `vehicle:getSeat(player)`
  `[install]`, `getPlayerVehicleDashboard(playerNum)`, `ISUIElement:isReallyVisible()` `[install]`.
- UI elements: `setWantMouseEvents(false)` becomes `setConsumeMouseEvents(false)` (`ISUIElement.lua:1837`).
  The other methods are `addToUIManager` (`:1365`), `removeFromUIManager` (`:1373`) and `backMost`
  (`:1381`). `[install]`
- Player state: `getDir()`, `isPlayerMoving()`, `isRunning()`, `isSprinting()`, `isSneaking()`. `[install]`
  `isNearWallCrouching()` `[bytecode]` (no vanilla Lua caller): the low crouch the animation set picks by
  `nearWallCrouching` (`AnimSets/player/movement/sneakWalkLow.xml`, `idle/sneakIdleLow.xml`). Sneaking strides,
  measured from the feet: `Bob_WalkSneak` about 0.8 of a walk's, `Bob_WalkLowSneak` 0.67, `Bob_RunSneak` 0.8 of a
  run's.
- Events: `OnPlayerDeath(player)`, and `OnClothingUpdated(player)` (`client/Hotbar/ISHotbar.lua:836`).
  `isShiftKeyDown()` and `Keyboard.KEY_*` (LWJGL codes) are also available. `[install]`

### Engine outlines `[vanilla]`

`obj:setOutlineHighlight(playerIndex, bool)` and `obj:setOutlineHighlightCol(playerIndex, color)` are used at
`client/DebugUIs/DebugContextMenu.lua:194-195`. Characters use `character:setOutlineHighlight(false)`.

- `setOutlineThickness` and `setOutlineHlBlink` exist. `[javadoc]`
- The outline is solid, not dashed.
- Whether it renders through darkness is `[unverified]`.

### Geometry around a point

- `square:isWallTo(otherSquare)` `[vanilla]`, e.g. `ISUI/ISButtonPrompt.lua:949`. It exists in 42.20.2, and
  42.21 expands the neighbour API with `getNorth/South/East/West`, `isWindowTo`, `GridSquareEdge` and more. `[wiki]`
- `square:getWallFull()` `[vanilla]` (`server/BuildingObjects/ISBuildUtil.lua:81`).
- `square:isHoppableTo(sq)` `[vanilla]`.
- Walls, doors and windows: `getWall(bool north)`, `getDoor(bool)`, `getWindow(bool)`, `getDoorOrWindow(bool)`,
  `getDoorTo(sq)`, `getWindowTo(sq)` `[javadoc]`.
- Blocking and objects: `isSolid()`, `isSolidTrans()`, `isBlockedTo(sq)`, `getObjects()`, `getProperties()`,
  `HasStairs()` `[javadoc]`.
- Line of sight: `LosUtil.lineClear(...)` and `getFirstBlockingIsoGridSquare(...)` `[javadoc]`. There are **no**
  vanilla Lua users, so treat them as `[unverified]`. A grid raycast built on `isWallTo` / `isBlockedTo` is the fallback.
- Square access: `getCell():getGridSquare(x, y, z)` `[B41]`. Standard, but not re-checked here.
- **Tile properties of what stands outside** (design D16), from `media/newtiledefinitions.tiles.txt` and
  `tiledefinitions_erosion.tiles.txt` `[install]`, read through `sprite:getProperties()`:
  - `PropertyContainer.has(String)` looks the name up in `TilePropertyAliasMap` (named properties), `has(IsoFlagType)`
    tests a flag bit `[bytecode]`. Of the flags used here only `vegitation`, `canBeCut`, `solid`, `solidtrans` and the
    edge flags (`collideN/W`, `HoppableN/W`, `WallN/W/NW/SE`, `WallNTrans`, `WallWTrans`) are `IsoFlagType`s; `Bush`,
    `StopCar`, `HitByCar`, `CanAttachAnimal`, `IsTrashCan`, `IsLow`, `IsHigh` are named properties. Vanilla reads
    them so: `has(IsoFlagType.canBeCut)` (`ISRemoveBush.lua:89`), `has("IsTrashCan")` (`ISInventoryPage.lua:424`),
    `has("IsHigh")`, `has("IsLow")`, `get("MoveType")` (`ISMoveableSpriteProps.lua:92`, `:143`).
  - Street lamps (`lighting_outdoor_01_0`, `_4`, `_16`, `_17`, `_52`, `_55`), the legs of pylons and radio towers, pole
    signs and sports poles carry `PhysicsShape = Tree`, `StopCar`, `HitByCar`, `CanAttachAnimal` and are not solid; stop
    signs, street name signs and parking meters (`street_decoration_01`) `StopCar` with their names; road signs
    (`street_roadsigns_01`) `CanAttachAnimal`, solid. Damaged fences stop cars too, on an edge (`HoppableN`,
    `WallNTrans`); a barber's pole is a `WallObject`.
  - Wild bushes (`f_bushes_1_0` .. `_7`, `_16` .. `_23`) have no name, only `vegitation` and `canBeCut`; hedges are
    `CustomName Hedge` (`GroupName Low`, `Tall`, `... Corner`), berry bushes `Bush`, ornamental ones `Ornamental Bush`.
    `vegitation` alone is on grass, plants and trees too.
  - Trash on the ground is `CustomName Trash` (`trash_01`, `d_trash_1`, `MoveType FloorRug`); bins and dumpsters
    (`trashcontainers_01`) have `IsTrashCan`. `damaged_objects_01` (what a car knocked down) is `StopCar`, named
    "CustomName".
  - Boulders (`boulders_16` ..) are `CustomName Boulder`, `GroupName Large[n]` (2 x 2) or `Medium[n]` (2 x 1), solidtrans,
    with `SpriteGridPos`; `boulders_0` .. `_7` unnamed low solid stones; `LargeStone` and `Stone2` small and not solid.
    Build 42's `crafting_ore` has `FlintBoulder` and `LimestoneBoulder`. A multi-tile sprite's place and size:
    `sprite:getSpriteGrid()`, `grid:getSpriteGridPosX(sprite)`, `getSpriteGridPosY(sprite)`, `getWidth()`,
    `getHeight()` `[install]` (`ISMoveableSpriteProps.lua:1099`).
  - Gravestones (`location_community_cemetary_01`) are `Grave`, `Gravestone`, `Angelic Gravestone`, `StopCar`.

## 7. Echolocation (Phases 5–12)

Everything below was checked against the installed 42.21 files (`[install]`, with a `file:line` example)
unless tagged otherwise.

**Timing and chance**
- `getTimestampMs()`, 79 uses (`server/ISObjectClickHandler.lua:352`).
- `ZombRandFloat(min, max)`, 70 uses (`server/Foraging/forageServer.lua:98`). `math.random` has no vanilla
  use, so the mod avoids it.

**Entities**
- `instanceof(obj, "IsoZombie")` and `obj:isDead()`: 854 and 54 uses.
- `getCell():getObjectListForLua()` enumerates the cell's moving objects: this is how vanilla loops over
  zombies and animals (`client/DebugUIs/DebugContextMenu.lua:601,616`). The 38 `:getObjectList()` hits in
  vanilla are cursor methods (`ISPaperCursor` and others), **not** the cell's. The cell getter has no Lua use and
  is not used. `getZombieList()` has 0 uses.
- `square:getMovingObjects()`, 33 uses (`server/FireFighting/ISExtinguishCursor.lua:223`).
- `character:isAttacking()` (`shared/Items/OnBreak.lua:62`); `IsoZombie` has its own `isAttacking()`
  `[bytecode]`. `zombie:getTarget()` and `isMoving()` have **0** Lua uses, so zombie movement is derived from
  positions between polls.

**Square geometry**
- `square:isBlockedTo(sq)` (`shared/Foraging/ISForageAction.lua:7`). The 42.20 JavaDocs summary does not list
  it, but vanilla 42.21 calls it 9 times.
- `isWallTo(sq)`, `isWindowTo(sq)` (`server/BuildingObjects/ISPlace3DItemCursor.lua:86`), `isHoppableTo(sq)`
  (`server/Traps/STrapGlobalObject.lua:568`), `isDoorTo(sq)` (`client/Foraging/ISZoneDisplay.lua:403`).
- **`isWallTo` is also true for low fences.** Vanilla filters them itself: `isWallTo(gs) and not isHoppableTo(gs)`
  (`client/ISUI/ISButtonPrompt.lua:1080`). It may be true for doors too
  (`server/ISObjectClickHandler.lua:135`: `isWallTo and not isDoorTo`). The scanner therefore checks door,
  window and fence **before** wall.
- Edge flags live on the owner square: `has("WallN")` / `has("WallW")`, `has("DoorWallN")` /
  `has("DoorWallW")` (`shared/Util/AdjacentFreeTileFinder.lua:9`), and `has("WindowN")`. `has(IsoFlagType.collideN)`
  also exists.
- `isSolid()` and `isSolidTrans()` (`server/BuildRecipeCode/buildRecipeCode.lua:205`), `HasTree()`
  (`server/Foraging/forageServer.lua:276`), `getVehicleContainer()` (`client/DebugUIs/AdminContextMenu.lua:62`).
- `getDoorTo` and `getWindowTo` have 0 Lua uses and are not used.

**Drawing**
- `SpriteRenderer.renderline(Texture, int x1, int y1, int x2, int y2, float r, float g, float b, float a[, float thickness])`
  `[javadoc]`: one overload per argument count, so Kahlua cannot pick the wrong one. It is called with a
  `nil` texture, as `ISUIElement:drawLine2` passes `nil` to `DrawTexture`.
- **Fallbacks.** `renderline` and `renderRect` have no live vanilla Lua caller. If either throws,
  `EchoRenderer` and `Darkness` switch to `renderPoly(x1..y4, r, g, b, a)` quads and log a WARN. When
  that fails too, they log an ERROR and switch themselves off.
- `getTextManager():DrawString(UIFont.Small, x, y, text, r, g, b, a)`
  (`client/erosion/debug/DebugDemoTime.lua:183`).

**Input and options**
- `PZAPI.ModOptions:create(id, name)` (`client/PZAPI/ModOptions.lua:247`).
- `options:addKeyBind(id, name, key, tooltip)` (`:182`) returns an option with `getValue()`. Values are saved
  to `~/Zomboid/Lua/ModOptions.ini`, a line per option: `keybind|TotalBlindness|echoKey|44`. Saving writes **every**
  option, changed or not. `load()` puts lines whose mod or option it does not know into `ModOptions.OtherOptions`, and
  `save()` writes them back, but without line ends: they come out as one line, which the next `load()` cannot read.
  So a renamed option's old line is there to read after `load()`, and the mod takes it out (`PlayerOptions.lua`:
  `echoClick` up to 0.9.0 → `echoKey`). `[install]`, checked by running the game's own file (2026-12-23)
- Vanilla default bindings (`shared/keyBinding.lua`) use **every** letter, plus digits 1–8, `]`, `-`, `=` and `` ` ``.
  The mod uses Z for the click, and 9 / 0 / ; / ' / , / . for debug calibration.
- **K is "Display FPS"** `[install]` 42.23 (an earlier note here called K free: the binding is written as a number,
  `bind.key = 37`, not `Keyboard.KEY_K`). `IngameState` shows and hides `FPSGraph` with it, in debug mode or not
  `[bytecode]`, and `client/ISUI/FPS.lua` listens too. The mod's click was K up to 0.9.0, so each click switched the
  counter.
- **Z is "Switch Seat"** (`VehicleSwitchSeat`) `[install]`. `ISVehicleMenu.onKeyStartPressed` calls
  `ISVehicleMenu.onShowSeatUI` (looked up in the table) for a player in a vehicle **or on foot near one**:
  `getUseableVehicle()`, else `getNearVehicle()`, within 4 tiles of its middle and facing it `[bytecode]`. The menu on
  V opens the same window, on foot as "Enter Vehicle". No other use of Z in the game's Lua outside debug
  tools and the map's symbols.
- **An open window can take a key** `[bytecode]` (`GameKeyboard.update`, `UIManager.onKeyPress` / `onKeyRelease`): a
  visible element with `setWantKeyEvents(true)` gets the press and the release first, and what it consumes sends no
  `OnKeyStartPressed` / `OnKeyPressed`. The seat window consumes everything but the horn and closes itself on the press
  of its key, so the release of that same press does reach `OnKeyPressed`. The mod therefore clicks on a release only
  after its own `OnKeyStartPressed` (`EcholocationController`), and `SeatKey` settles who gets Z: the game in a vehicle,
  the click on foot.
- **Mouse buttons from 2 up** (middle, side) reach a mod as keys `[bytecode]` (`UIManager.updateMouseButtons`): on the
  press, `OnKeyStartPressed` and `OnKeyPressed` with code 10000 + the button. The key dialog takes them too
  (`ISSetKeybindDialog:onMouseButtonDown`, `Mouse.BTN_OFFSET`) `[install]`, and `isKeyDown(10000 + n)` works. So the
  click can be bound to one in the mod's options. **Not tried in the game yet** (2026-12-23).
- **Pressing the gamepad's sticks**: the right one is sprint, the left one crouch (held, a wheel with crouch, sit and
  auto-walk: `client/ISUI/ISJoystickButtonRadialMenu.lua` `[install]`), so neither is free for the click. From the
  code only, **not tried in the game yet** (2026-12-23).

**Sound**
- Script format (`scripts/generated/sounds/zombies/sounds_zombie_voice_tutorial.txt`):
  `sound Name { category = X, clip { file = media/sound/name.wav, distanceMax = N, } }`.
- Vanilla `media/sound` holds 401 WAV and 211 OGG files. Most WAVs are mono, 16-bit, 44.1 kHz; the mod's
  click uses the same format.
- `player:getEmitter():playSound(name)` plays it (40 vanilla uses). `addSound(...)` makes the zombie noise.

## 8. Spec v2 systems (verified 2026-09-29)

- **Custom perks**: `media/perks.txt` is loaded before scripts and Lua. Its format is `VERSION = 1,` then
  `perk Name { parent = <Category>, translation = <Key>, passive = false, xp1 = …, xp10 = …, }`
  ([PZwiki Scripts](https://pzwiki.net/wiki/Scripts), updated 2026-09-24; Build 41.51 notes). Lua gets
  `Perks.Name`. `CustomPerks` exists in the 42.20 JavaDocs. The perk name is the translation key
  `IGUI_perks_<Key>` in `IG_UI.json` `[install]`, where vanilla has 84 such keys; the category "Survivalist" is
  shown as "Survival". XP: `player:getXp():AddXP(perk, n)`, level: `player:getPerkLevel(perk)` `[install]`.
- **Sandbox options**: `media/sandbox-options.txt`, `VERSION = 1,` then
  `option Mod.Name { type = double|integer|boolean|string|enum, default, min, max, page, translation }`.
  Lua reads `SandboxVars.Mod.Name`. Translations go in `Translate/EN/Sandbox.json`: `Sandbox_<Page>`,
  `Sandbox_<Mod>_<Name>`, and `…_tooltip` ([PZwiki Sandbox options](https://pzwiki.net/wiki/Sandbox_options),
  42.19 page).
- **ModOptions widgets** `[install]` (`client/PZAPI/ModOptions.lua`):
  - `addTickBox(id, name, value, tooltip)`;
  - `addSlider(id, name, min, max, step, value, tooltip)`;
  - `addComboBox(id, name, tooltip)` + `option:addItem(translationKey, isSelected)`, whose `getValue()`
    returns the 1-based index.
- **Maps** `[install]`:
  - `ISWorldMap.IsAllowed()` (`client/ISUI/Maps/ISWorldMap.lua:1491`, reads `SandboxVars.Map.AllowWorldMap`)
    and `ISMiniMap.IsAllowed()` (`ISMiniMap.lua:684`) gate the map key, the buttons (`ISEquippedItem.lua:851,862`)
    and the minimap.
  - Paper maps open through `ISInventoryPaneContextMenu.onCheckMap(map, playerIndex)` (`:2661`).
- **Medical skill**: `Perks.Doctor`, shown as "First Aid" (22 vanilla uses). This is the "Medicine" of spec §54.
- **Loot and world state** `[install]`: `Events.OnFillContainer`, `OnDistributionMerge` and
  `OnPostDistributionMerge`; global data via `ModData.getOrCreate(name)` + `ModData.transmit(name)`
  (`server/Foraging/forageServer.lua:26,49`); player data via `getModData()` (442 uses).
- **Screen shader** `[install]`: `media/shaders/screen.frag` receives `SearchMode` (blur, radius, offsets),
  `ParamInfo` (zoom, tile width, gradient px, desaturation) and `VarInfo` (enabled, darkness). Lua sets
  them per player through `getSearchMode()`: `setOverride`, `setEnabled`, and the parameter objects'
  `setExterior`/`setInterior`/`getMin`/`getMax` (debug panel `ISSearchMode.lua`). Workshop shader mods ship
  replacements in `42/media/shaders` (ShadowZ, ShaderZ_WaterZ).
- **What the shader receives** `[bytecode]` (`WeatherShader.startMainThread`, `SearchMode$PlayerSearchMode`):
  - `SearchMode` = (blur, radius, offscreen left, offscreen top); `ParamInfo` = (zoom, tile width 64 or 32,
    **gradient × tile width / 2**, desaturation); `VarInfo` = (enabled or fading, darkness).
  - Each value is the parameter's exterior or interior value, by whether the player is outdoors. `setExterior` and
    `setInterior` store it as given, with no clamping.
  - Fading scales the values (`SearchModeFloat.update(alpha)` = alpha × target), but it runs in
    `PlayerSearchMode.update`, which **returns at once while override is on**. So under override the shader gets
    exactly what Lua set, with no fade in or out. A fade runs only after override is released.
  - Ranges (`getMin`..`getMax`): radius 0..50 tiles, gradient 0..20, blur, desaturation and darkness 0..1.
    `setEnabled(true)` starts a fade-in flag, which override leaves untouched; the shader's "enabled" is
    `enabled or fading in or fading out`.
- **Doors, windows, barricades** `[bytecode]`: `IsoDoor`, `IsoWindow` and `IsoThumpable` have `getNorth()` (on the
  north side of their square, else the west) and `IsOpen()`; `isWindow()` is on `IsoObject`. `IsoBarricade` has no
  side of its own: `getBarricadedObject()` is the door or window it covers, and `getNumPlanks()`, `isMetal()`,
  `isMetalBar()` tell what it is made of.
- **Tile properties** `[bytecode]` (`PropertyContainer`, 42.21): `sprite:getProperties()` reads a property with
  `get(name)`, nil when the tile lacks it, and tests one with `has(name)`. There is **no `Val`** (no vanilla use;
  vanilla reads e.g. `props:get("Facing")`, `shared/Moveables/ISMoveableSpriteProps.lua:132`). Furniture is named
  by `CustomName` (Chair, Table, Desk, Counter, Couch, Bed, Shelves…), `GroupName` and `container`; `Facing` is
  N, S, E or W (`media/newtiledefinitions.tiles.txt`). `[install]`
- **Tile redraw**: `IsoSprite:RenderGhostTileColor(x, y, z, r, g, b, a)` `[install]` has 40 uses, in build
  cursors. Calling it from `OnPreUIDraw` is unverified.
- **Character alpha per player** `[bytecode]`: `IsoObject:setAlpha(playerIndex, a)` and
  `setTargetAlpha(playerIndex, a)` exist as `(IF)V`.
  - The engine sets every character's alpha for each local player from line of sight **during that player's
    update** (`IsoPlayer.updateLOS`, which runs after `OnPlayerUpdate`). The character then eases towards it
    (`IsoGameCharacter.updateInternal` → `updateAlpha`).
  - `IsoGameCharacter.render` returns at once when the character's alpha is 0, so it is not drawn and neither
    is its shadow (`renderShadow`).
  - So alpha set in `OnPlayerUpdate` is overwritten in the same frame. Alpha set in `OnTick`, after the world
    update and before rendering, holds for that frame. When a mod stops setting it, line of sight restores it
    on the next update, so there is nothing to undo.
  - `IsoZombie.render` resets alpha to 1 only when the camera character is not the local player (spectating).
- **UI character models** `[bytecode]` (`UI3DModel`, `AnimatedModel`):
  - The default animation set is `player-avatar`.
  - `setCharacter` handles an `IsoAnimal` through its `AnimalVisual`, but the animation set must be set
    separately. Vanilla calls `setAnimSetName(animal:GetAnimSetName())` before `setCharacter(animal)`
    (`client/ISUI/Animal/ISAnimalUI.lua:375-376`, `ISVehicleAnimalUI.lua:327-328`). `[install]`
  - With `setAnimate(false)` the model still updates its animator once and poses at a fixed frame
    (`trackTime`) of its current animation state, so a frozen model shows that pose, not a bind pose.
- **Characters on a square**: `instanceof(obj, "IsoAnimal")` (`server/BuildingObjects/ISAnimalPickMateCursor.lua:14`)
  `[install]`. `IsoAnimal` extends `IsoPlayer` `[bytecode]`, so a check for `IsoPlayer` matches animals too.
- **Saving Lua tables** `[bytecode]` (`se/krka/kahlua/j2se/KahluaTableImpl.save` / `load`): a table in modData
  is written with a type byte per key and per value (0 string, 1 number as a double, 2 nested table,
  3 boolean) and read back with `rawset`. Numeric keys stay numbers after a save and load. Other value types
  are skipped (`canSave`).
- **The remainder operator** `[bytecode]` (`se/krka/kahlua/vm/KahluaThread.primitiveMath`, `MOD`): `a % b` is Java's
  remainder, `a - (int)(a / b) * b`, rounded towards zero, so it is negative for a negative `a` (`-1 % 8` is `-1`; in
  Lua 5.1, which runs the tests, it is `7`). It once made every facing north of east find no figure frame. The mod
  wraps such values with `FigureSprites.wrap(a, n)` (`a - math.floor(a / n) * n`), and `tools/validate.py` rejects a
  `%` whose left side may go negative (a call's result, or a group with a minus).
- **What Kahlua has of Lua 5.1's library** `[bytecode]` (`se/krka/kahlua/stdlib/BaseLib`, `TableLib`, `StringLib`,
  `se/krka/kahlua/j2se/MathLib`, plus the game's own `Contents/Java/stdlib.lua`): globals `pcall print select type
  tostring tonumber getmetatable setmetatable error unpack setfenv getfenv rawequal rawset rawget collectgarbage`,
  `assert ipairs pairs`; `table.concat insert remove newarray pairs isempty wipe ipairs sort`; `string.sub char byte
  lower upper reverse format find match gsub trim split sort contains len rep gmatch`; `math.pi huge abs acos asin
  atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log log10 modf pow rad sin sinh sqrt tan tanh max min`.
  **No `next`**, `xpcall`, `load`, `dofile`, `math.random`, `table.unpack`, `string.dump`. `MemoryMap` called
  `next(t) == nil` to drop emptied tables: the first remembered object a pulse contradicted threw "Object tried to
  call nil in weaken" and switched spatial memory off for the session (console.txt 2026-10-25, 10-29, 11-01). The mod
  now walks the table with `pairs`; `tools/validate.py` rejects a call to a missing global or library member, and
  `tests/lua/run.lua` removes those globals from the tests' Lua 5.1 so such a call fails there too.
- **Squares for memory** `[install]`: `square:HasStairs()` (`server/RainBarrel/BuildingObjects/RainCollectorBarrel.lua:66`),
  `square:getFloor()` (86 uses), a sprite's `getName()` with street tiles named `blends_street_01_*`
  (`server/BuildingObjects/ISShovelGroundCursor.lua:109`), and `square:getZone():getType()`
  (`server/Map/MapObjects/MOTrap.lua:93`); roads are the map's `Nav` zone type (`shared/Foraging/forageZones.lua:41`).
- **Frame order** `[bytecode]` (`IngameState.renderInternal`): the world is drawn into an offscreen buffer
  (`renderframe`; `OnPostRender` at its end), `Core.RenderOffScreenBuffer` draws it to the screen through the screen
  shader, then a text pass (`renderframetext`: `TextDrawObject.RenderBatch` for name tags and overhead text,
  `ChatElement.RenderBatch` for chat bubbles), then the UI (`renderframeui`, where `OnPreUIDraw` belongs).
  So text above characters is drawn after the screen shader and before the UI.
- **The text pass** `[bytecode]` (`IngameState.renderFrameTextInternal(playerIndex)`, after
  `Core.StartFrameText(playerIndex)`, which sets that player's screen size, zoom 1): first every UI element that is
  visible and follows the game world (`isFollowGameWorld`, `getRenderThisPlayerOnly()` -1 or this player; the
  progress bars are skipped there), then `UIManager.getProgressBar(playerIndex)` if visible, `WorldMarkers`,
  `IsoMarkers`, then the batched text (`TextDrawObject.RenderBatch`, `ChatElement.RenderBatch`). `UIManager.render`
  skips the elements that follow the game world. The pass has no `visibleAllUi` check, and `UIElement.render` none
  either: it calls the Lua table's `prerender` and `render` in pcall. Vanilla foraging draws its layer that way
  (`ISSearchManager`: `ISPanel:new(0, 0, 0, 0)`, `setFollowGameWorld(true)`, `setRenderThisPlayerOnly(player)`,
  coordinates less `getPlayerScreenLeft/Top`: client/Foraging/ISSearchManager.lua:102,1237). `WorldLayer` draws
  there for player 0 alone (whole-screen coordinates then).
- **The progress bar** `[bytecode]` (`ActionProgressBar`, one per player, `UIManager.getProgressBar(i)`): its
  `update(i)` runs at the start of the player's world frame and sets it visible while the value is between 0 and 1,
  hidden while `visibleAllUi` is off; `updateScreenPos` puts it at `(XToScreen - camera offset - offsetX) / zoom -
  width / 2` and `(YToScreen - camera offset - offsetY - 128) / zoom - height` (less the user name's height in
  multiplayer), through `setX`/`setY`, every frame. A `setY` between that and its render (an element in the text
  pass) moves it for that frame. `UIManager` static calls work from Lua (`UIManager.getUI()`,
  `UIManager.getSpeedControls()`: client/Foraging/ISSearchManager.lua:820,1116).
- **Hiding the interface** `[install]` (`ISUIHandler.setVisibleAllUI(false)`, client/ISUI/ISUIHandler.lua:5): calls
  `setVisible(false)` on every visible element in `UIManager.getUI()` and remembers them by `toString()`; showing it
  again shows those that are still hidden. A character's name is
  drawn when its square is visible to the viewing player (`IsoGameCharacter.canSeePlayer` →
  `IsoGridSquare.getCanSee(playerIndex)`, lighting code in Java) and the server shows names; Lua cannot
  change that per viewer.
- **Multiplayer authority** `[bytecode]`:
  - `addSound(...)` on a client sends the world sound to the server (`WorldSoundManager.addSound` →
    `GameClient.sendWorldSound`), so zombies on the server hear a client's click.
  - XP: the global `addXp(player, perk, amount)` adds it in single player, sends it from a server
    (`GameServer.addXp`) and does nothing on a client; `getXp():AddXP` on a client changes only the client's
    copy. A client asks the server with `sendClientCommand(player, module, command, args)`, handled by
    `Events.OnClientCommand(module, command, player, args)` (`server/ClientCommands.lua:1296`) `[install]`.
  - A player's modData reaches the server with `player:transmitModData()` (an `ObjectModData` packet;
    vanilla `client/Entity/ISUI/Controls/ISWidgetTitleHeader.lua:519`) `[install]`.
- **Skill books and reading** `[install]`: 120 skill books in `scripts/generated/items/literature.txt`
  (`SkillTrained`, `LvlSkillTrained`, `NumLevelsTrained`, `NumberOfPages`); names in `Translate/EN/ItemName.json`
  as `"Base.BookCarpentry1"`. `ISReadABook` (`shared/TimedActions/ISReadABook.lua`) checks `tooDarkToRead()` in
  `isValid` (`:6`), grants the XP multiplier as pages are read (`checkMultiplier`, `addXpMultiplier`), and the
  inventory menu greys "Read" out in the dark (`ISInventoryPaneContextMenu.doLiteratureMenu`, `:1030`).
  `SkillBook[skill].perk` maps a book's skill to its perk (`server/XpSystem/XPSystem_SkillBook.lua`).
- **Reading progress and multipliers** `[bytecode]`: `IsoGameCharacter` has `getAlreadyReadPages(fullType)`,
  `setAlreadyReadPages(fullType, pages)`, `isReading()`, `isPlayerMoving()`, `isAsleep()`, `isSitOnGround()` and
  `isSittingOnFurniture()`. The global `addXpMultiplier(player, perk, multiplier, minLevel, maxLevel)` applies it
  directly in single player and, on a server, sends it to that player (`GameServer.addXpMultiplier`); vanilla
  counts pages only where `not isClient()` (`ISReadABook.lua:28`). `getOnlinePlayers()` lists players on a
  server (`server/Foraging/forageServer.lua:463`) `[install]`.
- **Reading on a multiplayer server** `[install]`: the server does not run `ISReadABook:update` (it uses the
  client-only `self.action`); it counts pages in `ISReadABook:animEvent("ReadAPage")` under `isServer()`,
  emulated by `ISReadABook:serverStart` → `emulateAnimEvent(netAction, interval, "ReadAPage")`
  (`shared/TimedActions/ISReadABook.lua:390-440`), and `complete()` sets the book to fully read.
- **Using up tools** `[install]`: vanilla `ISStitch:complete` calls `item:UseAndSync()` (`:101`); `AlcoholWipes` is
  a drainable pack with `UseDelta = 0.2` (`scripts/generated/items/drainable.txt`), so one use is one wipe.
  Treating someone else animates as `setActionAnim("Loot")` + `LootPosition = "Mid"` (`ISStitch.lua:54-56`).
- **Buildings** `[install]`: `square:getBuilding():getDef():getKeyId()` identifies a building
  (`server/ClientCommands.lua:676-678`).
- **Loot lists** `[install]`: flat `{ "BookCarpentry1", 10, … }` arrays under `ProceduralDistributions.list.<name>.items`
  (`server/Items/ProceduralDistributions.lua:5958`) and the room tables; `Events.OnPreDistributionMerge` runs before
  the merge (`server/Items/SuburbsDistributions.lua:208`).
- **Recorded media** (VHS, CDs):
  - Entries are `RecMedia[id] = { itemDisplayName, title, author, extra, spawning, category, lines = { { text,
    r, g, b, codes } } }`, registered on `Events.OnInitRecordedMedia` (`shared/RecordedMedia/ISRecordedMedia.lua`).
    A retail CD is one item, `Base.Disc_Retail` (`MediaCategory = CDs`). `[install]`
  - A new retail CD gets a random entry: 60 % from spawning 0, 30 % from 1, 10 % from 2
    (`RecordedMedia.getRandomFromCategory`). Vanilla has 36 CDs at 0, 33 at 1 and none at 2. `[bytecode]`
  - A world saves its ordered list of media ids (`recorded_media.bin`); an id already in it keeps its index and
    a new one is appended (`RecordedMedia.register`, `load`), so new media never change discs in a save.
    `[bytecode]`
  - Playing a line raises `Events.OnDeviceText(guid, codes, x, y, z, line)`. `ISRadioInteractions` applies the
    codes to every local player within 5 tiles on the same floor, both indoors or both outdoors, awake, once
    per line (`isKnownMediaLine`): `CRP+1` is 50 XP of Carpentry (`doSkill`), none at or above the sandbox
    `LevelForMediaXPCutoff`, with a per-code cooldown. `[install]` (`shared/RadioCom/ISRadioInteractions.lua`)
- **Changing traits at runtime** `[install]`: `player:getCharacterTraits():add(trait)` / `:remove(trait)`
  (`server/XpSystem/XpUpdate.lua:203-216`), `CharacterTrait.SHORT_SIGHTED`
  (`shared/Definitions/TraitClothingSelectionDefinitions.lua:101`). Sync to the client with
  `sendSyncPlayerFields(player, flags)`, flags PF_Recipes 1, PF_Traits 2, PF_AlreadyReadBook 4
  (`shared/TimedActions/ISReadABook.lua:372`).
- **Timed actions in B42 multiplayer** `[install]`: results go into `complete()`, which runs in single player
  and on the server (`ISTakePillAction.lua`); `perform()` is the client's. An action is a global class made
  with `ISBaseTimedAction:derive("Name")`; the Java side rebuilds it by name (`LuaTimedActionNew`) `[bytecode]`.
  A consumed item: `inventory:Remove(item)` and, on a server, `sendRemoveItemFromContainer(inventory, item)`
  (`ISComfreyCataplasm.lua:74-76`).
- **First loot of a container** `[install]`: `Events.OnFillContainer(roomName, containerType, container)`
  (`server/Items/LootLog.lua:34`), once per container, where loot is generated. World data that must never
  repeat lives in `ModData.getOrCreate(name)` (vanilla `UniqueVehiclesSpawned`,
  `server/Vehicles/ProfessionVehicles.lua:18`). Loot room names: `laboratory`, `armystorage`, `militarycrate`,
  `medicalstorage`, `pharmacystorage` (`server/Items/Distributions.lua`).
- **Actions on another player** `[install]`: vanilla `ISStitch` / `ISApplyBandage` keep `self.otherPlayer`,
  face it (`faceThisObject`, `shouldBeTurning` in `waitToStart`), animate with `CharacterActionAnims.Bandage` and
  `BandageType` ("Head", "UpperBody", …) and apply the result to the other player in `complete()`.
  `ISHealthPanel.DidPatientMove` is client-only (`client/XpSystem/ISUI/ISHealthPanel.lua:887`).
- **World context menu** `[install]`: `Events.OnFillWorldObjectContextMenu(playerIndex, context, worldobjects, test)`
  (`client/ISUI/ISBBQMenu.lua:7`); `ISWorldObjectContextMenu.addToolTip()`, `luautils.walkAdj(player, square)`
  (`server/Traps/ISUI/ISTrapMenu.lua:93`); tooltip lines join with `" <LINE> "`. Room names:
  `square:getRoom():getRoomDef():getName()` (`server/Farming/SFarmingSystem.lua:164`); hospital rooms are
  `hospitalroom`, `medical`, `medicaloffice` (`server/Items/Distributions.lua`).
- **Inventory context menu** `[install]`: `Events.OnFillInventoryObjectContextMenu(playerIndex, context, items)`
  (`client/ISUI/ISInventoryPaneContextMenu.lua:935`); `ISInventoryPane.getActualItems(items)` flattens stacks.
- **Closing maps** `[install]`:
  - The world map is `ISWorldMap_instance`, closed with `:close()` (`ISWorldMap.lua:1157`). Vanilla's
    `HideWorldMap` and `ToggleWorldMap` check `IsAllowed()` first (`:1575,1582`), so a map that was open when
    the gate turned false cannot be closed by the key.
  - The minimap is `getPlayerMiniMap(playerNum)` (`ISUI/PlayerData/ISPlayerData.lua:133`). It is hidden with
    `removeFromUIManager()` when `isReallyVisible()` (`ISMiniMap.ToggleMiniMap`, `ISMiniMap.lua:748`).

- **A fall on the run** `[game run, filmed]`: from `setBumpFall(true)` it is 1.1 s to the face on the ground when running and
  1.0 s when sprinting; `isOnFloor()` turns true only about a second later, when the character begins to get up.
- **Saves of an older world version** `[game run]`: loading one (249 in 42.23, which writes 253) first asks in
  `MainScreen.instance.checkSavefileModal`.
- **Sound to a file** `[game run]`: FMOD changes its output while the game runs (`System_SetOutput`: 2 none, 3 a WAV file);
  the mix has six channels at 32 kHz.

## 9. Prior art (all Build 41, implementation not inspected)

- [Murdock Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=2908975227): echolocation from sounds.
- [Immersive Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=3121062639): yelling or whispering briefly lights the world.
- [Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=546189296): its page reports that B42
  darkness broke its "see around yourself" approach.
