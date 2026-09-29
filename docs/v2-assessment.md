# Spec v2: technical assessment

Response to [spec-v2.md](spec-v2.md) §96: what exists, what is reused, refactored or replaced, what needs
research, and what is uncertain. Date: 2026-09-29. Evidence tags as in [game-api.md](game-api.md);
`[install]` means the installed 42.21 game files.

## 1. What exists today (§96 items 1–10)

| Item | Current implementation | Files |
|---|---|---|
| K-key logic | `ClickAbility`: ModOptions key (default K), 1.2 s cooldown, click sound, `addSound(…, 8, 8)`, scan, click echo | `client/TotalBlindness/ClickAbility.lua` |
| Dashed-outline renderer | `EchoRenderer`: white dashed lines per shape (wall rect, door, window, fence, box, tree, zombie figure) via `SpriteRenderer.renderline`, wave-front reveal and fade | `EchoRenderer.lua`, `Dashes.lua`, `Projection.lua` |
| Object detection | `GeometryScanner`: flood fill within a radius that stops at walls, closed doors and windows; returns edges, objects, trees, vehicles, zombies | `GeometryScanner.lua` |
| Blindness | `Darkness`: black rect in `OnPreUIDraw`; foraging override. `PlayerAvatar`: `ISUI3DModel` of the player over the darkness | `Darkness.lua`, `PlayerAvatar.lua` |
| Trait | registry id plus a script with `Cost = -12`, exclusive with Deaf (made mutual at boot) | `media/registries.lua`, `scripts/TotalBlindness_Traits.txt`, `TraitSetup.lua` |
| Rendering architecture | everything drawn in the UI pass (`OnPreUIDraw`) over a black canvas | see above |
| Configuration | `Config.lua` (code constants), ModOptions keybind only; no sandbox/server options | `Config.lua`, `ClickAbility.lua` |
| Skill/XP | none | — |
| Mod settings | one ModOptions entry (the key) | `ClickAbility.lua` |
| Sound perception | `Hearing`: `OnWorldSound` markers plus chance-based zombie polling | `Hearing.lua` |
| Docs and tooling | full docs set; validator; Lua 5.1 in Docker; 22 unit tests | `docs/`, `tools/`, `tests/` |

None of this has been seen in the game yet. The only in-game test so far covered the trait (Phase 3) and
module loading.

## 2. Reuse, refactor, replace

**Reuse as is:**
- Trait, registries, `TraitSetup`, `BlindnessManager`.
- `Log`, `EchoEvent`, `EchoStore` (renamed or wrapped as snapshot storage).
- `PlayerAvatar`: the own body stays visible in every approach.
- The ModOptions keybind, `Projection`, the Docker toolchain, the validator and the tests.

**Refactor:**
- `ClickAbility` becomes `EcholocationController`: manual and automatic pulses, cooldown, XP award, and range
  from the skill.
- `GeometryScanner` stays as the **structure scan**. It feeds the snapshot's structural data (walls, doors,
  rooms, roads) and **spatial memory**, and keeps occlusion. It no longer drives the main picture.
- `Hearing` splits into `SoundEventDetector` and `SoundEventClassifier` (recognized, partial, unknown).
- `Config` splits into player options (ModOptions) and server/world options (sandbox options; §69).

**Replace:**
- The dashed outlines as the main representation (§1–3, §63). `EchoRenderer`'s dash code is isolated. It
  may survive only as the weak "remembered structure" layer (§37 asks memory to look different from live
  scans) or be removed.
- The black `OnPreUIDraw` canvas, **if** the shader approach below works: the shader then produces the
  darkness itself. The canvas stays as the fallback.

## 3. The central question: how to draw a recognizable "scanned" world

The spec wants real object geometry (trees look like trees, roads like roads) in a dark monochrome
scan-line style, as a snapshot that does not follow moving objects. Three techniques exist in 42.21:

