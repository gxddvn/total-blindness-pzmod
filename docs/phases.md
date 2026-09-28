# Phases

Phase tracker (spec §8, §28). Status values: `TODO` · `IN PROGRESS` · `BLOCKED` · `COMPLETE`.

## Sequencing change vs. the master spec

The spec's phases 6–10 build around a **point marker at the sound source**, with geometry deferred to
"advanced visualization". Owner decisions [D1 and D2](design.md#decisions) make the core echo an
**active click** that reveals **geometry as dashed outlines**. The phases below therefore bring the click
and the geometry reveal forward and move passive sound markers after them. The conceptual progression
(foundation → blindness → events → first echo → richer perception) is preserved.

| # | Phase | Spec ref | Status |
|---|---|---|---|
| 0 | Research and technical discovery | Phase 0 | COMPLETE |
| 1 | Repository and project architecture | Phase 1 | COMPLETE |
| 2 | Minimal valid mod | Phase 2 | COMPLETE |
| 3 | Total Blindness trait | Phase 3 | IN PROGRESS |
| 4 | Basic visual blindness | Phase 4 | IN PROGRESS |
| 5 | Echo event data model | Phase 5 | TODO |
| 6 | Click ability: key, sound, zombie-audible noise | D2 | TODO |
| 7 | First echo: click → dashed outlines of walls/doors/windows | Phase 6 + D1 | TODO |
| 8 | Wave propagation and wall occlusion | Phase 10, §20 | TODO |
| 9 | Passive sound markers and moving sources | Phases 6–7 | TODO |
| 10 | Intensity and distance | Phase 8 | TODO |
| 11 | Sound classification | Phase 9 | TODO |
| 12 | Advanced visualization (more object types, silhouettes, uncertainty) | Phase 10 | TODO |

After 12: balance, optimization, release (spec §38 items 14–17).

---

## Phase 0 — Research and technical discovery

**Goal:** verify the real B42 modding API before any code. Target version: Build 42.20.2 (assumed from
the owner's server; not yet confirmed for the mod).

**Acceptance:**
- `docs/game-api.md` — every API the mod will rely on, with status (verified / B41-only / unverified) and source.
- `docs/technical-research.md` — answers to spec Phase 0 questions, feasibility of D1/D2, limitations, chosen approaches.

**Result (2026-09-28):** COMPLETE.
- Files: `docs/game-api.md`, `docs/technical-research.md`, `docs/design.md`, `docs/master-spec.md`, `docs/phases.md`.
- Method: no game install on the dev machine. APIs were checked against the vanilla B42.20.2 Lua mirror
  (with `file:line`), PZwiki pages for 42.20, and the unofficial 42.20 JavaDocs.
- Verdict: no blocker. Main risks are darkness quality (SearchMode) and which sounds Lua can observe (`OnWorldSound`).
- Limitations: script syntax, save/load and render-from-event are unconfirmed until in-game tests (E1–E4).
- Next: owner decisions (target version, dev folder, Deaf exclusion) and experiment E1, then Phase 1.

## Phase 1 — Repository and project architecture

**Goal:** directory layout per real B42 requirements; `architecture.md`, `development.md`, `testing.md`,
`troubleshooting.md`; build/validation scripts skeleton.
**Acceptance:** structure matches Phase 0 findings; docs describe module boundaries (detection ↔ event ↔ renderer).

**Result (2026-09-28):** COMPLETE.
- Layout: the repo root is the Workshop folder (`Contents/mods/TotalBlindness/{common,42}`), following
  PZwiki and the community `pzmc-template`. It is cloned straight into `Zomboid\Workshop\TotalBlindness`
  on the game PC, with no copy step.
- Docs: `architecture.md` (modules, data flow, rules, identifiers, module-loading assumption),
  `development.md`, `testing.md`, `troubleshooting.md`, and README.
- Tools: `tools/validate.py` (static checks, stdlib only), `tools/gen_images.py` (placeholder images, stdlib
  only), and `tests/test_validate.py` (11 unit tests for the Lua checker).
- Limitations: no Lua parser on the Mac, so Lua is checked structurally only (see development.md).
- Decisions taken by default, since the owner said to proceed: Build 42 `42/` folder compatible with
  42.20 and 42.21, with no 42.21-only APIs yet; Workshop-folder repo; trait exclusive with Deaf.

## Phase 2 — Minimal valid mod

**Acceptance:** the game lists and enables the mod; it loads into a game with no Lua errors from the mod;
install/test steps documented.

**Implemented (2026-09-28), awaiting in-game test [T2](testing.md#t2-the-mod-loads-phase-2):**
- `42/mod.info` (`versionMin=42.15`, because the mod needs registries (42.13) and JSON translations (42.15))
  and `poster.png`.
- `shared/TotalBlindness/Config.lua`, `Log.lua` (with the loader probe), and `client/TotalBlindness/Main.lua`,
  which logs at boot and when a player enters the game.
- The first test also checks two architecture assumptions: `require` returns module tables, and module
  files are not executed twice.

**Verified in-game (2026-09-28, 42.21.0, Mac):** COMPLETE.
- The mod is listed and loads.
- There are no Lua errors from the mod.
- `require` returns module tables, and module files run once per Lua load.
- Observed harmless noise: the engine logs `NoSuchFileException` for missing `media/AnimSets` and
  `media/actiongroups` in the mod folders (troubleshooting.md).

## Phase 3 — Total Blindness trait

**Acceptance:** negative trait in character creation, gives points (configurable value), selectable,
game starts with it, detected through one central check (e.g. `BlindnessManager.isActive(player)`),
survives save/load, no errors for characters without it.

**Implemented (2026-09-28), awaiting in-game test [T3](testing.md#t3-the-trait-phase-3):**
- `media/registries.lua` registers `totalblindness:totalblindness`.
- `media/scripts/TotalBlindness_Traits.txt` sets `Cost = -12`, disables the trait in multiplayer, and makes it
  exclusive with `base:deaf` (design D3).
- `Translate/EN/UI.json` holds the name and description. The 18×18 icon comes from `tools/gen_images.py`.
- `Registries` looks the trait up with `CharacterTrait.get(ResourceLocation.of(id))`, the vanilla pattern.
- `BlindnessManager.isActive(player)` is the only trait check. `Main` logs the state on `OnCreatePlayer`
  (new games and loaded saves) and on `OnNewGame`.
- `tools/validate.py` cross-checks the id across `registries.lua`, the script, Lua string literals, the
  translations and the icon. It was verified by mutation (positive cost, missing key, id drift, B41 API, missing `end`).
- Verified against the installed 42.21.0 scripts: the definition syntax, the `base:deaf` id, and the negative
  `Cost` convention (Deaf is `Cost = -12`).
- `TraitSetup` makes the Deaf exclusion work in both directions, because character creation checks only
  one direction (game-api.md §2).
- Unconfirmed until T3: whether the runtime `add` to Deaf's list works (it is logged at boot), and when
  `OnCreatePlayer` fires relative to trait assignment.
- The balance value is temporary (spec §19).
- **Partly verified in-game (2026-09-28):** the trait was selected in a hosted co-op game and reported
  `ACTIVE` on both `OnNewGame` and `OnCreatePlayer`. The Deaf exclusion is `mutual` at boot.
  Still open from T3: the +12 points in the UI, both exclusion orders in the UI, save/load, and a game
  without the trait.
- Found: `DisabledInMultiplayer` is not enforced by the 42.21 character creation screen, so the trait was
  selectable in a hosted game (game-api.md §2).

## Phase 4 — Basic visual blindness

**Acceptance:** without trait: normal visuals. With trait: world obscured, player controllable,
player visible (or a marker for them), UI usable, no significant performance drop.

**Attempt 1 (2026-09-28), rejected by the owner:** the SearchMode vignette. It leaves a clear oval of the world
around the player and also darkens the character. See design D4.

**Attempt 2 (2026-09-29), awaiting in-game test [T4](testing.md#t4-darkness-phase-4). "Blank canvas":**
- `Darkness.lua` fills each blind player's viewport with black in `OnPreUIDraw`, after the world and before
  the UI. It takes the SearchMode/foraging manager so search mode stays off; its item icons are UI and would
  show through.
- `PlayerAvatar.lua` draws the character on top as an `ISUI3DModel`: the player's outfit, isometric view,
  the same direction, and `idle`/`walk`/`run` following movement. It is placed at the player's screen
  position and sized from the on-screen height of one floor level, so it follows zoom. Mouse clicks pass
  through it.
- Calibration of size and feet position is expected to take a round. In `-debug` it can be tuned live
  (Shift + `[` `]` `;` `'` `,` `.`) and the values are logged.
- Known simplifications: the avatar only mirrors idle, walk and run, not attacks, sitting or other actions.
  In a vehicle it still stands.

## Phase 5 — Echo event data model

**Acceptance:** a standard echo event (position, time, intensity, radius, duration, source type, confidence…)
plus a store with expiry; detection and rendering depend only on this model, not on each other.

## Phase 6 — Click ability (D2)

**Acceptance:** a bindable key; the character plays a click; the click creates a real in-game noise that
zombies react to; cooldown; emits an echo event at the player's position.

## Phase 7 — First echo (D1)

**Acceptance:** after a click, walls/doors/windows within a radius are drawn as dashed outlines over the
darkness and fade out. Instant reveal and no occlusion are acceptable at this stage.

## Phase 8 — Wave propagation and occlusion

**Acceptance:** outlines appear as an expanding wave front passes; the wave does not reveal what is behind walls.

## Phase 9 — Passive sound markers and moving sources

**Acceptance:** external sounds (zombies, doors, shots) show a faint, fading marker near their source;
repeated sounds from a moving zombie read as movement; no persistent tracking.

## Phases 10–12

See spec phases 8–10 and [design.md](design.md). Details are filled in when the phase starts.
