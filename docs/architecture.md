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
├── Contents/mods/TotalBlindness/   the mod (tools/package.py builds the Workshop item from it)
│   ├── common/                     shared heavy assets; loaded first (empty for now)
│   └── 42/                         Build 42 version folder; overrides common/
│       ├── mod.info, poster.png
│       └── media/
│           ├── registries.lua      trait ids; the game runs it before all Lua and scripts
│           ├── scripts/            trait definition, braille books, serum, sounds
│           ├── ui/Traits/          trait icon
│           ├── textures/           item icons (Item_TotalBlindness_OpticNerveSerum.png)
│           └── lua/
│               ├── shared/TotalBlindness/   model + logic usable on client and server
│               ├── shared/Translate/EN/, UA/ texts in English and Ukrainian (UA mirrors EN key for key)
│               └── client/TotalBlindness/   wiring, darkness, detection, rendering
├── docs/                           design, API evidence, phases, how-tos
├── tools/                          validate.py, package.py, generators (gen_figures.py: figure frames from the game's
│                                   models via xmodel.py, render_figure.py; gen_looks.py: the layers of the player's
│                                   own look), check_shaders.py, disasm_class.py; pzbridge/: runs the game for tests
├── build/                          (git-ignored) package.py output: TotalBlindness/ and TotalBlindness.zip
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
| `BlindnessManager` | shared | The **only** answer to "is this player blind?": the trait, or both eyes out (`Eyes`) | ✅ Phase 3 |
| `Eyes` | shared | Each eye's state (healthy, blind, lost, and whether a healthy one is infected; design D19), kept as hidden traits; the only module that changes them, and what the serum and the surgery act on | ✅ V32 |
| `BlindSide` | shared | What a character with one eye out doesn't see (design D19): which side, and how dark each direction from the gaze is. Pure geometry, apart from drawing | ✅ V32 |
| `OneEyedSight` | client | Draws the blind eye's side dark over the world and hides the zombies in it (`OnTick`) | ✅ V32 |
| `EyeHazards` | shared | What costs a character an eye (design D19): the chances, the protection of masks and glasses, which eye and how badly | ✅ V32 |
| `EyeHazardEvents` | server | Feeds `EyeHazards` the game's events: wounds of the head, falls, blades, cars, poison. On a server it watches every player (`OnTick`); a fall, which only the player's own client sees, comes as the command `eyeFall` | ✅ V32 |
| `EyesServer` | server | Multiplayer: tells every client each player's eyes, how an infection goes and until when the drops work (command `eyes`), and a newcomer everybody's (`eyesAsk`, at most once a second) | ✅ V32 |
| `ServerNews` | client | Multiplayer: takes what the server tells: other players' eyes, for `Eyes`, and the messages of `Notice` | ✅ V32 |
| `Notice` | shared | A line above a character's head from code that may run on a server: sent as a key, so each player reads it in their own language | ✅ V32 |
| `EyeInfection` | shared | An infected eye (design D19): how it starts, grows, is held by drops and cured by antibiotics. World ModData, where the game keeps the character | ✅ V32 |
| `EyeDropsAction` | shared | The timed action of putting in eye drops | ✅ V32 |
| `EyeDropsMenu` | client | "Put in eye drops" in the inventory menu, or why not | ✅ V32 |
| `EyeDropsLoot` | server | Eye drops next to vitamins | ✅ V32 |
| `Transplant` | shared | Eyes from zombies' bodies and the operation that gives one to a patient (design D19) | ✅ V32 |
| `HarvestEyeAction` | shared | The timed action of cutting an eye out | ✅ V32 |
| `LootLists` | server | Adds the mod's items to vanilla's loot lists next to the items they belong with | ✅ V32 |
| `SurgeryLoot` | server | The enucleation spoon and the eye container next to scalpels | ✅ V32 |
| `TraitSetup` | shared | Boot-time trait tweaks: makes our script's exclusions mutual (character creation only checks one direction) | ✅ Phase 3 |
| `Main` | client | Subscribes to game events and calls modules. No logic of its own | ✅ Phase 2 |
| `Darkness` | client | Blind baseline per player: the world painted black by the screen shader (`ScanShader`), held every frame; keeps foraging search mode off | ✅ v2, V18 |
| `PlayerAvatar` | client | The player's own body over the darkness (design D9-D11): their own look in black and white with a white outline (`PlayerLook`, `LookSprites`; the default person from `FigureSprites` until it loads), facing as they face, walking, running and sneaking (crouched, low by a wall, running crouched) frame by frame with the distance covered, swinging what it holds or shoving (`OnWeaponSwing`, design D14), at a zombie lying at the feet stomping or striking down at the floor (`isStompAnim`, `AimFloorAnim` read over the swing's first 200 ms, design D17), standing, sitting on furniture, in a car or on the ground (the echo's silhouette when frames cannot be had); in a car, the car under them where it is now with whoever sits with them (design D15; its solids built again only when it moved); drawn last in `WorldLayer`, then what stands in front of them near them is drawn again over them (`MemoryRenderer` and `EcholocationRenderer.redrawInFront`) | ✅ Phase 4, V23-V25, V28 |
| `PlayerLook` | client | The player's own look (design D11): reads the body, skin, hair, beard and worn items from the game (again on `OnClothingUpdated` and every 2 s; after a failure that player's figure is the default one for 5 s) and puts them together for a facing as layers back to front with their tones (`compose` is pure): clothes that are meshes as their class, hiding the body parts the game hides under them, a bag behind the body except in the facings where it hangs in front; clothes that are textures toning the body regions they cover; the hair under a hat as the game's alternate, a mask hiding the beard; what the right hand holds as its own model's class of 31 (`getStaticModel`, design D17), else by the game's `Weapon` variable | ✅ V25, V27, V30 |
| `LookSprites` | client | Draws a look from its layers: loads each layer's textures on demand (a layer's own, or the several its frames fill; the body's parts share theirs), picks its frame (pose, facing, stride; a stride's three facings as mirror images half a stride on, poses held still and swings in all eight), and draws every halo white, every layer a pixel aside in black, then every layer in its tone, so the figure has one outline | ✅ V25, V27 |
| `LookFrames`, `LookData` | client | Generated (`tools/gen_looks.py`): each layer's texture (`media/ui/TotalBlindness/Look/`) and frames; the clothing items, hair styles, beards, skins and classes the look is chosen from | ✅ V25 |
| `FigureSprites` | client | Figures as frames of the game's own models (design D10, D12): picks a frame by person or zombie, pose, one of eight directions and the stride's frame, and draws it as one textured quad from its set's texture with its feet where the character stands, scaled with the zoom; loads textures uncompressed (also for `LookSprites`) | ✅ V24, V26 |
| `FigureFrames` | client | Generated (`tools/gen_figures.py`): each set's texture (`media/ui/TotalBlindness_Figures_person.png`, `_zombie.png`), where each frame lies in it and where its feet are; zombies also lie, reel back and go down (clips that travel are rendered with the root pinned) | ✅ V24, V26, V27, V28 |
| `DashboardCheck` | client | A second after a blind player takes a seat in a vehicle, logs the seat and whether the dashboard shows, and asks vanilla to show it again for a driver whose dashboard is hidden | ✅ V24 |
| `PlayerOptions` | client | Mod options: the mod's language, echolocation key (Z; a key saved by 0.9.0 or older is taken over, its default K is not), automatic mode and interval | ✅ v2, 0.9, 0.9.1 |
| `Lang` | shared | The mod's language (English or Ukrainian; by default the game's) and `Lang.text`, the mod's `getText` | ✅ 0.9 |
| `Strings` | shared | Generated (`tools/gen_strings.py`): the mod's texts in both languages, copied from `Translate/` | ✅ 0.9 |
| `HealthPanelEyes` | client | Lines for a blind, lost or infected eye under Head in vanilla's health panel (design D19) | ✅ V32 |
| `LanguageHooks` | client | Item, audiobook, trait and skill names and the mod list's description in the mod's language | ✅ 0.9 |
| `Settings` | shared | Sandbox options (`SandboxVars.TotalBlindness.*`) with defaults | ✅ v2 |
| `EcholocationSkill` | shared | Native perk `Echolocation` (`media/perks.txt`): level, range curve, XP per pulse (automatic penalty) | ✅ v2 |
| `EcholocationController` | client | Manual (key, or the gamepad wheel, after the server's pause from the last click of either kind: `EchoClickCooldown`, 0.8 s) and automatic pulses: click sound, zombie-audible noise, a wave from the player (`EchoPulse`; no further than a running engine's, `EngineEcho.limit`), XP. Automatic mode per local player: the mod option by default, switchable per player on the wheel | ✅ v2, V28 |
| `EchoPulse` | client | Sends one wave and shows what it reaches: snapshot (`EcholocationScan`), renderer, spatial memory; from the player (the click), from where a sound was made (`OwnSounds`), from a zombie reeling, falling or landing (`ZombieReactions`, which it always catches) or from a running car (`EngineEcho`) | ✅ V23, V28 |
| `ZombieReactions` | client | Echoes of zombies the player hears (Hearing's range, their floor) reeling back, going down and hitting the floor (design D15): checked every 0.1 s by their state (`EcholocationScan.reaction`); one pulse per check, the nearest, from the zombie (2 tiles, landing 3); the others wait their turn a second at most (a thud replaces a waiting reel); a flinch, getting up or a zombie found lying send none | ✅ V28 |
| `EngineEcho` | client | The running engine of the car a blind player sits in (design D15): a pulse from the car every 0.5 s standing, down to 0.25 s from 40 km/h, reaching `EchoEngineRadius` tiles past its body (4) and never past the player's own range, marked `background` (the first to make room); `limit` cuts every other pulse of theirs in that car the same way; the pulses and the cut fail apart | ✅ V28 |
| `OwnSounds` | client | Echoes of the player's own sounds (design D9): doors and windows next to them that open or close (checked a few times a second), world sounds whose source is the player standing in a timed action (not steps or the voice; a sound followed by speech is a shout), sounds of an object next to them that they just swung at or their action is on, and weapon swings (`OnWeaponSwingHitPoint`), and a car's door as they get in or out (getting in, the car leaves the pictures it stood in: `EcholocationRenderer.forgetVehicle`); each sends a pulse from where it was made, as far as it is loud (in a running car no further than its echoes) | ✅ V23, V28 |
| `JoypadEcho` | client | Gamepad echolocation: "Echolocation click" and "Automatic echolocation: turn on/off" on vanilla's D-pad right wheel (`ISDPadWheels.onDisplayRight`) for blind players | ✅ V14 |
| `SeatKey` | client | The click key and the game's seat key, both Z: in a car the press is the game's, on foot it clicks and `ISVehicleMenu.onShowSeatUI` stays closed for a blind player (still open to the car's own menu) | ✅ 0.9.1 |
| `EcholocationScan` | client | Captures a snapshot as data from the player or from a given origin (who perceives it is kept apart, for cuts): structure with furniture kinds, door states and stair parts (`GeometryScanner`), up to 12 characters with pose, facing and size (and the set of them; the character whose sound sent the pulse always, even dead as it falls), vehicles' footprints but the player's own car's, the floor's quads (`EchoFloor`); `character()` builds a character's record for pulses and sounds; `reaction()` reads whether a zombie reels or falls | ✅ v2, V17, V23, V28 |
| `EchoFloor` | client | Pure: the squares a wave reached → the floor's quads, nearest first (a row's squares at about the same distance merged, eight at most; 1200 quads at most), how many a front has passed, how the floor fades towards the edge of the range | ✅ V23 |
| `Pulse` | shared | Pure pulse timeline: front, hold, fade, ring strength (rings dissipate before the front stops); the layers of a player's pulses (each newer one shows inside its front, older ones held and gone once covered) | ✅ v2, V23 |
| `ObjectKinds` | shared | Pure: furniture category from a tile's names (table, seat, couch, bed, counter, tall, shelf, appliance, fixture, crate) and how each is drawn; outside (design D16) poles, bushes, rocks, trash on the ground and graves, from their names (`named`) and, for what has none, the decisions on its flags (`pole`, `flatRock`, `debris`) | ✅ V17, V29 |
| `EchoShapes` | client | Pure: a snapshot → the abstract shapes a blind player perceives (wall and fence runs, doorways, windows, boxes by kind, trees, stairs, vehicles, figures), nearest first; which planes face the camera; the parts of a run inside a front | ✅ V17 |
| `EchoSolids` | client | Pure: shapes → the solids of look G (design D8): a slab per wall tile, doorways, windows with a pane, fences, barricades, furniture by kind and facing (thin posts, bushes as crowns on the ground, a boulder as one rounded stone, trash as two low heaps, graves as slabs), trunks under crowns, steps, a vehicle's body and glass cabin, character silhouettes; the faces the camera sees, back-to-front order, what is cut low on the camera's side (decided while drawing), each one's cost for the frame budget | ✅ V22 |
| `EchoPainter` | client | Draws look G in one player's projection: solids back to front as black faces carrying level rows (one textured quad a face) with thin outlines and a soft glow; details cut into the rows; people and zombies as the game's own models in black and white, outlined white or red, darker as the echo weakens (`FigureSprites`), animals (and everyone without frames) as solid silhouettes with rows; crowns, panes, wheels; the floor's rows; the front's ring only over squares the wave reached, with ripples; room for text above the player's head. Pulses, sounds, memory and the player's own figure all use it | ✅ V18, V22, V23, V24 |
| `EcholocationRenderer` | client | Draws each blind player's pulses in their own viewport, up to four at once (`Pulse.layers`): each frame plans the budget, newest pulse first (ring, solids up to its front, then the floors), from each pulse's costs by distance; floors first, then the fronts' rings, then solids, the oldest pulse first and each only where no newer front has come; solids appear tile by tile as the front reaches them, flash, stay, fade; figures frozen or following their characters (sandbox), or not drawn (from then on) once heard since (`HeardFigures`); beyond four pulses the oldest goes, a running engine's first; `forgetVehicle` takes the car a player gets into out of their pulses; draws again, over the player's own figure, its solids in front of them near them (`redrawInFront`); a failing kind of solid (or the floor) is switched off alone | ✅ v2, V18, V22, V23, V24 |
| `ScanShader` | client | SearchMode override values → the mod's `screen.frag` branch (signature desat 1 + darkness 1), which paints the world black | ✅ v2, V18 |
| `VehicleShape` | client | A vehicle's footprint taken from its transform (pulses and recognized vehicle sounds) | ✅ v2 |
| `EchoEvent` | shared | The heard-sound record: kind, position, time, intensity, radius, duration, confidence, category, recognition, ring count, captured reveal; the fade curve | ✅ Phase 5, v2 |
| `SoundClassifier` | shared | Pure: source category → recognized / partial / unknown, how a recognized source is shown (figure or shape), indicator rings and duration | ✅ v2, V19 |
| `EchoStore` | client | Active sound markers per player, capped and pruned | ✅ Phase 5 |
| `GeometryScanner` | client | Flood fill from the player within a radius that stops at walls/closed doors/windows; returns shapes (edges with door states, objects with furniture kind and facing (outside: poles, bushes, stones with a boulder's squares from its sprite grid, trash, graves, read from the tile's names and flags as far as needed), trees, stairs with their part of the flight, vehicles, characters with their object and kind) and optionally the reached squares | ✅ Phases 7–8, v2, V17, V29 |
| `Projection` | client | Affine iso projection per frame from 8 probe calls | ✅ Phase 7 |
| `Dashes` | client | Splits screen lines into dashes, counting only those drawn (pure) | ✅ Phase 7 |
| `SoundRenderer` | client | Heard sounds: pulsing indicator (unknown), plus a sign of the kind (partial), or the source in look G (recognized: its solids, built once per sound: a doorway, a window, planks, furniture, a vehicle) with one faint ring; characters still heard (`HeardFigures`) as silhouettes where last heard, unless a pulse caught them later | ✅ v2, V19, V22, V23 |
| `Hearing` | client | World noises (`OnWorldSound`) and polled nearby zombies → classified sounds (`SoundClassifier`) with distance, intensity, position error and, when recognized, the source captured as a shape record; recognized characters go to `HeardFigures`; the player's own sounds go to `OwnSounds` instead | ✅ Phases 9–11, v2, V19, V23 |
| `HeardFigures` | client | Pure: characters a player keeps hearing (design D9): one silhouette per character, moved to each new sound with a flash, held 3 s after the last one, then fading; at most 16, the one heard longest ago goes first | ✅ V23 |
| `MemoryMap` | shared | Pure spatial memory: chunked per floor, edges (walls/doors/windows/fences), objects (furniture by kind and facing, trees, stairs by their part), walked routes, roads; gradual familiarity, contradictions, pruning; merged drawing data per chunk, cached. Kind codes are only appended (poles, bushes, rocks, graves: 28-31) | ✅ v2, V20 |
| `SpatialMemory` | client | Learns memory from pulses (structure reached, roads nearby, contradictions where the wave passed; never trash on the ground) and from walking (routes, roads); keeps it in the character's modData | ✅ v2 |
| `MemoryRenderer` | client | Draws remembered structure around the player on their floor in look G, plainly: dim blue-grey outlines and rows every 10 px, no details, weaker than any live scan; a chunk's solids are kept with its cached drawing; the nearest chunks that fit the budget, drawn back to front; draws again, over the player's own figure, what of it stands in front of them near them (`redrawInFront`) | ✅ v2, V20, V22, V24 |
| `LinePainter` | client | Shared screen drawing for overlays: one budget of lines and quads per frame, clipped to the player's viewport; lines (`renderlinef`, with `renderline` and `renderPoly` fallbacks), solid quads, rows quads and images (`renderPoly`, UVs following the screen), polygons as fans; a hole for text above a head; quads switch off alone if the game refuses them | ✅ v2, V18, V22, V24 |
| `LearningData` | shared | Generated (`tools/gen_learning_items.py`): the 120 vanilla skill books with braille editions, the 23 audiobooks and their line codes | ✅ v2 |
| `BrailleReading` | shared | Blind readers cannot read print; braille editions need no light and only blind readers can read them (wraps `ISReadABook.isValid` on client and server) | ✅ v2 |
| `ReadingMenu` | client | The inventory "Read"/"Inspect" entries under those rules (wraps `doLiteratureMenu`, `doPrintMediaMenu`) | ✅ v2 |
| `Audiobooks` | shared | Audiobooks as vanilla recorded media on retail CDs: XP for everyone who hears them, through vanilla's own media code | ✅ v2 |
| `ReadAloud` | shared | Players close to someone reading a skill book get the pages read while they listened and the book's multiplier; runs where vanilla counts pages (SP, MP server) | ✅ v2 |
| `Serum` | shared | The Optic Nerve Serum: where it may spawn, the success roll (always from a character's second injection, D18), and the treatment (Total Blindness → vanilla Short Sighted), applied in the action's `complete()` | ✅ v2 |
| `InjectSerumAction` | shared | Global timed action `TBInjectSerumAction` (rebuilt by name on an MP server) | ✅ v2 |
| `SerumMenu` | client | "Inject the serum" in the inventory menu, blind characters only | ✅ v2 |
| `SerumSpawn` | server | Puts at most `SerumCount` serums into first-filled containers of labs, military storage and (rarely) pharmacies; counted in world ModData | ✅ v2 |
| `Surgery` | shared | Eye surgery by another player: requirements (First Aid at `SurgeryMinLevel`, 10 by default, hospital/medical room/lab, patient seated or lying, scalpel, tweezers, suture needle, antiseptic), success roll, cure to normal sight in `complete()` | ✅ v2 |
| `EyeSurgeryAction` | shared | Global timed action `TBEyeSurgeryAction` on another player (like vanilla `ISStitch`) | ✅ v2 |
| `SurgeryMenu` | client | "Eye surgery on <name>" in the world menu next to a blind player; the tooltip lists what is missing | ✅ v2 |
| `BrailleLoot` | server | Adds braille editions to every loot list that has the printed book, at `BrailleBookRatio` of its weight | ✅ v2 |
| `MapBlock` | client | World map, minimap and paper maps unavailable to blind players (vanilla gates); closes maps already open when blindness starts | ✅ v2 |
| `DebugOverlay` | client | In `-debug`: Echolocation level and range, sound markers and characters still heard, memory, the echo's pulses, solids, lines and milliseconds per frame, the last pulse of any kind | ✅ v2, V23 |
| `WorldLayer` | client | Where the blind world is drawn: one 0 by 0 UI element that follows the game world (`setFollowGameWorld`, as vanilla foraging) draws the steps `Main` adds (darkness, memory, pulses, sounds, the figure, debug numbers) in the game's text pass for player 0, under the game's progress bar and text above heads, and lifts the bar above the figure's head (`PlayerAvatar.overhead`); with split screen, or in a frame the pass did not draw them (the interface hidden, the element missing or failing), it draws them in `OnPreUIDraw` as before and shows or makes the element again | ✅ 2026-12-21 |
| `media/shaders/screen.frag` | game-loaded | Vanilla 42.21 screen post-process plus a marked mod branch that paints a blind player's world black | ✅ v2, V18 |
| `media/perks.txt`, `media/sandbox-options.txt` | game-loaded | The Echolocation perk; server settings | ✅ v2 |
| `EchoServer` | server | Multiplayer: grants echolocation XP for a client's pulses (one command per pulse, each kind, a click's or an automatic pulse's, granted about as often as a client can pulse that way: three quarters of `EchoClickCooldown` or `EchoAutoMinInterval`, blind players only) | ✅ v2 |
| (no click relay) | — | Not needed: `addSound` on a client already sends the noise to the server (`WorldSoundManager.addSound` → `GameClient.sendWorldSound`) | ✅ v2 |

## Data flow

```
 key / automatic timer ──▶ EcholocationController ──▶ EchoPulse ──▶ EcholocationScan (GeometryScanner, once per pulse)
                                   │ XP ▶ EcholocationSkill    ▲          │ snapshot (data, reached squares, floor quads)
                                   ▼                           │          ▼
                         addSound (zombies hear)               │  EcholocationRenderer ── EchoShapes.build ─▶ EchoSolids.build
 doors and windows next to the player (polled),                │          │ up to 4 pulses     (once per pulse)
 the player's own world sounds, weapon swings ──▶ OwnSounds ───┤          └──────▶ EchoPainter (per frame)
 zombies reeling, falling, landing (polled) ──▶ ZombieReactions┤
 the running engine of the player's car ──▶ EngineEcho ────────┘ (EngineEcho.limit cuts every pulse in that car)
                                                      ▲
 OnWorldSound, nearby zombies (polled) ──▶ Hearing ───┤ (the player's own sounds)
                  (SoundClassifier: category,          ├──▶ EchoEvent ──▶ EchoStore ──▶ SoundRenderer (indicators,
                   recognition, reveal as a shape)     │     (recognition, reveal)        signs; EchoPainter for
                                                       └──▶ HeardFigures (characters ──▶  recognized sources and
                                                                 still heard)             characters still heard)

 pulse snapshot + reached squares ──▶ SpatialMemory ◀── steps (OnPlayerUpdate)
                                         │ MemoryMap in the character's modData (saved with them)
                                         ▼
                                   MemoryRenderer ──▶ EchoPainter (always, plain and dim)

 BlindnessManager.isActive(player) gates every step for every player.
 Screen stack for a blind player: world → screen.frag (black)
   → the text pass: WorldLayer (remembered structure, pulses (floors, rings, solids), sounds, the player's own
     figure (PlayerAvatar) and what stands in front of them near them again over it, debug numbers, each clipped to
     the player's viewport; black faces leave room above the player's head while text shows there), then the
     game's progress bar (lifted above the figure's head), name tags, halo texts and speech
   → the UI. (Split screen, or a frame the text pass missed: WorldLayer draws in OnPreUIDraw, over the text.)
```

## Rules

1. **One trait check.** Only `BlindnessManager` looks at the trait. Everything else calls
   `BlindnessManager.isActive(player)`.
2. **Detection never draws; the renderer never queries the game.** They meet only in `EchoEvent` and `EchoStore`.
3. **Geometry is computed once per echo**, not per frame. Per frame the renderer only projects and draws the
   cached shapes with the current alpha.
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
| Eye trait ids | `totalblindness:lefteyeblind`, `:lefteyelost`, `:righteyeblind`, `:righteyelost` (saved with the character) |
| Lua global | `TotalBlindness`: diagnostics only (the loader probe in `Log`). Module code never relies on globals |
| `require` paths | `TotalBlindness/<Module>` |
| Translation keys | `UI_trait_totalblindness`, `UI_trait_totalblindnessDesc` |
| Trait icon | `media/ui/Traits/trait_totalblindness.png` (18×18) |
| Item ids | `TotalBlindness.OpticNerveSerum`, `TotalBlindness.Braille<vanilla book>` |
| Serum icon | `Icon = TotalBlindness_OpticNerveSerum` → `media/textures/Item_TotalBlindness_OpticNerveSerum.png` (32×32) |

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