**R1: override the screen post-process shader.**
- `media/shaders/screen.frag` `[install]` is the full-screen pass over the rendered world. It already
  implements the SearchMode vignette from per-player uniforms: `SearchMode` (blur, radius), `ParamInfo`
  (zoom, tile width, gradient, desaturation) and `VarInfo` (enabled, darkness). Lua sets all of these
  through `getSearchMode()` (Phase 4, attempt 1).
- Workshop mods ship replacement shaders from `42/media/shaders`. ShadowZ's page warns about conflicts with
  mods "replacing screen.frag".
- A mod copy of `screen.frag` can add a branch that runs only when our mod's uniform signature is present:
  monochrome luminance, screen-space scan lines, edge emphasis (a Sobel filter on the scene texture), a
  reveal radius and pulse rings. Vanilla foraging never sets desaturation 1 together with darkness 1, so
  that pair can serve as the signature.
- Result: **every** object keeps its real geometry, including zombies, cars, trees, roads, walls and
  multi-storey buildings. It runs on the GPU and is per player. The Lua side only animates the pulse radius
  and fade per frame.
- Limits:
  - it shows the **live** world, so moving things are not frozen;
  - it is a global file override, so other shader mods may conflict;
  - on the Mac it runs as GLSL 1.20 (auto-converted), so a compile error would break the picture for
    everyone using the mod. It is checked with glslang before shipping.

**R2: draw captured tiles ourselves.**
- `IsoSprite:RenderGhostTileColor(x, y, z, r, g, b, a)` `[install]` has 40 vanilla uses (build cursors). It
  draws any tile sprite at a world tile with a tint.
- A snapshot can store the sprites of floors, roads, walls, furniture and trees in range and redraw them
  frozen.
- Limits:
  - tints multiply colours, so the result is not truly monochrome;
  - it costs one Lua call per sprite per frame;
  - calling it from the UI pass is unverified;
  - characters and vehicles are 3D models, not sprites.

**R3: characters as UI models.**
- `ISUI3DModel:setCharacter` `[install]` draws a character's real look at any screen position, as
  `PlayerAvatar` does. A snapshot can place frozen zombie, animal and player models where they were.
- Limits: they are coloured (at best darkened or striped by an overlay), and only a few animation states
  are available.

**Recommendation: R1 for the world, plus R3 for moving entities.**
- Static geometry looks the same live or frozen, so R1's live rendering is correct for it. Moving entities
  are the only place the snapshot rule matters.
- For those, the live render must **not** show them to the blind player. Two options:
  - per-player alpha (`IsoObject.setAlpha(player, 0)`). Chosen. The engine recomputes it from line of sight in
    every player update, so it must be set in `OnTick`, after that pass and before rendering; a character at
    alpha 0 is not rendered (`[bytecode]`, game-api.md §8);
  - the engine's own sight: `VisionModifier` on clothing `[install]` scales vision, with 0.25 the lowest
    vanilla value. A value of 0 could make the engine itself hide characters it "cannot see".
- They are then drawn frozen from the snapshot (R3).
- R2 is the fallback if the shader override proves impossible.
- **This must be proven in the game before anything else is built on it.** See the spike in §6.

## 4. Other systems: feasibility

