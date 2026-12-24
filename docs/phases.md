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
| 5 | Echo event data model | Phase 5 | IN PROGRESS |
| 6 | Click ability: key, sound, zombie-audible noise | D2 | IN PROGRESS |
| 7 | First echo: click → dashed outlines of walls/doors/windows | Phase 6 + D1 | IN PROGRESS |
| 8 | Wave propagation and wall occlusion | Phase 10, §20 | IN PROGRESS |
| 9 | Passive sound markers and moving sources | Phases 6–7 | IN PROGRESS |
| 10 | Intensity and distance | Phase 8 | IN PROGRESS |
| 11 | Sound classification | Phase 9 | IN PROGRESS |
| 12 | Advanced visualization (more object types, silhouettes, uncertainty) | Phase 10 | IN PROGRESS |

After 12: balance, optimization, release (spec §38 items 14–17).

## Spec v2 (2026-09-29)

[spec-v2.md](spec-v2.md) replaces the dashed-outline echo (phases 7, 8 and 12) with a scanned snapshot
world, and adds new systems. Assessment: [v2-assessment.md](v2-assessment.md).

| # | Stage (spec §78 order) | Status |
|---|---|---|
| V0 | Rendering spike (shader scan, tile snapshot, hiding live zombies) | COMPLETE (folded into V1: the owner skipped the separate test; both techniques ship behind a mod option) |
| V1 | Echolocation controller, snapshot and pulse on the chosen technique; retire the dashed renderer | IN PROGRESS |
| V2 | Echolocation skill, range curve, XP, automatic mode and penalty, key and settings | IN PROGRESS |
| V3 | Sound events: recognized vs unknown, generic pulsing indicator, click heard by zombies | IN PROGRESS |
| V4 | Spatial memory: structures, routes and roads; persistence; weaker look than live scans | IN PROGRESS |
| V5 | Map and minimap blocked for blind players | IN PROGRESS |
| V6 | Blind books, audiobooks, shared learning | IN PROGRESS |
| V7 | Serum: item, two global spawns, treatment to Short Sighted | IN PROGRESS |
| V8 | Multiplayer surgery | IN PROGRESS |
| V9 | Balance, multiplayer, save/load, performance | IN PROGRESS |
| V10 | Spec completeness: pulse sweep (§16, §66), missing settings (§69), memory forgetting (§70), vehicles in tile snapshots (§85) | IN PROGRESS |
| V11 | Packaging: a clean Workshop build checked like the game's uploader, copies for multiplayer tests (master spec §33–34, §42) | COMPLETE |
| V12 | Ukrainian translation of every text, generated book and audiobook names included | IN PROGRESS |
| V13 | The serum's own inventory icon | IN PROGRESS |
| V14 | Gamepad echolocation: click and automatic mode on the D-pad right wheel, automatic mode per local player | IN PROGRESS |
| V15 | CI on GitHub: validator, Python and Lua tests, packaging on every push, the zip as an artifact (master spec §33) | IN PROGRESS |
| V16 | The Workshop page: text in English and Ukrainian, tags, and a preview in the scanned look | IN PROGRESS |
| V17 | Spec v3 detection model: furniture categories, door states, stair parts, character poses; snapshots as data | IN PROGRESS |
| V18 | Spec v3 picture: abstract shapes drawn per player over a black world; no circular reveal, no tile snapshot | IN PROGRESS |
| V19 | Recognized sounds in the same language: characters as skeletal silhouettes, objects as shapes, vehicles as wireframes | IN PROGRESS |
| V20 | Memory in the same visual language, furniture remembered by kind | IN PROGRESS |
| V21 | Spec v3 cleanup: docs, tests, final test plan, review | IN PROGRESS |
| V22 | Look G (design D8), chosen from a concept: black solids carrying level rows with thin outlines, the front stopped by walls, memory and sounds in the same look | IN PROGRESS |
| V23 | Design D9 from concepts: the floor a pulse went over, pulses from the player's own sounds, characters that stay while heard, the player as a walking white silhouette | IN PROGRESS |
| V24 | Design D10 from concepts: people and zombies as the game's own models in black and white, the player among the furniture, the car's dashboard | IN PROGRESS |
| V25 | Design D11 from concepts: the player's own look (body, skin, hair, beard, hat, bag, clothes by class) and crouching | IN PROGRESS |
| V26 | Design D12 from a concept: figures twice as fine and smoothed, the face's features, textures loaded uncompressed | IN PROGRESS |
| V27 | Design D14 from a concept: your swing and shove, the weapon in your hands, zombies lying on their back or front | IN PROGRESS |
| V28 | Design D15 from a concept: zombies reeling back, going down and landing echo from themselves; a running engine echoes, cut to 4 tiles around the car; your car goes with you | IN PROGRESS |
| V29 | Design D16 from a concept: poles, bushes, stones and graves shown as themselves, trash on the ground as a low heap | IN PROGRESS |
| V30 | Design D17 from a concept: what you hold as its own model's shape (31 classes), the stomp and strikes down at a zombie lying at your feet; spatial memory no longer switched off by `next()` | IN PROGRESS |
| V31 | Design D18: the serum works 25 % of the time and always from a character's second injection; a test-save kit | IN PROGRESS |
| V32 | Design D19, losing sight during the game, in six stages. Built and played through the bridge: 1 the eyes' states, 2 one-eyed sight, 3 the causes, 4 infection, 5 the transplant, 6 multiplayer and the public docs. Not released yet | IN PROGRESS |

