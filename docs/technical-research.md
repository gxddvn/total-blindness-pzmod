# Technical research (Phase 0)

Answers to the spec's Phase 0 questions, feasibility of the owner decisions [D1/D2](design.md#decisions),
chosen approaches, and the in-game experiments that must confirm them. Evidence for every API is in
[game-api.md](game-api.md). Date: 2026-09-28.

## Summary

| Area | Verdict | Confidence |
|---|---|---|
| Mod packaging (B42 layout, mod.info, JSON translations) | Clear | High |
| Custom negative trait + detection | Clear (`CharacterTrait.register` + script + `hasTrait`) | High for shape, medium for exact script syntax |
| Key binding | Clear (`PZAPI.ModOptions:addKeyBind`) | High |
| Click that zombies hear (D2) | Feasible: play a clip + `addSound(...)` | High |
| Observing world sounds for passive markers | Plausible via `OnWorldSound`; only `addSound` noises; no footsteps/vocalization hooks | **Low until tested** |
| World darkness with player visible | Plausible via SearchMode vignette; fallbacks exist | **Medium, the main risk** |
| Drawing dashed outlines over the world (D1) | Plausible: projection is proven, line drawing from UI is proven | Medium |
| Reading wall/door/window geometry | Clear (`isWallTo`, `getWall/Door/Window`) | High |
| Wall occlusion for the wave | Feasible with our own grid raycast | Medium |

No blocker found. The concept looks buildable; the two risks are **darkness quality** and **what
sounds Lua can observe**. Both are cheap to test early (E1, E4).

## Answers to spec Phase 0 questions

- **Target version.** Owner's server runs 42.20.2; current stable is 42.21.0. The vanilla Lua reference we have is
  42.20.2. See "Decisions needed".
- **Lua environment.** Kahlua (Lua 5.1-like) `[B41, unverified for B42]`. `loadstring` is unreliable across 42.20.x,
  so we avoid it. The folders are `media/lua/shared`, `client` and `server`. Trait registration goes in `media/registries.lua`.
- **Folder structure and metadata.** The B42 `common/` + `42/` layout inside `Contents/mods/<Mod>/`, with
  `mod.info` in the version folder. See game-api §1.
- **Trait registration and query.** `CharacterTrait.register("ns:id")` plus a `character_trait_definition`
  script with a negative `Cost`. Query with `player:hasTrait(key)`. See game-api §2.
- **Update and event hooks.** `OnGameBoot`, `OnNewGame`, `OnCreatePlayer`, `OnPlayerUpdate`, `OnKeyPressed`,
  `OnRenderTick` and `OnPostUIDraw` are confirmed. See game-api §3–4, §6.
- **Can Lua observe every sound?** **No.** Only WorldSoundManager noises, i.e. things that attract zombies,
  via `OnWorldSound`, and ambient meta sounds via `OnAmbientSound`. Footsteps, zombie vocalizations, doors
  and vehicles have no dedicated events. Gunshots and other `addSound` noises should arrive through
  `OnWorldSound`. All of this is to be confirmed (E4).
- **Exact position of sound sources?** Yes for WorldSoundManager noises, which carry x, y, z, radius and volume.
- **Can it distinguish categories?** Only indirectly: from the `source` object type and the radius/volume
  pattern. There is no category field. That fits the "imperfect perception" goal.
- **Zombie movement?** Positions are readable, but the design deliberately does not track zombies continuously
  (spec §22). A zombie becomes visible only when it is revealed by our click wave or makes a world noise.
- **Arbitrary shapes over the world?** Projection is proven (`isoToScreenX/Y` + zoom + screen offsets). Lines are
  proven from UI elements (`drawLine2`). SpriteRenderer lines from render events are unproven (E3).
- **Full-screen overlay, hiding the world, keeping the player visible.** See "Darkness approach".
- **Shaders.** There is no proven Lua path. Not planned.
- **Multiplayer.** Not required now. Zombie AI is server-authoritative, so in MP the click noise must reach the
  server (`sendClientCommand` → server `addSound`). Echo rendering is purely client-side and per-player,
  which matches spec §18. The per-player APIs we plan to use (SearchMode, outlines, alpha) take a player index.
- **Save/load.** Traits are part of the character; persistence is expected but must be verified (Phase 3).
  Echo state is transient and is not saved.
- **Logging.** `print(...)` goes to `Zomboid/console.txt`. We use a prefixed logger behind a debug flag.

## Darkness approach

Candidates in order of preference:

1. **SearchMode override** (engine vignette). It is built for "dark outside a radius around the player", it is
   per-player, and it has darkness, blur and desaturation controls. If exterior darkness reaches black
   with a small radius, we get world darkness, a visible player and a visible UI for free.
2. **SearchMode + ClimateManager.** Push night and ambient down if SearchMode alone isn't black enough.
3. **UI overlay with a hole** around the player's screen position (`drawRect` strips). This is crude but reliable,
   and it matches the "black screen is acceptable" bar of spec Phase 4.

Whichever wins, echo outlines are drawn **above** it in the UI layer, so they cannot be hidden by it.

**Superseded 2026-09-29 (design D4):** option 1 was built, and the owner rejected it because it reveals a
circle of the world and darkens the character. The implementation is now a **blank canvas**: a black fill in
`OnPreUIDraw` plus the character drawn on top as a UI 3D model (`ISUI3DModel`). Echo outlines will be drawn
on the same canvas. Nothing from the world renderer is shown.