| System (spec §) | What the engine offers | Verdict |
|---|---|---|
| Echolocation skill, XP (§11–15) | `player:getXp():AddXP(Perks.X, n)` `[install]`. Registering a **custom perk** in B42.21 is unclear: there is no `media/perks.txt`, and perks are not among the registries (42.13 wiki). B41 used `PerkFactory.AddPerk` | Research. Fallback: XP and level in player modData with our own progression curve and UI (the spec allows it only if no native path exists) |
| Range from skill (§12–13, §67) | pure configuration | Easy |
| Automatic mode and XP penalty (§16–17) | timers, ModOptions tickbox and slider `[install]` | Easy |
| Key and settings (§18–19, §69) | ModOptions for the player `[install]`. Server and world settings need sandbox options for mods | Easy (verify the sandbox-options format for mods) |
| Zombies hear the click (§20–21) | `addSound` `[install]` uses native hearing. The "40–50 % chance" can be approximated by varying volume and radius per click, since there is no per-zombie API | Approximation, documented |
| Sound events and classification (§22–27) | `OnWorldSound` with a source object `[stub]`. Zombie voices, footsteps and car horns are **not** exposed. The source type comes from `instanceof` | Partly possible. "Recognized" only where a source object exists |
| Spatial memory (§28–38, §60, §70–71) | player modData persists in saves `[install]`. The structure scan already yields edges, rooms and floors. Roads come from floor sprite names | Feasible with a compact per-chunk grid and familiarity values. Size must be capped |
| Map and minimap blocked (§39–40) | `ISWorldMap.IsAllowed()` and `ISMiniMap.IsAllowed()` are the vanilla gates `[install]`. Paper map items (`ISMap`) also need blocking | Easy |
| Blind books (§42–43) | skill books are item scripts (`SkillTrained`, `LvlSkillTrained`, `NumberOfPages`) `[install]`. Loot via `OnDistributionMerge` / `OnPostDistributionMerge` `[install]` | Feasible |
| Audiobooks (§44–45) | recorded media (`shared/RecordedMedia/recorded_media.lua`) already teaches skills through TV and VHS `[install]` | Feasible, reusing that system; research the details |
| Shared learning (§46–47, §74) | multiplayer commands (`sendClientCommand`/`sendServerCommand`); reading is a timed action | Research. Multiplayer only, later |
| Serum (§48–53, §91) | custom item; `OnFillContainer` `[install]` with room and container names; a global one-time counter in `ModData.getOrCreate` plus `transmit` `[install]`; Short Sighted is `base:shortsighted` | Feasible. Research military and lab room names |
| Surgery (§54–58, §92) | timed actions; the native skill is **First Aid** (`Perks.Doctor`), to be verified; player-to-player actions exist in vanilla medical code | Feasible, multiplayer only. Research |

## 5. Uncertain until proven in the game

1. `screen.frag` override (R1): does the mod's copy load, compile on the Mac, and look right?
2. Hiding live zombies per player (alpha set in `OnTick`), so the snapshot rule holds. The engine side is now
   read from bytecode; what remains is seeing it in the game.
3. `RenderGhostTileColor` from the UI pass (R2 fallback).
4. Custom perk registration in B42.21.
5. `OnWorldSound` argument order and coverage. It is logged in `-debug` since the last build.
6. Everything from the untested v1 build (`TF`): avatar alignment, `renderline`, performance.

## 6. Proposed next step: a rendering spike (about 10 minutes of testing)

Build the three experiments behind debug keys and test them once before the rest of v2 is built on top:

| Key | Experiment | What it answers |
|---|---|---|
| F7 | Shader scan mode on/off. While it is on, K sends a pulse drawn by the overridden `screen.frag` | Q1: does it load, and does the scanned look read as trees, roads and zombies? |
| F8 | One-shot tile snapshot drawn with `RenderGhostTileColor` | Q3: can tiles be redrawn frozen? |
| F9 | Hide live zombies for player 0 (alpha 0) on/off | Q2: can the live render exclude moving entities? |

After the spike the plan is: controller, snapshot and pulse → skill, auto mode and settings → sounds →
memory → map block → books and audiobooks → serum → surgery (the spec §78 order).

## 7. Decisions for the owner

1. **Run the spike test first?** Recommended: every later visual feature depends on its answer.
2. **Static world live, moving things frozen**: acceptable as the snapshot rule? Walls, roads and trees
   cannot move, so live and frozen are identical for them.
3. **Moving things as coloured-but-darkened models** (R3), unless the shader can also draw them (it cannot
   freeze them).
4. **Shader override conflicts** with other shader mods (e.g. ShadowZ): accept as a documented
   incompatibility?