**Testing mode since 2026-09-29 (owner's decision):** the stages are implemented back to back and tested
in-game together, in one final round ([testing.md → TF](testing.md#tf-full-test-spec-v2)). Until then,
"IN PROGRESS" means "implemented and statically verified, not yet seen in the game". Static verification
covers the real Lua 5.1 parser, the unit tests of the pure logic, every game API checked against the
installed 42.21 files (Lua and, where Lua cannot tell, the engine's bytecode), and independent code review.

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

## Phase 5: Echo event data model

**Implemented (2026-09-29):**
- `shared/TotalBlindness/EchoEvent.lua`: the standard record. Fields: kind (`click`/`sound`), position, time,
  intensity, radius, duration, source type, confidence, shapes, expiry. It also has the shared fade curve.
- `client/TotalBlindness/EchoStore.lua`: active echoes per player with one list per kind, so a burst of
  sounds cannot evict a click's geometry. It drops the oldest entries when full and prunes by expiry.
- Detection and drawing meet only through these two modules (architecture rule 2). Unit tests:
  `tests/lua/test_echo_store.lua`.

## Phase 6: Click ability (D2)

**Implemented (2026-09-29):** `client/TotalBlindness/ClickAbility.lua`.
- Key **K** by default, bindable in the game's mod options. K is unused by vanilla bindings.
- Cooldown is 1.2 s, and only a living blind player can click.
- The click plays `TotalBlindness_Click`, a generated double tongue click (`tools/gen_sounds.py`, sound
  script `TotalBlindness_Sounds.txt`).
- It makes a world noise with `addSound(player, x, y, z, 8, 8)` that zombies within 8 tiles hear and follow.
- It then runs the geometry scan and stores a click echo.

## Phase 7: First echo (D1, D4)

**Implemented (2026-09-29):** `client/TotalBlindness/GeometryScanner.lua` and `EchoRenderer.lua`.
- White dashed outlines on the black canvas: walls as rectangles, doors with an opening, windows with a
  pane, low fences as short rectangles.
- Edges are classified with the owner square's `DoorWall`/`Window` flags plus `isWallTo`, `isWindowTo`,
  `isHoppableTo` and `isBlockedTo`, as vanilla does.
- `Projection.lua` computes the affine iso projection from 8 probe calls per frame. `Dashes.lua` splits
  lines into dashes. A per-frame dash budget of 3000 drops the farthest outlines first.

## Phase 8: Wave propagation and occlusion

**Implemented (2026-09-29):**
- The scan is a flood fill from the player's square within the echo radius (12 tiles, scaled by hearing
  traits). It never passes walls, closed doors or windows, so nothing behind them is revealed. Open doors
  and low fences let it through.
- Each shape appears when the wave front reaches it (18 tiles/s), then fades over 2.6 s. Shapes are dimmer
  towards the edge of the radius. The radius is never drawn.

## Phase 9: Passive sound markers and moving sources

**Implemented (2026-09-29):** `client/TotalBlindness/Hearing.lua`.
- World noises from `Events.OnWorldSound`, such as doors, shots and glass, show a faint widening ring near
  their source. The player's own noises are ignored.
- Zombies are polled every 0.4 s within 14 tiles, and a zombie is "heard" by chance:
  - attacking: 80%;
  - approaching: 35%;
  - walking within 5 tiles: 10%;
  - idle: 2%.
  One zombie is heard at most every 1.3 s.
- A moving zombie therefore shows up as a trail of separate fading rings, never as a tracked marker.
- Approximation: Lua has no event for zombie voices or steps (technical-research.md).

## Phase 10: Intensity and distance

**Implemented (2026-09-29):**
- Perceived intensity is loudness × (1 − distance / reach). Reach is scaled by Keen Hearing (×1.25) and
  Hard of Hearing (×0.7).
- Sounds below 8% intensity are dropped.
- Intensity sets a marker's brightness and size. Click outlines dim with distance.

## Phase 11: Sound classification

**Implemented (2026-09-29):**
- The source type comes from the noise's source object: zombie, player, vehicle, object or unknown.
- The only visible difference so far is deliberately subtle: a zombie's ring has a short vertical tick
  (`Config.hearing.showSourceHints`). Per spec §9, differences stay minimal until playtests say otherwise.

## Phase 12: Advanced visualization

**Implemented (2026-09-29):**
- A click also outlines what stands on reached squares:
  - furniture and solid objects as boxes;
  - trees as a trunk and a canopy ring;
  - vehicles as blocky boxes per square;
  - zombies as brief standing silhouettes.
- Position uncertainty: faint or far sounds are drawn with random position error (up to 1.5 tiles) and a
  larger ring.
- `DebugOverlay.lua` shows echo and dash counts and the last scan's shapes and time in `-debug`.

**V1–V2, V5 implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Pulse.** Manual (K, cooldown 1.2 s; ignored while paused) or automatic (mod option, every N s, at least the
  server minimum of 3 s, and never before the previous picture is complete). Each pulse:
  - plays the click;
  - makes a world noise whose radius varies per click (sandbox `EchoNoiseRadius` and `EchoNoiseSpread`), so
    zombies near the edge hear it only sometimes;
  - captures a snapshot (`EcholocationScan`: `GeometryScanner` structure, up to 12 characters — zombies,
    animals, other players — and optional tile sprites, nearest first);
  - awards XP.
- **Picture, chosen per player in mod options:**
  - *Scanned world (shader)*: `ScanShader` drives the mod's `screen.frag` branch. It is black outside pulses;
    inside, the live static world is shown as a dark scanned picture that thins out towards the front. The
    rings dissipate over the last 40 % of the way, so no ring marks the range.
  - *Tile snapshot*: a black canvas plus the captured sprites via `RenderGhostTileColor`.
- **Moving characters** reached by a pulse are frozen `ISUI3DModel`s with dark scan lines (`FrozenEntities`);
  animals get their own animation set. Live characters are hidden from the shader picture by per-player alpha
  set in `OnTick`, after the engine's line-of-sight pass (sandbox `FreezeMovingEntities`). Frozen models are
  cleared when blindness ends or a split-screen player leaves.
- **Timeline** (`Pulse`): the front travels at 18 tiles/s, holds 1.5 s, fades 1.5 s.
- **Skill.** Native perk `Echolocation` (`media/perks.txt`, category Survival).
  - Range = base + (max − base) × (level/10)^curve, with sandbox defaults 4 → 16 tiles and curve 1, times
    hearing traits.
  - XP per manual pulse is 1; an automatic pulse gets ×0.001. XP does not depend on what was found.
- **Settings.** Player options: key, automatic mode, interval, picture. Server: 9 sandbox options on the
  "Total Blindness" page. `tools/validate.py` checks that names, defaults and translations agree.
- **Retired.** The dashed click outlines, `ClickAbility` and the spike `Experiments`. `EchoRenderer` became
  `SoundRenderer` (sound rings only).
- **V5.** `MapBlock` wraps `ISWorldMap.IsAllowed`, `ISMiniMap.IsAllowed` and `ISInventoryPaneContextMenu.onCheckMap`
  for blind players. The character says "I can't see a map." Maps already open when blindness starts are
  closed.
- **Review (2026-09-29).** An independent review found no blocker and 4 major issues, all fixed: the ring
  resting on the range, automatic mode acting as live tracking, zombie hiding that the engine undid every
  frame, and frozen models stuck after blindness ended. Engine behaviour behind the fixes was read from the
  game's bytecode (`tools/disasm_class.py`, [game-api.md §8](game-api.md)). Still open: multiplayer XP sync
  (V9) and moving vehicles driven by other players, which show live.

**V3 implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Classification** (`SoundClassifier`, spec §22–27, §61–62). `Hearing.categoryOf` turns the source object the
  engine names into a category: zombie, person, animal, vehicle, door, window, barricade, machine (generator),
  other object; anything else, or no source, is unknown. How clearly it was heard (closeness, Keen and Hard of
  Hearing included) then decides:
  - *recognized* (confidence ≥ 0.45 and its shape captured): shown in the scan language, frozen as it was
    when heard, at its true position. Characters are figures (`SoundFigures`, the same frozen models as pulses,
    via the new `FigurePool`), vehicles a dark footprint with white scan lines (their real size and heading),
    doors, windows, barricades and objects their own sprite in scan colours;
  - *partial* (known kind, but faint or far): the pulsing indicator with a small sign of the kind: upright for
    characters, a box for vehicles, a bar for doors, windows and barricades, a small square for objects;
  - *unknown*: only the pulsing indicator. The mod never guesses a shape.
- **Pulsing indicator** (§24, §26): a beating centre and dashed rings that leave it one after another; louder
  sounds send more rings (1–4) and stay longer. Position error grows as confidence drops.
- The player's own sounds and those of the vehicle they sit in are ignored. One source (a running engine, a
  thumped door) makes at most one marker per 1.5 s. Sprite and vehicle-body drawing are guarded: a failure
  falls back to the partial sign or an outline, and is logged once; a recognized object also gets one faint
  ring, so it shows even if its sprite draws nothing.
- **Click heard by zombies**: done in V1 (`addSound` with a per-click radius).

**V4 implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **What is remembered** (spec §29–30): walls, doors, windows and fences (`MemoryMap` edges), big furniture,
  trees and stairs (objects), walked squares (routes) and roads. Small items never are: only what a pulse
  reports as structure reaches memory. Cars move, so they are never remembered.
- **How it grows** (§32, §34): each observation adds a share of what is still unknown. One manual pulse right
  next to a wall gives 12 % (below the 18 % drawing threshold); ten give about 70 %; hundreds approach but
  never reach 100 %. Things at the edge of a pulse count half, automatic pulses half. Each step onto a square
  adds 5 % to its route (a few walks show a path; hundreds make it certain) and to its road if it is one.
- **Consistency**: where the wave passed through a remembered wall or object, it fades (×0.6 per pulse), so a
  broken wall or moved furniture leaves memory.
- **Roads**: street tiles (`blends_street_*`) or the map's road zone (`Nav`), learned by walking and by
  pulses within 8 tiles.
- **Look** (§33, §36–37): thin, dim, cool-coloured lines, never like a live scan. Walls and fences solid, doors
  and windows dashed, furniture a small square, trees a small ring, stairs three steps, routes dotted paths,
  roads a warmer, wider line. Paths never cross a remembered wall, window or fence, and a diagonal is drawn
  only where no corner path is known. Only the player's floor is drawn (§38), within 24 tiles, nearest first;
  structure has its own line budget, drawn before paths, so paths can never crowd out walls.
- **Persistence** (§28): the memory is a plain table in the character's modData, saved and loaded with the
  character; numeric keys survive saving (`[bytecode]` `KahluaTableImpl.save`). It is loaded the first time a
  character is blind and versioned. Over 40 000 entries the least familiar are forgotten down to 85 %, so a
  full memory is pruned once in a long while, not after every pulse; emptied chunks leave the save.
- **Not yet**: memory from sounds, and time spent in an area.
- **Review (2026-09-29).** An independent review of V3–V4 found no blocker and 2 major issues, both fixed:
  paths used up the memory line budget so walls stopped drawing, and a full memory re-sorted itself on every
  pulse. Minor fixes: paths no longer cross walls, the drawing cache is bounded and keyed by numbers, empty
  tables are dropped, a memory drawing bug no longer switches the sound markers' line mode, and nothing is
  removed from a table while `pairs` walks it.

**V6a braille books implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Items** (spec §43): `tools/gen_learning_items.py` reads the installed game and writes a braille edition of
  each of the 120 vanilla skill books (24 skills × 5 volumes): same skill, levels and pages (so the same XP
  multiplier as the printed book, through vanilla's own reading code), twice the weight, name "… (Braille)".
  A test fails when the game's books change and the files were not regenerated.
- **Reading rules** (§42): a blind character cannot read print (books, magazines, newspapers, pictures); a
  braille book is read by touch, needs no light, and only a blind reader can read it (assumption: sighted
  characters do not read braille). Vanilla's other checks stay (illiterate, too hard, too simple, asleep).
  `ISReadABook.isValid` is wrapped in shared code, so client and server agree; the inventory menu shows the
  reason on a greyed-out "Read".
- **Loot**: every vanilla loot list that has a skill book also gets its braille edition at
  `BrailleBookRatio` × its weight (sandbox, default 0.5: one braille book for every two printed ones).

**V6b audiobooks implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Media** (spec §44–45): 23 audiobooks, one per skill that has both a book series and a vanilla media XP code
  (all but Maintenance), recorded on retail CDs in vanilla's own media system (no new infrastructure). Anyone
  can play them on any CD player; each has 10 lines, 8 of which teach (+1 media code = 50 XP each), up to the
  sandbox media XP cutoff, like vanilla's educational tapes. They are the only "rare" CDs, so about one retail
  CD in ten is an audiobook.
- **Shared listening** (§46–47): vanilla already gives each line's XP to every player within 5 tiles on the
  same floor, indoors or outdoors alike, once per line per player. That covers audiobooks, TV and radio.
- Adding them to an existing world is safe: new media ids are appended to the save's list.

**V6c reading aloud implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Mechanic** (spec §46): whoever reads a skill book, printed or braille, reads it to the players around
  them. A listener gets the pages read while they were there (their own read progress for that book) and,
  from those pages, the book's XP multiplier by vanilla's formula (every 10 % of the book, 10 % of its
  maximum). The book must suit the listener's level, as for reading; illiterate listeners can learn this way.
- **Limits** (§47): within `ReadAloudRadius` (3 tiles), same floor, same room, standing still, awake, not
  reading themselves, not deaf; at most `ReadAloudMaxListeners` (4), the nearest. Pages only count from the
  moment a listener is there, so nobody gets more than they heard. It can be switched off (`ReadAloud`).
- **Where it runs**: after vanilla's `ISReadABook:update`, where pages are counted: in single player, and on
  the server in multiplayer, where the global `addXpMultiplier` sends the multiplier to the listener's client
  (`[bytecode]` `LuaManager.GlobalObject.addXpMultiplier`). No new network messages.

**V7 serum implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Item** (spec §48): `TotalBlindness.OpticNerveSerum`, "Optic Nerve Serum (experimental)", one dose (the
  antibiotics' icon and model for now).
- **Use** (§52–53): only a blind character can inject it (a 300-tick action). With `SerumSuccessChance` (10 %)
  Total Blindness becomes vanilla's Short Sighted, so vanilla's own myopia takes over; otherwise the dose is
  used and nothing else happens. The result is applied in the action's `complete()`, i.e. by the server in
  multiplayer, which removes the item and syncs the traits (`sendSyncPlayerFields`, PF_Traits). After a cure
  every blind system switches off by itself: they all ask `BlindnessManager`.
- **Spawning** (§48–51): when a container is filled with loot for the first time, a laboratory, military
  storage room or military crate gets a serum with `SerumChanceSecure` (0.3), a medical or pharmacy storeroom
  with `SerumChancePharmacy` (0.02), until `SerumCount` (2) exist in the world. The count is in world
  ModData, so logins, restarts and reloads never add more; serums are ordinary items after that.
- **Not verified**: which B42 map rooms carry these names (the vanilla loot tables use them); if the secure
  places turn out to be elsewhere, the room list in `Serum.lua` is the one place to change.

**V8 eye surgery implemented (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Who** (spec §54, §57): another player with First Aid at `SurgeryMinLevel` (10). First Aid is vanilla's
  `Perks.Doctor`, the spec's "Medicine". Nobody can operate on themselves.
- **Where and with what** (§55): both in a hospital room, medical room or laboratory (vanilla room names
  `hospitalroom`, `medical`, `medicaloffice`, `laboratory`); the patient seated, lying or asleep within 2 tiles;
  the surgeon carries a scalpel, tweezers, a suture needle and alcohol wipes or disinfectant.
- **Procedure**: right-click next to the blind player → "Eye surgery on <name>"; when something is missing the
  option is greyed out and lists every missing item. The surgeon walks up and operates for 3 000 ticks (about a
  minute), facing the patient; it stops if the patient moves or a requirement disappears.
- **Outcome** (§56, §58): the suture needle and a wipe are used up either way. With `SurgerySuccessChance`
  (25 %) Total Blindness is removed entirely: normal sight, unlike the serum's Short Sighted. Otherwise nothing
  else happens. Applied in `complete()` (the server in multiplayer), which syncs the patient's traits.

**V9 multiplayer pass (2026-09-29), from the engine's bytecode:**
- **Click noise**: no relay needed; `addSound` on a client is sent to the server, whose zombies react.
- **Echolocation XP**: a multiplayer client sends one `echoXP` command per pulse; the server grants it
  (`EchoServer`) with at most one grant per second per player and only while blind, so a modified client
  cannot farm it. Single player grants it directly. (The first review's open item.)
- **Spatial memory**: a client sends its character's modData to the server every 10 game minutes when memory
  changed; single player saves it with the character.
- **Reading aloud**: the server also syncs a listener's read pages (`sendSyncPlayerFields`, PF_AlreadyReadBook).
- Serum, surgery and read progress already apply their results where the game does (action `complete()`,
  server-side events).
- **Review of V6–V8 (2026-09-29).** No blocker; 3 major issues, all fixed: reading aloud now follows vanilla's
  server-side page counting (`animEvent("ReadAPage")`, emulated by `serverStart`), so it works on a multiplayer
  server and not only in single player; surgery checks every requirement again in `complete()` (the patient's
  posture only on the client, which a server may not know); the serum only works on a blind character, checked
  where it is applied, so no dose is wasted. Minor fixes: a listener cannot be credited the same pages twice,
  a reading is shared from its first to its last page, the surgery requirements are checked every 30 ticks
  instead of every tick, the surgeon animates like vanilla treating someone else, tools are used up with
  `UseAndSync` (one wipe, not the pack), and serums spread out: one per building at most, pharmacies take at
  most one of them.
- **Performance.** Measured in plain Lua 5.1 (Kahlua is slower): a pulse's scan at the maximum sandbox range
  (radius 50, about 7 800 squares) takes 27 ms; memory learning is limited to the 24-tile draw radius (6 ms);
  pruning a full memory (36 ms) runs every 10 game minutes, never during a pulse; a frame of memory drawing
  uses cached data. At the default ranges (4–16 tiles) a pulse touches at most about 800 squares.

**V10 spec completeness (2026-09-29), awaiting the final test [TF](testing.md#tf-full-test-spec-v2):**
- **Sweep** (spec §16, §66): a new pulse no longer blanks the picture. Inside the new front the new snapshot
  shows, beyond it the previous one (`Pulse.sweep`; two figure pools per player). The previous part is held as
  bright as it was when the new pulse began, never brighter than the new picture, until the new front passes
  it, so a pulse during a fade neither flashes the old picture back to full nor lets it pop out from under the
  sweep. Things of the previous snapshot are measured from the new pulse's origin, in case the player moved.
  Shader limit: the shader has one front, so while the sweep lasts its edge (and ring) is the previous
  picture's and its brightness blends towards the new one; the new wave shows through its frozen figures and
  tiles, and its own ring only once it is the outermost. The picture therefore stays whole at any interval, which removed the need to hold
  automatic pulses back until a picture was complete. Automatic mode is again configurable down to the spec's
  0.5 s. **Owner's decision (2026-09-29): configurable.** Each player sets their own interval in the mod options
  (0.5–15 s, default 4 s); the server minimum `EchoAutoMinInterval` defaults to 0.5 s (no limit beyond the
  player's choice) and can be raised (up to 30 s) to keep automatic mode from becoming near-live tracking
  (§76). When the server minimum overrides a player's choice, they are told once over their head ("Automatic
  clicks: every X s (server minimum)"), and the debug line shows the interval in use.
- **Settings** (§69) now also cover: wave speed (`EchoWaveSpeed`, pulse duration), how long a picture holds and
  fades (`EchoHoldSeconds`, `EchoFadeSeconds`, snapshot visibility), memory learning speed
  (`MemoryLearningRate`), forgetting (`MemoryDecayPerDay`) and the listeners' share of pages read aloud
  (`ReadAloudPageShare`). Audiobook XP follows vanilla's own media setting (`LevelForMediaXPCutoff`); the
  zombie hearing modifier is `EchoNoiseRadius` / `EchoNoiseSpread`. 25 sandbox options in all.
- **Forgetting** (§70): off by default (the spec prefers long-term learning). With `MemoryDecayPerDay` > 0,
  every in-game day each remembered entry keeps the rest of its familiarity; what is met again grows back, so
  only places left alone fade.
- **Vehicles in tile snapshots** (§85): tile snapshots redraw sprites, and vehicles are 3D models, so they were
  missing. A pulse now also takes each reached vehicle's footprint, drawn in the same sweep as the tiles, in the
  scan style shared with recognized vehicle sounds (`VehicleShape`).
- **Known limits of the two pictures** (from the engine's frame order, [game-api.md §8](game-api.md)): text
  above characters is drawn after the screen shader and before the UI.
  - *Scanned world (shader)*: in multiplayer, other players' name tags and chat bubbles show through the
    darkness wherever the engine thinks their square is visible. Lua cannot hide them per viewer; a server can
    turn name display off. The player's own halo texts (XP, "I can't see the text", serum results) show as they
    should.
  - *Tile snapshot*: its black canvas is UI, drawn after that text, so it also hides the player's own halo texts
    and speech. It is the fallback, for when the shader does not load.
- **Review of V10 (2026-09-29).** No crash; 1 major issue fixed: in the shader picture, a pulse during the
  previous picture's fade flashed it back to full brightness and then popped its range away (now held and
  blended, see Sweep). Minor fixes: the previous snapshot is measured from the new origin, tile-mode vehicles
  fall back to quads when line drawing fails, and clearing frozen figures no longer shares a guard with
  updating them, so a failed update cannot leave figures on screen.


**V11 packaging (2026-09-29), master spec §33–34 and §42 ("the mod can be packaged"):** COMPLETE.
- `tools/package.py` validates the repo, then builds `build/TotalBlindness/`: `Contents/` without OS and editor
  junk, `preview.png` and `workshop.txt`. `--zip` adds `build/TotalBlindness.zip` for another player.
- The build is checked the way the game's uploader checks an item (`SteamWorkshopItem.validateContents`, read from
  the bytecode, [game-api.md §1](game-api.md)): only `mods/` in `Contents/`, no executable or archive file types, a
  `mod.info` with an id, a square 256 or 512 px PNG preview of at most 1 024 000 bytes, a known visibility and tags.
- `--install DIR --replace-link` puts a real copy where the development symlink is, because hosted games fail their
  checksum on the link; `--relink DIR` puts the link back. The script replaces only folders it made itself.
- Verified by unit tests and a real build (68 files at the time, 379 KiB). The upload itself happens in the game, as part
  of the publication after the final test.
- Along the way, the class-file disassembler learned to show string templates (`"media/textures/{}"`). They showed
  that translation texts are Java format strings: the surgery chance `…%1%.` would have failed to format in the
  game. It is now `%1%%`, as vanilla writes it, and the validator checks every language for a lone `%`.

**V12 Ukrainian translation (2026-09-29), awaiting the final test [TF step 29](testing.md#tf-full-test-spec-v2):**
- `Translate/UA/` mirrors every English file key for key: trait, mod options, sandbox page (25 options), context
  menus, tooltips, halo texts, and `Mod.json` for the mod list's description. Vanilla's Ukrainian wording is
  followed: «Короткозорість», «ОД» for XP, «карта», «клітинки» for tiles, the polite «ви».
- The 120 braille book names and the 23 audiobooks (names, titles, chapter lines) are generated from the game's own
  Ukrainian book and skill names (`tools/gen_learning_items.py`, `LANGUAGES`); the English output is unchanged.
- How the game loads mod translations, stacks languages over English and reads `Mod.json` was read from the
  bytecode ([game-api.md §2](game-api.md)). `validate.py` now checks every language against English: no extra keys,
  the same placeholders, `%%` for a literal percent, and a warning for untranslated keys.

**V13 serum icon (2026-09-29), awaiting the final test [TF step 21](testing.md#tf-full-test-spec-v2):**
- The Optic Nerve Serum no longer borrows the antibiotics' icon. `tools/gen_images.py` draws a 32×32 vial of
  echo-teal liquid with an eye on it, outlined so it reads on light and dark inventory backgrounds:
  `media/textures/Item_TotalBlindness_OpticNerveSerum.png`, used as `Icon = TotalBlindness_OpticNerveSerum`. On the
  ground the serum keeps the antibiotics' 3D model.
- The icon lookup (`Item_X`, then `media/textures/Item_X.png`, else a question mark) was read from the bytecode
  ([game-api.md §1](game-api.md)). `validate.py` fails when one of the mod's own icons has no file and checks the
  32×32 size.
- **Review of V11–V13 (2026-09-29).** No blocker; 2 major issues, both fixed:
  - a copy installed for the Workshop upload gets the new item's `id=` written into its `workshop.txt` by the
    game's uploader, and `--relink` or a new `--install` would have deleted it, so the next upload would have
    created a second Workshop item. The marker now lists the files and their hashes, a changed folder is kept, and
    the error names the id to add to the repository's `workshop.txt`;
  - `--zip` could overwrite a file of the same name it had not made; it now rewrites only its own zip (marked by
    the zip comment).

  Minor fixes: installing onto the build itself is refused; folders are compared by identity, so another letter
  case on the Mac's case-insensitive disk cannot slip into the repository or `Contents/`; a symlinked folder in
  `Contents/` stops the build instead of being left out; only `42`-series version folders count for `mod.info`;
  the validator reads `%%1` as a literal percent, no longer crashes on a non-text English value, and finds icons in
  `common/` and on lines without a trailing comma; the disassembler shows templates only for string
  concatenation; «Кількість сироваток у світі». Kept on purpose: «Дезинфікуючий засіб» in the surgery list, because
  the game's Ukrainian item has that exact name. 49 Python tests pass (23 for packaging).
- **Self-review of V11–V13 (2026-09-29, the owner asked for another pass).** Fixed:
  - `--install … --replace-link` refused the real development link, the documented way to test a hosted game
    (the link points at the repository, which holds the build, and the "installing onto the build" check followed
    the link). A symlink target is now only unlinked, so where it points no longer matters.
  - Finder writes `.DS_Store` into every folder it shows, which made an installed copy count as changed; OS junk is
    now left out of the marker's file list.
  - A build that stopped half-way (for example on a symlinked folder) left a folder without a marker that the next
    build refused; the marker is now written first and completed at the end, symlinked folders are checked before
    anything is copied, and the zip is written aside and swapped in.
  - The validator's percent rule now follows how the game reads each file ([game-api.md §2](game-api.md)): `%%` in
    texts shown through `getText`, a single `%` in item names and `Mod.json`, none in recorded media.
  - The surgery requirements said "First Aid at the highest level" although the level is a sandbox option; the line
    now names it ("First Aid at level %1 or higher.").
  - Smaller: `--replace-link` without `--install`, and `--relink` with `--install` or `--zip`, are refused; `--out`
    must be `build/` or outside the repository; `workshop.txt` with a BOM reads correctly. 55 Python tests pass.
- **Re-read of V1–V10 (2026-09-29), phase by phase, before the final test.** All 49 Lua modules were read again
  against the game's files and bytecode (event order, `ModOptions` signatures, vanilla reading validity, the
  reading completion step, vehicle world positions, patient-moved checks, trait ids). Found and fixed:
  - the trait still had `DisabledInMultiplayer = true` from Phase 3 ("until the click is relayed"). V9 lifted
    that reason, and eye surgery needs a second player; 42.21 ignores the flag, but a game update enforcing it would
    have locked the trait out of multiplayer. It is now `false`;
  - a stale comment on the avatar calibration keys.

  Checked and kept: live-character hiding in `OnTick`, the sweep's edge cases (the previous picture never
  outlives the new one), memory contradiction margins, vanilla-exact patient movement checks, page sharing when a
  reading ends or is force-stopped.

**V14 gamepad echolocation (2026-09-29, the owner's choice), awaiting the final test [TF step 30](testing.md#tf-full-test-spec-v2):**
- The echolocation key belongs to the keyboard, that is to player 0, so a blind player on a gamepad (a split-screen
  player, or anyone playing with a controller) could not click. Vanilla gives Lua no gamepad button events in play;
  its extra actions live on radial wheels ([game-api.md §3](game-api.md)). `JoypadEcho` wraps the D-pad right wheel
  (map, zones, survival guide) and, for a blind player, adds "Echolocation click" and "Automatic echolocation: turn
  on/off", with sonar icons drawn by `tools/gen_images.py`.
- Automatic mode is now per local player: the mod option is everyone's default, the wheel switches it for one
  player until their character changes. Before, only player 0 could use automatic mode at all. The interval, the
  server minimum and its notice work per player too (`EcholocationController.autoState`).
- The click goes through `EcholocationController.manualPulse`, shared with the key: blind, alive, not paused, and
  the same cooldown.

**V15 CI on GitHub (2026-09-29, the owner's choice), awaiting its first run on the owner's push:**
- `.github/workflows/checks.yml`: on every push and pull request, Ubuntu builds the Lua toolchain image
  (`tools/lua/Dockerfile`), runs `tools/validate.py` (real `luac5.1`), the whole test suite (Python, and the Lua
  suites in Docker) and `tools/package.py --zip`, and keeps `TotalBlindness.zip` as an artifact for 14 days.
- It needs nothing the repository does not have: the checks that read the installed game (shader includes, the
  generated items) skip there, as they are written to. Read-only permissions; a newer push cancels an older run.
- Master spec §33 lists "repository structure, Lua syntax, required metadata, packaging, documentation consistency":
  the validator covers the first three and the phase table, the package step the fourth.

**V16 Workshop page (2026-09-29, the owner's choice), published after the final test:**
- `workshop.txt` now holds the whole page: what the trait does, echolocation, hearing and memory, living blind
  (reading, the serum, surgery), settings and compatibility (the shader override, name tags in multiplayer), a
  status line, and the same in Ukrainian. Steam BBCode, one `description=` per line, about 2 900 characters of
  Steam's 8 000.
- Tags from the game's list: `Build 42;Traits;Hardmode;Skills;Multiplayer;Literature;WIP`. `visibility=unlisted`
  stays until the release; the status line and `WIP` go when the playtests are done.
- `preview.png` and the mod list's `poster.png` showed the first version's dashed outlines. `tools/gen_images.py` now
  draws the spec v2 look: black, and inside the pulse's rings a dark scanned room corner with a table and a zombie
  frozen mid-step, the player the only thing seen live. (Its thick lines also lost the gaps Python's
  round-half-to-even left in them.)
- `tools/package.py` checks the page like the game's uploader: known tags, visibility, the preview's size.

**V17 detection model (2026-09-29, spec v3), awaiting the final test:**
- A pulse's snapshot is data, never a picture. `GeometryScanner` adds each blocking object's furniture kind
  (`ObjectKinds`, from the tile's CustomName, GroupName or container type) and facing, whether a door is open, and
  which part of its flight a stair square is. `EcholocationScan` keeps characters with their pose (walking,
  attacking, crawling, sitting), facing and, for animals, size.
- `EchoShapes` turns a snapshot into what is drawn (V18): neighbouring wall and fence edges merge into runs, doors and
  windows stay single edges, squares become boxes, trees and stairs, vehicles footprints, characters figures.
- Fixed after the commit: 42.21's `PropertyContainer` has no `Val`, so every pulse that reached furniture would have
  failed. Properties are read with `get` ([game-api.md §8](game-api.md)), and a failure there now costs only the
  furniture kinds, not the pulse.

**V18 picture (2026-09-29, spec v3), awaiting the final test:**
- The screen shader only paints a blind player's world black (`tbBlind` in `screen.frag`; `ScanShader.hold` sets its
  signature every frame). No circle of the real image, no filter over it, no redrawn tiles: the render-mode option and
  the tile snapshot are gone, and live characters are no longer hidden in `OnTick`, since nothing live is shown.
- `EcholocationRenderer` draws each player's pulses in their own viewport with `EchoPainter`:
  - walls as striped planes, with 5, 3 or 1 stripes by distance;
  - doorways with the leaf closed or swung open, windows with a cross, fences as posts and rails;
  - furniture by kind: tables and seats on legs, backs on the side away from the tile's facing;
  - trees, stairs, and vehicles as wireframes with a cabin;
  - characters as skeletal striped silhouettes in their pose: zombies reach forward, crawlers stay low, animals
    stand on four legs.

  A dashed cyan ring marks the front and fades before it stops.
- Walls, doors and windows on the camera's side of the pulse are cut down to a low band, as the game cuts away walls
  in front of the player (`EchoShapes` marks them `cut`).
- Lines are clipped to each player's viewport (`LinePainter.clipTo`). In split-screen, one player's echo, sounds and
  memory no longer spill into another's view, and lines off screen cost nothing.
- Lines are drawn with `renderlinef`: float coordinates and a width in pixels. `renderline`, which rounds to whole
  pixels, and `renderPoly` remain the fallbacks.
- A kind of shape that fails to draw is switched off alone and logged once. The debug overlay shows the shapes,
  lines and milliseconds the echo takes per frame.

**V19 recognized sounds (2026-09-29, spec v3), awaiting the final test:**
- A clearly heard, known source is shown in the same language as a pulse (`EchoPainter`), frozen as it was when heard:
  - a character as a skeletal figure in its pose, facing the way it faced;
  - a vehicle as its wireframe;
  - a door or window as its frame on its real edge (`getNorth`), open or closed;
  - a barricade as its planks across the door or window it covers (`IsoBarricade.getBarricadedObject`,
    `getNumPlanks`);
  - a generator or other object as a box of its kind.

  One faint ring still marks it as a sound.
- The character models (`SoundFigures`, `FigurePool`) and the redrawn tile sprites are gone, so no part of the
  game's own image is shown for sounds either. `VehicleShape` keeps only the footprint.
- Partially recognized sounds keep the indicator with a sign of their kind; unknown ones the indicator alone.

**V20 memory in the pulse's language (2026-09-29, spec v3), awaiting the final test:**
- Memory keeps what a pulse told it: furniture by kind (a table, a seat facing south), stairs with their direction
  and part of the flight. `MemoryMap.OBJECT_KINDS` only grows, so memories saved before keep their meaning. An
  object remembered as a plain "object" becomes a table when a pulse tells it so, with its familiarity kept.
- `MemoryRenderer` draws memory with `EchoPainter`, plainly: outlines without stripes or door leaves, dim and blue-grey,
  as strong as the familiarity. Walls are planes, doors doorways, windows frames with a cross, furniture its kind's
  volume, seats with their backs, stairs as steps. On the camera's side of the player they are cut down, as in a
  pulse. Characters and open door leaves are never remembered. Its line budget grew from 900 to 1500, since a wall is
  now four lines instead of one.
- Routes and roads keep their dotted and warm lines.

**V21 cleanup and review (2026-09-29, spec v3), awaiting the final test:**
- Docs describe the spec v3 picture:
  - architecture: modules, data flow, screen stack;
  - [game-api.md](game-api.md): line calls, doors, windows, barricades, tile properties;
  - the final test [TF](testing.md#tf-full-test-spec-v2): steps 1, 5, 6, 8 and 11–13 rewritten, plus split-screen
    isolation;
  - troubleshooting: no fallback picture, and the new log lines;
  - the README, the Workshop page and its preview.
- An independent review of V17–V20 found no crash-class errors. Fixed after it:
  - **Night-vision goggles** take `screen.frag`'s other path and would have shown a blind player the whole world in
    green. The black hook is in both paths now.
  - **Furniture** was read only on blocking squares, but many tiles don't block (their tiles lack `solidtrans`):
    about a third of chairs, half the benches, most toilets, sinks and bins, and some shelves. It is read on every
    square the wave reaches now.
  - **Animal sizes** matched words inside the game's types, so a rabbit doe (`rabdoe`) came out deer-sized. Sizes now
    come from the game's own types, by the longest prefix, which also covers breeds such as `cowangus`.
  - **Memory walls** got a post at every chunk border and familiarity step. A run now knows when the wall goes on.
  - **Memory codes** are one explicit list, and a test pins every code.
  - **Smaller fixes:**
    - stair parts count only squares of the same flight;
    - a figure following its character drops a zombie object the game may have reused;
    - a sound whose capture fails switches off only its own category;
    - once no way of drawing lines is left, the echo switches off once instead of blaming each shape kind in turn;
    - circles use precomputed tables.
- Lua tests: 110, up from 82 before V17. They cover the painter, line clipping, the renderer's reveal and sweep,
  memory drawing, shapes and memory codes.

**V22 look G (2026-10-19, design D8), awaiting the final test:**
- The owner looked at the V18 line drawings in the game and rejected their look. A concept renderer,
  [concept/echo-concept.html](concept/echo-concept.html), draws a room and a yard in the game's projection on the
  owner's screen with only what the mod can draw; its "now" style ports the committed painter. The owner chose look G
  after four rounds (A, C, B; then D; E; then F and G).
- `EchoSolids` (new, pure): shapes → solids. A wall run is one slab per tile, so a chair in front of a wall sorts in
  front of the part behind it; doorways, windows with a pane, fences, barricades, furniture by kind and facing, trunks
  under crowns, steps, a vehicle's body and glass cabin, character silhouettes. Each knows which faces the camera sees,
  its depth, its cost, and whether it stands on a wall line (cut low, or gone, on the camera's side, decided while
  drawing, so memory's solids can be cached and still follow the player).
- `EchoPainter` (rewritten): solids back to front; every face seen is a black quad plus one rows quad (a texture of
  1-px rows, `media/ui/TotalBlindness_Rows5.png`, v from the screen y), so the rows of all faces line up into one
  picture; outlines with a soft glow near the player; details cut into the rows; characters as solid silhouettes
  (rim, black body, rows), zombies red; the front ring drawn only over squares the wave reached (snapshots keep their
  keys), with two ripples; surfaces flash when the wave reaches them (`Config.echo.flashMs`).
- `LinePainter`: solid and textured quads through `renderPoly` (signatures from the bytecode, no vanilla caller),
  clipped to the viewport (Sutherland–Hodgman, fans of quads), one budget for lines and quads, a hole that keeps faces
  off the text above a head (halo notes and speech are drawn before `OnPreUIDraw`), and quads that switch off alone.
- Memory: a chunk's solids are kept with its cached drawing; the nearest chunks that fit the budget are drawn back to
  front, dim (rows every 10 px). Recognized sounds build their solids once. A stove (from its tile names) shows burners.
- Budgets: 4000 lines and quads a frame for pulses, 2500 for memory; a pulse precomputes how far its solids fit.
- An independent review found no crash-class errors. Fixed after it:
  - **The budget.** Drawn back to front, a frame that runs out midway loses the solids *nearest* the camera. Each
    solid's cost is now an upper bound (decals, burners, wheels and glow counted; a test checks every kind), a pulse
    plans its solids without the front's ring, and the hard limit is half again the plan, only a safety net.
  - **Vehicles** are three slices along their length (body and cabin), so a wall or a zombie beside one end sorts
    right; one prism sorted by the middle hid what stood in front of the other end.
  - **A stove** is found by either of its names; a microwave is not a stove.
  - **The rows texture** is measured only once loaded (a texture still loading has no height); its UV getters are
    read in pcall.
  - **Memory** builds at most four chunks' solids a frame and keeps them for 150 chunks.
  - **Failures** switch off one kind of shape (wall, box, vehicle…), not every solid; a recognized sound whose
    drawing fails shows as partly recognized instead of switching sounds off.
  - Not changed: your character is the UI avatar, drawn after the echo, so black faces never hide it.
- Lua tests: 130, up from 110 (new: solids, costs against real drawing, quads, clipping, the text hole, rows UVs,
  the front's clipping, memory's cache and caps, vehicle slices).

**V23 floor, own sounds, heard characters, own silhouette (2026-10-19, design D9), awaiting the final test:**
- The owner saw look G in the game (2026-10-19 17:17: 127 pulses, no mod errors, quads and rows drawn) and asked for
  four changes, each shown first as concept screens (`docs/concept/concept-g2-*.png`); the owner chose floor 1
  indoors and outdoors and took the rest as shown.
- **Floor.** `EchoFloor` (new, pure) merges a row's reached squares at about the same distance into one quad (eight
  squares at most): a 16-tile open pulse is about 330 quads instead of 800. The renderer draws each quad's rows once
  the front has passed all of it, at 0.38 of a solid's rows next to the origin, flashing as the wave arrives and fading
  out from half the range to its edge (`Config.echo.floor*`). The floor's quads count in a pulse's budget.
- **Own sounds.** `OwnSounds` (new) sends a pulse through `EchoPulse` (new: capture, show, learn, for clicks too)
  from where a sound was made: doors and windows next to the player that open or close (3 tiles), checked every
  150 ms, because the game makes no world sound for them (`[bytecode]`, game-api.md §5); the player's own world
  sounds while they stand in a timed action (hammering, sawing, digging, breaking furniture) by loudness, 3 to 8
  tiles, decided on the next update so a shout during one (speech right after its sound) sends none; steps, the voice,
  a cough and the click's noise send none; the sound of an object next to the player that they just swung at or whose
  timed action holds it (a window smashed from the menu or with a weapon: 6 tiles, a door hit); and weapon swings
  (`OnWeaponSwingHitPoint`, shots and blows on the move too). One pulse per 0.5 s (a door's change during that waits
  for the next check), one per source per second. A door's pulse starts just off its line on the player's side, so
  it goes through only if it is open; a window always stops it. Such pulses teach memory as automatic ones do and
  give no XP. Known limit: a door another player opens next to you echoes for you too.
- **Several pulses at once.** `Pulse.layers` replaces `Pulse.sweep`: a player sees up to four pulses, each newer one
  shown inside its own front and the older ones beyond it, held as bright as they were when the next one began and
  gone once covered (to within half a tile). A door's small pulse no longer ends the click's picture. Floors are drawn
  first for all of them, then the rings, then solids, the oldest first. Walls are cut as seen from where the player
  stood, which a sound's pulse keeps apart from its origin.
- **Heard characters stay.** `HeardFigures` (new, pure): a recognized character is one silhouette where it was last
  heard, moved and turned by each new sound with a flash, held 3 s after the last one, then fading over 1.5 s; at most
  16 a player. `SoundRenderer` draws them (a recognized character's sound keeps only its ring); the newer news wins:
  a pulse that caught it later hides the heard one, and one heard after a pulse hides the pulse's.
- **Own silhouette.** `PlayerAvatar` (rewritten) draws the player as the people's white figure with rows instead of
  the `ISUI3DModel` (which stood still in the game and cannot be tinted from Lua): facing as the character faces, a
  walk cycle (`EchoPainter.walkSkeleton`) whose phase follows the distance covered (one cycle per 1.5 tiles walking,
  2.2 running, with a longer swing and a lean), easing in and out over 120 ms; standing when still, sitting on the
  ground, on furniture or in a vehicle. `ModelLayout`, the avatar's settings and its calibration keys are gone.
- `tools/disasm_class.py` decodes `tableswitch` and `lookupswitch`, so listings no longer stop at a switch (a scan of
  every world-sound call site now finds `Callout`, `IsoDoor.WeaponHit`).
- An independent review found no crash-class errors. Fixed after it:
  - **The budget across pulses.** Each pulse used to plan its solids as if it were alone, while one frame draws up
    to four: two large pulses could run the frame out midway through the newest one's solids, losing those nearest
    the camera. Each pulse now keeps its costs by distance (`EchoSolids.costTable`), and every frame plans all of
    them, newest first (its ring, its solids up to its front, then the older ones', then the floors, nearest quads
    first); the hard limit stays a safety net.
  - **Whose object sound.** Any timed action counted: a zombie thumping the window next to a player reading made a
    pulse and hid the sound. Now only an object the player just swung at or whose action holds it is theirs.
  - **Failures.** A pulse that fails to send switches only own-sound pulses off (it could break the player's update);
    a failing speech check is logged; `OnWeaponSwingHitPoint` is guarded like `OnWorldSound`.
  - **Smaller.** A heard character hides the pulse's older silhouette of it for good, not only while it is heard; the
    walk follows real movement in the last 200 ms, so pushing against a wall stands; doors and windows are polled
    only for opening and closing (a smash is a world sound the player makes); tables are not changed while traversed
    (Kahlua); the floor keeps at most 1200 quads.
- Lua tests: 161, up from 130 (new: the floor's quads, order and fade, pulse layers with small pulses, own sounds,
  heard characters, the walk cycle, the renderer's floor, plan and newer news, cost tables, hearing routes the
  player's own sounds).

**V24 the game's own figures (2026-10-19, design D10), awaiting the final test:**
- The owner played D9 (2026-10-19 18:39: 137 pulses, 3 to 10 ms, no mod errors) and found the line figures crude;
  sitting, their figure was drawn over the table, and the car's dashboard did not show. Concepts first, rendered from
  the game's own model files (`concept-d10-*.png`); the owner took all three as shown.
- **Figure frames.** `tools/xmodel.py` reads the game's text `.x` models and animations; `tools/render_figure.py`
  skins the body to a pose, lays the clothes that are textures over the skin, adds the trousers and hair meshes, and
  draws it in the game's isometric camera in black and white with an outline (pure Python: its own PNG reader and
  rasterizer); `tools/gen_figures.py` renders 192 frames (people stand, walk 8, run 8, sit, sit on the ground;
  zombies stand, walk 2, lunge, crawl; eight directions each) into `media/ui/TotalBlindness_Figures.png` (2048×2048,
  0.9 MB) and `FigureFrames.lua` (each frame's place and feet). Found on the way: the model faces -z, and the
  animation keys hold the conjugate rotation of D3DX's convention.
- **Drawing them.** `FigureSprites` (new) picks a frame (who, pose, one of eight directions, the stride's frame) and
  draws it as one textured quad, its feet where the character stands, scaled with the zoom; `LinePainter.image` (new)
  takes UVs from the screen, so a clipped frame still shows its own piece. `EchoPainter` draws people and zombies of
  pulses and sounds so (zombies keep their pose at the click; a weaker echo is a darker figure, never a see-through
  one); animals, and everyone when the texture is missing or quads are off, stay line silhouettes.
- **Own figure.** `PlayerAvatar` shows the game's model walking with the game's own stride (`Config.silhouette`:
  1.2 tiles a walk cycle, 1.7 running, measured from `Bob_Walk` and `Bob_Run`), its frame from the distance covered;
  standing when it has not moved for 200 ms, sitting on furniture or in a car, on the ground.
- **You among the furniture.** After the player's figure, what stands in front of them near them is drawn again over
  it, inside the figure's rectangle: memory first, then the pulses (`MemoryRenderer` and
  `EcholocationRenderer.redrawInFront`, with their own failure switches). Seated, the player counts half a tile nearer
  the camera, so the seat under them stays under them.
- **Dashboard.** Vanilla shows it only to the driver and nothing in it depends on the darkness; the game's own panel
  reads well on black. `DashboardCheck` (new) logs the seat and whether it shows a second after a blind player sits
  down, and asks vanilla to show it again for a driver whose dashboard is hidden. The rest of the HUD is UI drawn after
  the echo; what the game draws in the world (aim outlines, build ghosts) stays black.
- An independent review found no crash-class errors. Fixed after it:
  - **Split-screen hearing.** Drawing again in front of player 0 asked whether *player 1* had heard a zombie (the
    renderer's current player was left from the main pass), so a zombie could vanish from the wrong player's pulse.
  - **A driver hidden by their car.** In a vehicle nothing is drawn again over the player: the car is all around them.
  - **Stale frames.** Pulses and memory are drawn again only if they were drawn whole in the same frame.
  - **Smaller.** No second glow where solids are drawn again; sitting on the ground and on furniture each have their
    own failure switch; the dashboard is not shown again while a gamepad has the inventory open (vanilla hides it).
  - A test also caught a module table used before its declaration (`reset` would have thrown on a new character);
    `luac -l` over the changed modules shows they read only the game's and Lua's own globals.
- Lua tests: 175, up from 161 (new: image quads, frame choice and placement, figures as frames, the stride frame,
  drawing again in front for pulses and memory, in split-screen and only after a whole frame, the dashboard check).
- **After the owner's first look (2026-10-19 20:16: 95 pulses, no mod errors).** «Під деякими углами все одно бачимо
  стару графіку» and zombies «іноді скаче до старого варіку»: the game's Lua takes `%` as Java's remainder (negative
  for a negative left side; docs/game-api.md §8), so every facing north of east picked direction 0 or below, found no
  frame and fell back to the line figure. `FigureSprites.wrap` now wraps directions and frame numbers; a vertical
  edge of a solid took its crease from the wrong face for the same reason (`EchoPainter`). `tools/validate.py` rejects
  a `%` whose left side may go negative, which the tests' Lua 5.1 cannot show. Lua tests: 176.

**V25 your own look and crouching (2026-10-19, design D11), awaiting the final test:**
- The owner asked for crouching to show and for their own character instead of the default one (zombies may stay
  default). Concepts first (`concept-d11-1-crouch.png`, `-2-own-look.png`, rendered from the game's files with
  `render_figure.py`, which now also draws a woman's body, any clothes and bags, hats carried by the head bone and flat
  tones by body region); the owner took all four crouching poses and variant B (clothes with their shapes).
- **Layers.** `tools/gen_looks.py` (new) renders, from the installed game, every layer the look is put together from:
  the body in fifteen parts (head, torso, hips, the limbs left and right), sixteen clothing classes and six hats per
  sex (each the game's own mesh: trousers, shorts, a coverall, a sweater, a hoodie, a hood up, a jacket, a padded
  jacket, a long coat, a vest, an apron, a poncho, four bags; caps, a reversed cap, brimmed hats, helmets, full helmets,
  beanies), fifteen hair shapes and nine beards, in ten poses (standing, walking, running, sitting, on the ground,
  crouched still, sneaking, low by a wall still and moving, running crouched) and five facings (three more as mirror
  images, half a stride on; one-sided bags in all eight), lit without colour, each layer only where the body does not
  hide it and drawn against the body without the parts the game hides under it (`m_Masks`: a mesh is often thinner
  than the body, which showed through), with its halo at half size. 70 textures in `media/ui/TotalBlindness/Look/`
  (15 MB; a dressed player loads about 35 MB of them), `LookFrames.lua` and `LookData.lua` (1049 clothing items by
  name, the models for others, hair styles with the style worn under each hat category, beards, skins). Items map to
  classes by words in their model's name; small things (glasses, jewellery, pads, gloves, masks) are left out.
  `--check` puts a look together from the generated files the way the mod does and matched the direct render in every
  pose tried, mirrored facings included.
- **Drawing.** `PlayerLook` (new) reads the body, skin, hair, beard and worn items from the game (again on
  `OnClothingUpdated` and every 2 s; an item that fails to read is left out) and composes the layers back to front with
  tones (a texture's mean colour times the item's tint, lifted so dark clothes read on black); textures on the body
  (T-shirts, dresses, shoes) tone the regions they cover, a later one over an earlier; a hat's category picks the hair
  under it, a hood or a balaclava hides it. `LookSprites` (new) loads each layer on first use and draws every halo
  white, every layer a pixel aside in black, then every layer in its tone, so the whole figure has one outline.
- **Crouching.** `PlayerAvatar` reads `isSneaking` and `isNearWallCrouching` (no vanilla Lua caller, guarded) and picks
  the pose and stride (`Config.silhouette`: sneaking 0.96 tiles a cycle, low 0.81, running crouched 1.37, measured
  from the game's animations); until the look's textures load it draws the default person (upright when crouched).
- An independent review confirmed the frame order, the mirroring and the guards. Fixed after it:
  - **Masks.** 34 masks (gas masks, bandana and hockey masks, shemaghs) have the hat category `nobeard`: it hid
    nothing, so a beard showed through a gas mask, and it took a cap's place, so long hair showed in full over the
    cap. It now hides the beard only.
  - **Style names** compare without case, as the game's own screens compare them.
  - **Failures** were for the session and for every player: now a failed read gives that player the default figure
    for five seconds, then it is tried again; putting the look together is guarded too.
  - **Bags** went behind the body unless its back was to the camera: now the generator decides, per bag and facing,
    whether it hangs in front of the body (its mesh nearer the camera along the ground than the body's), so a
    shoulder bag on the camera's side shows in front.
  - A layer whose texture size cannot be read is no longer taken as loaded.
- Lua tests: 196 (new: frames for every pose and facing, mirrored facings, the three drawing passes, flipped frames,
  waiting for textures, the look's composition, hats, masks and hair, bags by facing, tints, unknown items, style
  names, re-reading on a change, failures and retries, crouching gaits). Python: the generator's masks, classes, hair
  and packing.

**V26 sharp figures up close (2026-10-20, design D12), awaiting the final test:**
- The owner saw D11 in the game (no mod errors): «трохи шакально». Up close the frames, made for zoom 1, were stretched
  about 2.2 times, with stepped edges and a flat face; the game's texture compression (on by default, off on the
  owner's machine) would also have cut them into blocks. A concept at the owner's zoom (`concept-d12-sharper.png`);
  the owner took variant 2 for their own look and for zombies and people.
- **Twice as fine, smoothed.** `render_figure.render` takes `res` (frame pixels per zoom-1 pixel) and `ss` (drawn that
  many times finer and averaged); its outline is now stamped from the figure's edge only, fast on big canvases.
  `gen_figures.py` renders at 2x and 3x3 into a texture per set (`TotalBlindness_Figures_person.png` 4096x2048,
  `_zombie.png` 2048x1024; under a minute on all cores); `gen_looks.py` likewise, each body pixel going whole to the
  part covering most of it with the whole body's coverage, so the outline is smooth and the parts meet without seams;
  the face's eyes, brows and mouth come from the skin's texture, folds and seams from the clothes' textures (stronger
  than before). A group of layers needing more than 4096x2048 (the body's parts) goes into two textures. 72 textures,
  64 MB on disk (from 15); a dressed player's look about 140 MB of video memory, the people's and zombies' frames 40 MB
  (from 16).
- **Poses held still face all eight ways** in every layer (a mirror image would put the other knee down); strides keep
  five facings and mirror three. `LookSprites.frameIndex` and the generator's frame order follow it; `--check` puts
  looks together from the textures as the mod does and matched the direct renders, the mirrored strides included (a
  crouched walk's mirror is a little different: the game's sneaking stride is not symmetric).
- **Uncompressed.** `FigureSprites` loads every figure and look texture with `Texture.getSharedTexture(path, 0)`
  (`getTexture` if that fails, logged once); the dark gap of the look scales with the frames.
- Lua tests: 197 (new: per-set textures, loading uncompressed and falling back, frames for held poses in every
  facing, finer frames at zoom 1).
- **Other floors (2026-10-20, design D13).** The owner: zombies upstairs or downstairs showed «перед носом, наче біля
  тебе». `Hearing` measured distances across the floor only, so a zombie a floor up was heard as a neighbour and drawn
  a level up, which the isometric view puts by the player. `Projection.floorOf` (new) gives a height's floor; hearing
  keeps zombies and world sounds of the player's floor, `SoundRenderer` draws only their rings and silhouettes, and
  `EcholocationRenderer` only that floor's pulses (a newer pulse elsewhere no longer hides part of one here) and live
  figures still on it. Lua tests: 202.

**V27 swings, weapons in hand, zombies lying (2026-10-20, design D14), awaiting the final test:**
- The owner: «немає анімації удару, я не розумію коли я бью», and lying zombies stood. A concept
  (`concept-d14-combat.png`); the owner took B, the swing with the weapon in hand, «але коли немає зброї повинна бути
  анімація пихання», and the lying zombies as shown.
- **Swings.** `gen_looks.py` renders eight more poses for every layer, three frames each, from the game's own
  animations as its animation set picks them by the variable `Weapon` (one-handed, knife, two-handed, spear, heavy,
  handgun, rifle) and the shove (`Bob_Shove`). They are not cycles: a mirrored facing shows the same moment, flipped
  (`LookFrames.poses` now says which poses are strides). `PlayerAvatar` starts a swing on `OnWeaponSwing` (read from
  the bytecode: `SwipeStatePlayer` triggers it; no vanilla Lua listens), its pose by `getVariableString("Weapon")` and
  `getVariableBoolean("bDoShove")` (nothing held, or shoving: the shove), and shows its frames over 250 to 900 ms.
- **The weapon in hand.** Seven of the game's own weapons (a pipe, a hunting knife, a baseball bat, a fire axe, a
  crafted spear, an M9, a hunting rifle) render as layers carried by the right hand's prop bone `Bip01_Prop1`, shaded
  only; `PlayerLook` adds the one the `Weapon` variable names, over the rest, and reads the look again on
  `OnEquipPrimary`.
- **Lying zombies.** `gen_figures.py` renders `Zombie_Idle_FloorOnBack` and `_FloorOnFront` (a larger canvas, so one
  lying towards the camera is not cut off; the zombie texture grew to 2048x2048); `EcholocationScan` has characters on
  the floor (`isOnFloor`) lie on their back or front (`isFallOnFront`, in `pcall`), so pulses and heard figures show
  them so; a person lying shows sitting on the ground.
- **Every facing its own swing.** `--check` against `--preview` showed a mirrored facing holding the bat in the left
  hand and swinging another way: swings now render all eight facings in every layer (as poses held still do), and the
  weapons all eight in every pose, each with only its own swing and the shove (the rest of its frames empty, so they
  take no texture). `LookSprites.frameIndex` mirrors strides only. After that the swings, shoves and poses held still
  put together from the textures match the direct renders pixel for pixel, the formerly mirrored facings included.
- **Textures as full as they go.** A group's frames (a layer's, or the body's parts') fill as many 4096 x 2048
  textures as they need, each as full as it goes (shelves, each frame on the first with room), and the rest the
  smallest power of two that holds it; each frame names its texture in `LookFrames.lua` (`textures`; per layer its
  list), so no texture is bigger than 4096 x 2048 (before: four for the body at half full, and 4096 x 4096 for a
  boiler suit or a poncho). Frames keep a pixel off the right and bottom edges, as the textures wrap round
  (`GL_REPEAT` without flag 32 [bytecode]). `--cache` keeps the rendered frames to pack again without rendering.
  112 layers in 101 textures, 122 MB on disk; a dressed player's look 165-200 MB of video memory (the woman of the
  concept 164, with a bat 180, the man with a backpack and a cap 198); the package 128 MB; about an hour on 10 cores.
- Lua tests: 209 (new: swings and shoves, the weapon in the look, lying zombies, every facing its own swing, a layer's
  frames over several textures).

**V28 zombies that reel and fall, a running engine (2026-10-21, design D15), awaiting the final test:**
- The owner, after playing D14: a zombie that falls or reels back from a blow «його анімація не змінюється, хоча по
  логіці він має пустити ехо від себе»; and in a car with the engine started «від заведенної машини постійно має йти
  ехо ... але щоб не було абьюзу, треба різати круг обзору, наче втрачається фокус». Concepts
  (`concept-d15-1-zombie-hit.png`, `concept-d15-2-car-engine.png`, made with `renderPulses`, several pulses at once);
  the owner took the first variant for the zombies and 4 tiles for the car.
- **Reeling and falling.** `gen_figures.py` renders two more zombie poses, `stagger` (`Zombie_StaggerBack` at 0.15)
  and `fall` (`Zombie_Death` at 0.3), with the root pinned (`render_figure.pinned`): these clips carry the body back
  (0.63 and 1.04 units), and the game moves the zombie by that. The zombie texture stays 2048x2048; the people's is
  unchanged to the byte. `EcholocationScan.reaction` reads `getCurrentState()` against `StaggerBackState` and
  `ZombieFallDownState` (exposed; vanilla compares states so), in `pcall`; on the floor a zombie lies whatever its
  state.
- **Echoes from the zombie.** `ZombieReactions` checks the zombies the player hears every 0.1 s: one starting to reel
  back or go down sends a pulse from itself (2 tiles), one hitting the floor straight after another (3 tiles); the
  nearest per check, the others at the next. A zombie the blow killed is still an `IsoZombie` as it falls: the pulse
  names it as its source, and `EcholocationScan.capture` catches it though the scan leaves the dead out.
- **The engine.** `EngineEcho` sends a pulse from the car the player sits in while its engine runs, every 0.5 s
  standing down to 0.25 s from 40 km/h, reaching half the car's length plus `EchoEngineRadius` (new sandbox option,
  4; EN and UA texts) and never past the player's own range; no noise, no experience. `EngineEcho.limit` cuts the
  click (`EcholocationController`) and the echoes of the player's own sounds (`OwnSounds`) in that car the same way.
- **Your car goes with you.** Pulses leave out the car the player sits in (`EcholocationScan`); `PlayerAvatar` draws it
  where it is every frame, under their figure, as a fresh echo of it (its failure switches off only the car).
- **After an independent review:** a zombie's pulse waits its turn (a second at most) instead of being lost when its
  state moves on, and a waiting reel becomes the thud if it lands meanwhile; a fall quicker than a check still thuds
  (standing, then on the floor); the engine's pulses are `background` and make room first, so they never push a click's
  or a zombie's picture out of the four shown; the engine's pulses and the cut fail apart (a broken pulse never lifts
  the cut); a car's door sends a pulse as the player gets in (the car leaves the pictures it stood in,
  `EcholocationRenderer.forgetVehicle`) and out (it shows where it stands); people in a car show sitting, and those in
  the player's own car are left out of their pulses and drawn with the car; the car's solids are built again only
  when it moved. A killed zombie's way down was checked: every zombie action state goes to `falldown` on `bDead`.
  Left as they are: the engine's pulses teach memory as automatic pulses do (no more than automatic mode outside), and
  the zombies are found through the cell's list as `Hearing` does (vanilla Lua never calls `getZombieList`).
- The new frames match the direct render pixel for pixel (`stagger` and `fall`, three facings checked).
- **The pause between clicks** (2026-10-22, the owner: «давай зробимо як окреме налаштування, але за замовчуванням
  зробимо 0.8 с»): 1.2 s in code (`Config.click.cooldownMs`) became the sandbox option `EchoClickCooldown` (0.3-10 s,
  0.8 by default), counted from the last click of either kind, the gamepad wheel's too. In multiplayer the server
  granted XP at most once a second, which would have dropped every fourth or fifth click's: it now grants each kind
  apart, a click's about as often as the pause allows and an automatic pulse's as `EchoAutoMinInterval` does (three
  quarters of either, as commands bunch up on the way). 27 sandbox options (`EchoEngineRadius` and this one new);
  README and the Workshop text say so.
- Lua tests: 236 (new: what reeling, falling and landing send and from where, the nearest first, waiting turns, quick
  falls, out of hearing or on another floor, poses, a zombie killed as it falls, the engine's pace, radius, limit and
  failures, a shot from a running car, car doors, passengers, pulses making room, a car leaving the pictures, the
  pause between clicks and the server's grants by kind).

**V29 poles, bushes, stones, trash (2026-10-23, design D16), awaiting the final test:**
- The owner: poles and bushes never showed, trash showed as bins and stones as blocks. The cause: the echo knew furniture
  only by words in a tile's name, anything else only when solid. A concept (`concept-d16-street.png`, a street scene in
  `echo-concept.html`); the owner took trash as a low heap and the rest as shown.
- **Telling them apart** (`ObjectKinds.named`, `pole`, `flatRock`, `debris`; `GeometryScanner.furnitureOfObject` reads
  only as far as needed: unnamed vegetation stops after two flags, the commonest object being grass). Checked by running
  the mod's own classification over all 33482 tiles of the installed game: 129 low and 14 tall bushes, 79 tall poles,
  28 signs and 32 short posts, 16 large, 20 medium (with build 42's flint and limestone boulders) and 8 flat stones, 90
  trash tiles (13 of them what cars knock down) and 32 graves; that run moved a barber's pole (a wall object) and the
  knocked-down stop signs out of the poles, and damaged fences (on an edge) never became posts.
- **Their shapes** (`EchoSolids`): thin hexagonal posts with a head, a plate or a cap; bushes as crowns on the ground
  (`rise`: rounder than a tree's); a boulder one stone in three tiers over all its squares, built once whichever of
  them the wave reaches; trash two low heaps; graves a slab. Memory keeps poles, bushes, rocks and graves (codes
  28-31) and never trash, so the crates it remembered where trash lies fade.
- Lua tests: 245 (new: names and flags, a damaged fence, a barber's pole, knocked-down signs, the four outdoor shapes,
  a boulder once, memory without trash).

**V30 what you hold, the stomp, strikes at the floor (2026-11-02, design D17), awaiting the final test:**
- The owner: «навіть сокира показується як нож», no animation stomping a zombie lying down, and an error in the log
  «до цього теж таке було». The error, in console.txt on 2026-10-25, 10-29 and 11-01: `MemoryMap` called `next()`,
  which the game's Lua lacks (Kahlua's BaseLib, TableLib and the game's `stdlib.lua` define none [bytecode]); the first
  contradicted memory threw and switched spatial memory off for the session. It now walks the table with `pairs`;
  `validate.py` rejects calls to what Kahlua lacks and `tests/lua/run.lua` removes those globals, so such a call fails
  in the tests as in the game.
- A concept (`concept-d17-hands-stomp.png`, layout `d17combat`); the owner: «~30 класів форм», «Ногою + удар зброєю
  вниз».
- **What you hold** (`gen_looks.WEAPONS`, `WEAPON_RULES`; `LookData.weaponModels`, 448 models): 31 classes, each one of
  the game's own weapons; `PlayerLook.weaponClass` takes the held item's model (`getStaticModel`), else the game's
  `Weapon` variable (another mod's weapon). A class's layer has its items' swings and strikes at the floor, the shove
  and the stomp (`weapon_swings`).
- **The stomp and strikes at the floor** (`ATTACKS`: `Bob_AttackFloorStamp`, `Bob_AttackFloor1Hand`, `...Stab`, `...Bat`,
  `...Spear`, `...2H_Heavy`, frames at 0.2 / 0.45 / 0.65 of the clip, the stomp at 0.2 / 0.36 / 0.55): `PlayerAvatar`
  reads `isStompAnim` and `AimFloorAnim` over the swing's first 200 ms (the game sets them after `OnWeaponSwing`
  [bytecode]); a gun still shoots. The strikes at the floor render on a frame 40 px taller below the feet.
- **Checked:** frames put together from the textures match the direct render pixel for pixel for the new weapons and
  every new swing (a stride's mirrored facings differ by design); the classes over all of the game's weapon models
  (tests: a hand axe, a fire axe, a wood axe, a machete, a pan, a pickaxe's handle...).
- **Cost:** 160 layers in 179 textures, 188 MB on disk (D14: 122 MB); a dressed player holding an axe about 280 MB of
  textures in video memory (D14: 164-198 MB), the body alone 112 MB; the full render 87 minutes on 10 cores.
- Lua tests: 247 (new: the class of what is held, the stomp and strikes at the floor).


**V31 the second serum always works (2026-11-02, design D18), awaiting the final test:**
- The owner, after the first test with the test-save kit: three serums injected, still blind (10 % an injection, so
  three failures are 73 % likely). They took a guarantee over a higher chance: «давай гарантію». A world-wide
  variant (the world's last serum always works) was built on a misreading and reverted; the owner: «у кожного свій
  рахунок, але на світ флакони два тільки».
- **The roll** (`Serum.chanceFor`, `Serum.treat`): `SerumSuccessChance` 25 % (was 10 %), and from the character's
  `SerumGuaranteedAfter`-th injection (new sandbox option, 2; 0 switches it off) the chance is 1. Injections count per
  account and character name in world ModData (`serumTries`), where the treatment runs (the server in multiplayer).
  The log line names the injection: `serum used by player … (injection N, chance …)`. 28 sandbox options.
- **Test-save kit** (`tools/testkit/TotalBlindnessTestKit`, [testing.md](testing.md#test-save)): a helper mod for
  test saves only, never packaged: named bags of test items on the first load, and a right-click menu for
  Echolocation's level, zombies, a car, god mode, a serum and its injection count, and the sandbox options the steps
  switch, changed at once (the debug menu's sandbox editor reaches `SandboxVars` only after a reload [bytecode:
  `SandboxOptions.set`]). On in the owner's Sandbox save since 2026-11-02.
- Lua tests: 249 (new: the guaranteed injection; injections counted per character, never for someone who can see).


**V32 stage 1, the state of each eye (2026-12-24, design D19), awaiting the owner's check in the game:**
- `Eyes` (shared) reads and changes each eye: healthy, blind or lost, kept as one of four hidden traits, so the game
  saves and syncs them with the character. `BlindnessManager.isActive` is now the trait **or** both eyes out, so every
  module goes blind, and sees again, without knowing why. The serum and the surgery act on blind eyes only.
- Shown as trait icons in the character panel and as lines under Head in the health panel (`HealthPanelEyes`), in the
  mod's language. Nothing in the game takes an eye yet, and one eye out changes nothing in the picture until stage 2.
- The test kit's **Eyes** menu sets any state ([testing.md](testing.md#t5-the-eyes-v32-stage-1)).

**V32 stages 3 and 5, the causes and the transplant (2026-12-24, design D19), awaiting the owner's check in the game:**
- `EyeHazards` decides what costs an eye and `EyeHazardEvents` feeds it the game's events. A zombie's or a blade's wound
  counts only on the head; the chances, both eyes at once and the protection are world settings.
- `Transplant`, `HarvestEyeAction`, `SurgeryLoot`: the enucleation spoon, the eye container, two eye items, the operation
  (the eye surgery's timed action with a side). `LootLists` is the walk through the loot lists, taken out of `BrailleLoot`.
- `EyeSurgeryAction`: `new()`'s first parameter is now `character`. A multiplayer server gets a timed action's fields by
  the parameters' names, and there was no field `surgeon`, so the operation could not have been rebuilt there.
- The test kit's **Total Blindness scenarios** play all of it ([testing.md](testing.md#t6-losing-sight-and-getting-it-back-v32-stages-3-and-5)).
- Not in this stage: wounds and falls on a dedicated server. `EyeHazardEvents` watches only a player of this computer, and
  a dedicated server has none: stage 6.

**V32 stage 2, one-eyed sight (2026-12-24, design D19, look B "dark side"), awaiting the owner's check in the game:**
- `BlindSide` (shared, pure geometry) says which side is out and how dark each direction is. It knows nothing of the
  screen, so another way of showing the world (a first-person view) can use it.
- `OneEyedSight` draws the dark as a fan of about 140 black quads over the world (`WorldLayer`), and in `OnTick` takes the
  zombies on that side out of the picture (`setAlphaAndTarget`). If drawing fails, it logs once and hides nobody.
- `LinePainter.fade` is new: a quad fading along its length, by the texture `TotalBlindness_Fade.png`.
- Checked outside the game: the module's own quads drawn over the concept scene for both eyes and three look directions.
- Checked in the running game through `tools/pzbridge` (2026-12-24): the dark is on the right side for both eyes, follows
  the look, and zombies on it vanish without a flicker.

**V32 stage 4, the infected eye (2026-12-24, design D19), played through the bridge:**
- `EyeInfection` (shared): an infected head wound may reach an eye, the infection grows by `Events.EveryTenMinutes`, drops
  hold it, antibiotics (`getReduceInfectionPower`) take it back. That an eye is infected is a hidden trait per side
  (`Eyes.setInfected`); how far it is and when the drops end are in world ModData under the character, as the serum's count.
- `EyeDrops` item, `EyeDropsAction`, `EyeDropsMenu` (greyed out when they would be wasted), `EyeDropsLoot`. The health
  panel says which way it goes: getting worse, held back by the drops, healing.
- World settings `EyeInfectionChance` (0.5 a day) and `EyeInfectionDays` (3). 42 sandbox options.
- Two scenes in the test kit, and "infected" in its Eyes menu. Lua tests: `test_eye_infection` (10).
- Runs on a server too: stage 6.

**V32 stage 6, multiplayer and the public docs (2026-12-24, design D19), played through the bridge by two players on a
local dedicated server:**
- The server decides everything about the eyes. `EyeHazardEvents` watches every player's wounds there on its own tick; a
  fall, which only the player's client sees, comes as a command, at most one in 3 seconds, and the server looks at the
  ground itself.
- `EyesServer` tells every client each player's eyes, how an infection goes and until when the drops work; `ServerNews` takes it. The game itself
  gives a client no traits of other players, so in 0.9.1 the option "Eye surgery on..." never appeared on a server for
  someone blind since creation.
- `Notice` sends a message as a key, so each player reads it in their own language and not the server's.
- Two faults that only two real players showed: what a newcomer asks on entering is lost, so they did not know the eyes of
  those already there (now they ask until answered); and any nudge by a car rolled the whole chance, over a lying body
  every tick (now the impact has to do 1 of the game's 10 damage, about 20 km/h).
- A review of the code found two more: a client did not know that its drops still work, so the menu let a player waste
  the next dose; and nothing limited how often a client may ask for everybody's eyes (now one answer a second).
- Lua tests: `test_eyes_multiplayer` (8).
- Public docs: the README and the Steam description in both languages, a guide page
  [Losing sight](guide/losing-sight.md), 42 options in [Settings](guide/settings.md), the changelog, and a warning not to
  switch the mod off in a world whose character has its traits.

**`tools/pzbridge` (2026-12-24):** Claude run the game by itself, off the screen, in a folder of its own, and drives it
from the terminal or as an MCP server ([README](../tools/pzbridge/README.md)). All 13 scenes of the test kit were played
that way. It found one fault, in the test kit and not in the mod: the people of the scenes were invisible in single
player and could hide the player's own figure. The kit now draws and dresses them.

**Played by Claude instead of the owner (2026-12-24, the owner's wish):** T5, T6 and T7 whole, with old saves, protection,
chances, buildings, stairs, a car and zooms ([testing.md](testing.md)). Three faults in the mod, all in `EyeHazards`, found
and fixed: boxing headgear counted as a closed helmet, a gas mask without its filter as nothing, and a fall took the eye in
the air (0.7 s; the face is on the ground after 1.1 s). The bridge can film now, and the screenshots S9, S11-S13 and the
trailer of this update were made with it ([release-media.md](release-media.md)). Seen in the films and left as it is: the
own figure of a blind character who falls stands or strides, for its frames have no fall.