**First choice for Phase 4 (2026-09-28):** option 1. `Darkness.lua` takes the overlay with
`setOverrideSearchManager`, the engine's handover from vanilla foraging, and sets the targets from
`Config.darkness`. Test T4 decides whether option 2 or 3 is needed.

## Echo rendering approach (D1)

- **Geometry.** On each click, collect squares within radius R of the player. For each square read its edges:
  walls (`isWallTo`, `getWall(north)`), doors and windows (`getDoor`, `getWindow`). Later add large objects.
- **Occlusion.** Our own grid raycast from the player. Stop at the first square edge where `isWallTo` or
  `isBlockedTo` is true. Only surfaces the wave reached are revealed (design Q4).
- **Wave.** Each revealed edge gets `revealTime = distance / waveSpeed`, so the front appears to spread (design Q2).
- **Drawing.** Project the edge endpoints with `isoToScreenX/Y`. Walls are vertical planes, so draw the base line
  plus the top line and vertical edges as a dashed wireframe. Each dash is one line segment. Alpha fades with
  age.
- **Budget.** Geometry is computed **once per click**, not per frame. Per frame we only draw cached segments
  with the current alpha. Cap the segment count.
- **Zombies.** Brief silhouettes at click time. First try the engine outline (`setOutlineHighlight` with a timer),
  otherwise draw a dashed marker.

## Click approach (D2)

Flow: key press → cooldown check → play the click clip on the player emitter → `addSound(player, x, y, z,
radius, volume)` so zombies hear it → emit an echo event at the player's position → the renderer starts the wave.
The click radius and volume are config values, tuned against the vanilla shout (`player:Callout()`).

## In-game experiments (owner runs, no or minimal code)

| # | What | How | Answers |
|---|---|---|---|
| **E1** | SearchMode as darkness | Launch with `-debug` → Debug menu → General → Search. Tick **Override**, set exterior radius ≈ 1, exterior darkness = max, blur/desat = max. Walk around by day and night. | Does the world go black? Is the player sprite visible? Is the UI fine? |
| E2 | Trait registration | Phase 3 build | Trait visible, points correct, `hasTrait` works, survives save/load. |
| E3 | Line drawing over the world | Phase 4/7 build with a debug line at the player position | `drawLine2` from a UI element vs `getRenderer():renderline` from a render event. |
| **E4** | Observable sounds | Phase 5 debug build logging `OnWorldSound` | Which events arrive in SP: gunshots, doors, zombie noises, our own `addSound`. |

E1 needs no code and resolves the biggest risk. Worth doing before Phase 4.

## Approximations in the implementation (2026-09-29)

Where the engine gives Lua no direct signal, the mod approximates it. Each approximation is isolated in
one module and uses real game state as input.

| What | Why an approximation | How | Where |
|---|---|---|---|
| Hearing zombies | Lua gets no event for zombie voices or footsteps. Only `addSound` noises reach `OnWorldSound` | Zombies within range are polled every 0.4 s. Movement and approach are derived from positions between polls; `isAttacking()` is read directly. A chance per activity decides whether one is heard | `Hearing.lua`, `Config.hearing` |
| Wave propagation | There is no acoustic simulation | A flood fill over the floor grid that stops at blocking edges, with reveal time = distance / speed | `GeometryScanner.lua` |
| Object shapes | Real silhouettes are not available to Lua drawing | Tile-sized boxes for furniture and vehicles, a trunk and canopy for trees, a standing figure for zombies | `EchoRenderer.lua` |
| The player's own body | The world renderer cannot show the character alone; the UI 3D model stood still in the game and cannot be tinted from Lua | The player's own look put together from layers rendered from the installed game's files (`tools/gen_looks.py`: the body by part, clothes by class, hair, beards), toned by what they wear, walking and crouching with the distance covered (design D11; the default person of D10 before, line figures in V23, a UI 3D model until then) | `PlayerAvatar.lua`, `PlayerLook.lua`, `LookSprites.lua` |
| The player's own sounds | Doors and windows opening make no world sound; steps do; a shout's speech follows its sound | Doors and windows around the player are watched; a standing player's own world sounds are decided a frame later; weapon swings come from `OnWeaponSwingHitPoint` | `OwnSounds.lua` |

## Decisions needed (owner)

1. **Target version: 42.20.2 or 42.21.0?** Steam's stable branch is now 42.21.0. The mod and the game must match
   for testing. 42.21 adds useful geometry APIs (`isWindowTo`, `GridSquareEdge`).
2. **Dev copy location on the Windows PC.** The wiki recommends the repo root **is** the Workshop folder:
   clone into `C:\Users\<you>\Zomboid\Workshop\TotalBlindness`. There is then no junction and no copy step,
   and it can later be uploaded as-is. This shapes the Phase 1 repo layout.
3. **Mutual exclusion with Deaf** (and maybe Hard of Hearing). Echolocation depends on hearing, so Blind + Deaf
   would be unplayable. Proposed: exclusive with `base:deaf`.

## Open questions

- Exact `character_trait_definition` script syntax and its file path in B42 (to be confirmed in Phase 3).
- Whether `OnWorldSound` fires client-side in SP, and for which noises.
- Whether SearchMode can reach full black, and how it interacts with vanilla foraging mode.
- Vanilla trait ids for Short Sighted and Eagle Eyed, if we want exclusions with them.
