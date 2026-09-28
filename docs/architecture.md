# Architecture

How the mod is put together: where files live, what each module owns, and the rules that keep
detection, perception state and rendering apart. API evidence: [game-api.md](game-api.md).
Gameplay intent: [design.md](design.md).

## Repository = Workshop folder

The repository root is the mod's Workshop folder, as PZwiki recommends for development. On the game PC
it is cloned to `%USERPROFILE%\Zomboid\Workshop\TotalBlindness`. The game reads only `Contents/`; everything
else (docs, tools, tests) sits beside it and is never uploaded.

```
TotalBlindness/                     repo root = Zomboid/Workshop/TotalBlindness
├── Contents/mods/TotalBlindness/   the mod (uploaded to the Workshop as-is)
│   ├── common/                     shared heavy assets; loaded first (empty for now)
│   └── 42/                         Build 42 version folder; overrides common/
│       ├── mod.info, poster.png
│       └── media/
│           ├── registries.lua      trait ids; the game runs it before all Lua and scripts
│           ├── scripts/            trait definition (character_trait_definition)
│           ├── ui/Traits/          trait icon
│           └── lua/
│               ├── shared/TotalBlindness/   model + logic usable on client and server
│               ├── shared/Translate/EN/     UI.json (trait name, description)
│               └── client/TotalBlindness/   wiring, darkness, detection, rendering
├── docs/                           design, API evidence, phases, how-tos
├── tools/                          validate.py, gen_images.py
├── tests/                          unit tests for the tools
├── workshop.txt, preview.png       Workshop upload metadata
└── reference/                      (git-ignored) vanilla game files copied for lookup
```

Only the `42/` folder carries code. A future Build 43 would get its own version folder.

## Modules

Status: ✅ exists · ⏳ planned (phase).

| Module | Side | Owns | Status |
|---|---|---|---|
| `media/registries.lua` | game-loaded | Registers the trait id (`CharacterTrait.register`) | ✅ Phase 3 |
| `Config` | shared | Every tunable value (radii, timings, debug flags) | ✅ Phase 2 |
| `Log` | shared | Prefixed logging to `console.txt`; debug output behind a flag | ✅ Phase 2 |
| `Registries` | shared | Id constants; looks registered objects up by id (`CharacterTrait.get`) and caches them | ✅ Phase 3 |
| `BlindnessManager` | shared | The **only** answer to "is this player blind?" | ✅ Phase 3 |
| `TraitSetup` | shared | Boot-time trait tweaks: makes our script's exclusions mutual (character creation only checks one direction) | ✅ Phase 3 |
| `Main` | client | Subscribes to game events and calls modules. No logic of its own | ✅ Phase 2 |
| `Darkness` | client | Black "blank canvas" over each blind player's viewport (`OnPreUIDraw`); keeps foraging search mode off | ✅ Phase 4 |
| `PlayerAvatar` | client | The player's own character drawn over the darkness as an isometric `ISUI3DModel` that follows position, zoom, direction and movement | ✅ Phase 4 |
| `EchoEvent` | shared | The standard echo record: position, time, intensity, radius, source type, confidence | ⏳ 5 |
| `EchoStore` | client | Active echoes per player, expiry, caps | ⏳ 5 |
| `ClickAbility` | client | Key → cooldown → click sound → zombie-audible noise → echo event | ⏳ 6 |
| `GeometryScanner` | client | Walls, doors and windows around a point; occlusion raycast; returns segments | ⏳ 7–8 |
| `EchoRenderer` | client | Draws dashed segments and markers from `EchoStore`, with fading | ⏳ 7 |
| `WorldSoundListener` | client | Turns observable world sounds into echo events | ⏳ 9 |
| `DebugOverlay` | client | Optional on-screen numbers (spec §15) | ⏳ when needed |
| `ClickNoiseServer` | server | Multiplayer relay of the click noise | ⏳ MP, later |

## Data flow

```
 key press ──▶ ClickAbility ──┐
                              ├──▶ EchoEvent ──▶ EchoStore ──▶ EchoRenderer ──▶ screen
 world sound ─▶ WorldSoundListener ┘                   ▲
                                                       │ segments (computed once per echo)
                                  GeometryScanner ─────┘

 BlindnessManager.isActive(player) gates every step for every player.
 Screen stack for a blind player: world (hidden) → Darkness (black, OnPreUIDraw) → echo outlines →
 PlayerAvatar (UI model) → the rest of the UI.
```

## Rules

1. **One trait check.** Only `BlindnessManager` looks at the trait. Everything else calls
   `BlindnessManager.isActive(player)`.
2. **Detection never draws; the renderer never queries the game.** They meet only in `EchoEvent` and `EchoStore`.
3. **Geometry is computed once per echo**, not per frame. Per frame the renderer only draws cached segments
   with the current alpha.
4. **Early exit for non-blind players** in every per-frame or per-event handler.
5. **Tunables live in `Config`**, not scattered as literals. The trait's point `Cost` is the one exception:
   the game reads it from the script file.
6. **No per-frame allocation** in the render path. Reuse tables and cap segment counts.
7. **`Main` stays thin**: event subscriptions and calls, nothing else.

## Identifiers (never change once shipped)

| What | Value |
|---|---|
| Mod id (`mod.info`) | `TotalBlindness` |
| Trait id | `totalblindness:totalblindness` |
| Lua global | `TotalBlindness`: diagnostics only (the loader probe in `Log`). Module code never relies on globals |
| `require` paths | `TotalBlindness/<Module>` |
| Translation keys | `UI_trait_totalblindness`, `UI_trait_totalblindnessDesc` |
| Trait icon | `media/ui/Traits/trait_totalblindness.png` (18×18) |

## Module loading

Each module is a file that `return`s a table. Other modules load it with `local X = require("TotalBlindness/X")`.
This follows PZwiki's B42 trait guide, but **vanilla Lua never uses `require` return values**. It is
checked at runtime:

- `Main` verifies that every `require` returned a table, and logs a clear error otherwise.
- `Log` counts how many times its file is executed. If the game runs module files twice (once by
  auto-load, once by `require`), `Main` logs a warning at boot. Until that is confirmed not to happen,
  modules keep no important state at file level.

Registered objects such as the trait are looked up by id with `CharacterTrait.get(ResourceLocation.of(id))`,
as vanilla does, and are not handed over through a global from `registries.lua`. A Lua reload, for example
after toggling mods in the main menu, therefore cannot leave them dangling.

Assumed load order: `media/registries.lua` → scripts → `lua/shared` → `lua/client` → `lua/server`.
The first two are documented for B42 on PZwiki; the Lua folder order comes from B41 knowledge.

## Performance principles (spec §17)

- The system is event-driven: key presses, world-sound events and render ticks. There is no polling of zombies.
- Echo lifetimes are short, and the store caps both active echoes and segments.
- Per-frame work is proportional to what is on screen, not to the world.
