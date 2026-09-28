# Game API (Build 42)

Project Zomboid APIs this mod relies on or may rely on, with the evidence for each. Research date:
2026-09-28. Analysis and decisions are in [technical-research.md](technical-research.md).

## Target version

- Owner's co-op server: **42.20.2**. The PZwiki banner says the current stable build is **42.21.0**.
- The vanilla Lua mirror used for verification is at **42.20.2** (latest commit 2026-08-11).
- Target decision is pending (see technical-research.md). APIs below are 42.20.x unless noted.

## Evidence legend

| Tag | Meaning |
|---|---|
| `[vanilla]` | Seen in vanilla B42.20.2 Lua ([mirror](https://github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua)), with `file:line`. Strongest evidence available without the game. |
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
    preview.png                       <- 256x256, 8-bit colour
```

- Load order: `common/`, then the version folder closest to the game version. Folder names resolve to
  `major.minor`: `42` means 42.0, and `42.1.5` is treated as 42.1. At least one of the two must exist. `[wiki]`
- Keep one copy only. Copies in `Zomboid/mods/`, `Zomboid/Workshop/` or a Workshop subscription with the
  same mod id clash silently. `[wiki]`
- Folder and file names are case-sensitive on Linux and macOS: `common`, not `Common`. `[wiki]`
- `mod.info` fields seen: `name`, `id`, `description`, `poster`, `versionMin` (e.g. `versionMin=42.14`).
  Which fields are required is `[unverified]`.
- Cache folder contents: `Zomboid/console.txt`, `Zomboid/logs/`, `Zomboid/mods/`, `Zomboid/Workshop/`,
  `Zomboid/Lua/`. On Windows this is `C:\Users\<you>\Zomboid\`. `[wiki]`
- Debug mode: `-debug` Steam launch option. The main menu then has "Reset Lua", and F11 opens single-file
  reload. `[unverified]` (third-party B42.19 article)
- `loadstring` was removed in 42.20.4 and added back in 42.21.0. Do not use it. `[wiki]`
- Since 42.20.2, a literal `%` in display text must be written `%%`. `[unverified]` (projectzomboid.wiki)

## 2. Traits

The B42 trait system replaced the B41 `TraitFactory.addTrait` API; the change landed around 42.13.

**Registration** `[wiki]` ([Creating a trait mod](https://pzwiki.net/wiki/Creating_a_trait_mod)):

```lua
-- media/registries.lua  (note: under media/, not media/lua/)
TotalBlindnessRegistries = {}
TotalBlindnessRegistries.traits = {
    TotalBlindness = CharacterTrait.register("totalblindness:totalblindness"),
}
```

**Definition script** `[wiki]`:

```
module TotalBlindness {
    character_trait_definition totalblindness:totalblindness {
        CharacterTrait = totalblindness:totalblindness,
        UIName = UI_trait_totalblindness:totalblindness,
        UIDescription = UI_trait_totalblindness:totalblindness_Desc,
        Cost = -12,
        IsProfessionTrait = false,
        DisabledInMultiplayer = false,
        MutuallyExclusiveTraits = base:deaf;base:...,
    }
}
```

- **Negative trait means a negative `Cost`.** `[vanilla]` Character creation lists traits with
  `getCost() < 0` as negative (`client/OptionScreens/CharacterCreationProfession.lua:912`) and those with
  `getCost() > 0` as positive (`:901`).
- The script file lives in `media/scripts/` (standard location). The exact file name is free. `[unverified]` for B42
- Other fields: `GrantedRecipes`, `GrantedTraits`, `XPBoosts` (list separator `;`). `[wiki]`
- Vanilla ids use the `base:` namespace, e.g. `base:deaf`, `base:clumsy`. `[wiki]` The ids for Short Sighted and
  Eagle Eyed are `[unverified]`.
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

**Balance reference** (UI "points gained", 42.20.4) `[unverified]` ([pzfans](https://pzfans.com/traits/)):
Deaf +12 (the largest vanilla negative), Illiterate / Puny / Unfit +10, Thin-skinned +8, Hard of Hearing +4, Short Sighted +2.

**Translation** `[wiki]` ([Translation](https://pzwiki.net/wiki/Translation)): since 42.15 the files are JSON with
no language code in the file name, e.g. `media/lua/shared/Translate/EN/UI.json`:

```json
{ "UI_trait_totalblindness:totalblindness": "Total Blindness",
  "UI_trait_totalblindness:totalblindness_Desc": "..." }
```

The `Mod` translation type (`Mod.json`) localizes the `mod.info` fields `name` and `description`.

## 3. Input and key bindings

- `PZAPI.ModOptions:create(modOptionsID, name)` (`client/PZAPI/ModOptions.lua:247`) `[vanilla]`
- `options:addKeyBind(id, name, key, tooltip)` (`client/PZAPI/ModOptions.lua:182`). The default `key` is a
  `Keyboard.KEY_*` constant. `[vanilla]`
- Read the bound key with `option:getValue()`. `[wiki]` ([ModOptions](https://pzwiki.net/wiki/ModOptions))
- Events: `Events.OnKeyPressed`, `Events.OnKeyStartPressed` and `Events.OnKeyKeepPressed` all have vanilla
  users, e.g. `client/Chat/ISChat.lua:1178`. `[vanilla]` The handler argument is the key code. `[B41]`
- 42.21.0 adds a `KeybindId` registry and `isKeyPressed` variants that take it. `[wiki]` Relevant only if we target 42.21.
- Controller: not researched yet.

## 4. Lifecycle events

| Event | Args | Evidence |
|---|---|---|
| `OnGameBoot` | none | `[wiki]` |
| `OnNewGame` | `player`. Fires for every new character, not only new worlds | `[wiki]` |
| `OnCreatePlayer` | `playerIndex` first (e.g. `ISPlayerData.lua:158`, `createPlayerData(id)`) | `[vanilla]` |
| `OnPlayerUpdate` | `player` | `[vanilla]` usage (`Tutorial/Steps.lua:1919`); args `[B41]` |
| `OnTick`, `OnRenderTick` | not confirmed | `[unverified]` |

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
- Custom sound definition in a script `[B41]`, not yet confirmed for B42:
  `sound TB_Click { category = Player, clip { file = media/sound/tb_click.ogg, distanceMax = 10, } }`.
  `distanceMax` is how far players hear it, not how far zombies hear it.

**Observing sounds** `[stub]`:

- `Events.OnWorldSound(x, y, z, radius, volume, source)` fires for WorldSoundManager noises, i.e. everything
  created through `addSound`. It has **no vanilla Lua users**. Whether it fires on the client or the server, and
  in SP, is `[unverified]`. This is a critical in-game test.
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
- Risk: vanilla foraging drives the same system, so our override may fight it when the player toggles search mode.

**Other options** (weaker):

- `ClimateManager`: `getClimateManager()` is used widely `[vanilla]`. `setNightStrength`, `setAmbient` and
  `setDayLightStrength` exist `[javadoc]`. Full black is `[unverified]`. It is global, not per-player.
- Full-screen UI overlay: `ISUIElement:drawRect(x, y, w, h, a, r, g, b)` `[vanilla]`. It draws after the
  world, so it also covers the player sprite. It could be used with a hole around the player.
- Per-object alpha: `IsoObject:setAlpha(playerIndex, a)`, `setTargetAlpha(playerIndex, a)` `[javadoc]`. It would
  need a per-tile sweep and would fight the engine's own fading.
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
- `getRenderer()` returns a SpriteRenderer `[vanilla]`. Its methods, per `[javadoc]`:
  - `renderline(tex, x1, y1, x2, y2, r, g, b, a[, thickness])`
  - `renderlinef(...)`
  - `renderPoly(x1..y4, r, g, b, a)`
  - `renderRect(x, y, w, h, r, g, b, a)`
- The only vanilla `renderPoly` call is in a WIP file whose event hook is commented out
  (`server/ISBuildingBlueprintManager.lua:1,52`). It proves nothing about runtime use. Treat as `[unverified]`.
- Plan: a dashed line is many short segments, one draw call per dash. Cap the dash count per frame.

### World → screen projection `[vanilla]`

```lua
isoToScreenX(playerIndex, x, y, z)   -- client/Foraging/ISBaseIcon.lua:167, Fishing/TensionUI.lua:11
isoToScreenY(playerIndex, x, y, z)
getCore():getZoom(playerIndex)
getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex)   -- split-screen offsets
```

`screenToIsoX/Y` and `IsoUtils.XToScreen` also exist. `[javadoc]`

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

## 7. Prior art (all Build 41, implementation not inspected)

- [Murdock Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=2908975227): echolocation from sounds.
- [Immersive Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=3121062639): yelling or whispering briefly lights the world.
- [Blind Trait](https://steamcommunity.com/sharedfiles/filedetails/?id=546189296): its page reports that B42
  darkness broke its "see around yourself" approach.
