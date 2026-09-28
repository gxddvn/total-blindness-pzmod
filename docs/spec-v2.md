# Specification v2: updated gameplay and implementation

The owner's updated brief, preserved verbatim (2026-09-29). Where it conflicts with
[master-spec.md](master-spec.md), this document wins. Decisions and plans derived from it live in
[design.md](design.md), [v2-assessment.md](v2-assessment.md) and [phases.md](phases.md).

```text
TOTAL BLINDNESS — UPDATED GAMEPLAY AND IMPLEMENTATION SPECIFICATION
THIS DOCUMENT OVERRIDES PREVIOUS IMPLEMENTATION DETAILS WHERE THEY CONFLICT WITH THIS DOCUMENT.

IMPORTANT:
This is an update to the existing Total Blindness Project Zomboid mod.

The existing repository and implementation already contain an earlier version of the mod, including an echolocation/outline system activated by pressing the K key.

Do NOT throw away the existing project architecture or rewrite the entire mod from scratch.

Instead:

1. Inspect the current repository.
2. Inspect the current implementation.
3. Identify which parts implement the old echolocation behavior.
4. Preserve useful reusable infrastructure.
5. Replace or refactor functionality that conflicts with this specification.
6. Update the architecture and documentation to reflect the new gameplay model.
7. Do not blindly assume that the currently implemented approach is technically correct.
8. Verify Project Zomboid APIs and rendering limitations before committing to implementation details.

The following specification describes the new intended gameplay and should be treated as the current source of truth.

============================================================
1. CORE CHANGE: ECHOLOCATION IS NO LONGER JUST AN OUTLINE MODE
============================================================

The current implementation appears to use a direct outline/dashed-contour rendering approach.

The current behavior is roughly:

- Player presses K.
- Nearby objects receive dashed outlines.
- Objects are represented primarily by their contour.
- The system attempts to draw the contour directly at runtime.

This approach is no longer the desired final design.

The new intended visual model is NOT:

"Draw a dashed outline around every object."

The new intended model is:

"Render the world as if all visible objects were perceived through an echolocation scan."

The goal is to preserve the recognizable shape and structure of objects instead of reducing them to crude outlines.

Examples:

A tree should still look approximately like a tree.

A zombie should still look approximately like a zombie.

A vehicle should still look approximately like a vehicle.

A house should still look approximately like a house.

A wall should still look like a wall.

A road should still look like a road.

A room should still preserve its spatial structure.

The player should receive enough visual information to understand what kind of object they are perceiving.

============================================================
2. NEW ECHOLOCATION VISUAL MODEL
============================================================

The preferred visual model is a special monochrome echolocation representation.

Conceptually:

Normal object texture:

[normal Project Zomboid appearance]

Blind-player echolocation representation:

[black/dark base]
+
[repeated white/light horizontal or otherwise coherent scanning lines]
+
[object geometry preserved by the underlying shape]

The exact implementation may be a texture replacement, shader, rendering layer, material transformation, post-processing effect, or another technically appropriate mechanism.

The important requirement is the RESULT, not the implementation technique.

Do not interpret "replace the texture" literally if Project Zomboid does not expose the required texture/material pipeline.

The coding agent must determine the technically viable method.

The desired appearance is approximately:

- very dark/black world;
- light/white scanning stripes;


- multiple repeated lines;
- lines remain constrained by object geometry;
- object silhouettes and internal geometry remain recognizable;
- no crude hand-drawn outline is necessary;
- the object appears as a scanned/echolocated version of itself.

The lines may be horizontal, diagonal, curved, or otherwise animated if that produces a better echolocation effect.

The exact orientation is not fixed.

The visual principle IS fixed:

The object itself should remain recognizable through a monochrome scanning representation.

============================================================
3. DO NOT DESTROY OBJECT GEOMETRY
============================================================

This is one of the most important changes.

The old contour implementation loses information.

For example:

A large building may be reduced to a weird contour.

The player may not know whether the shape is:

- a house;
- a room;
- a fence;
- a shed;
- a wall;
- another structure.

The new implementation must preserve as much spatial and visual information as Project Zomboid allows.

Do not reduce everything to a single contour line.

Do not represent every object as a generic polygon.

Do not replace every object with a generic silhouette if the actual sprite/model/geometry can be transformed into the desired echolocation appearance.

The desired hierarchy is:

REAL OBJECT GEOMETRY
        ↓
ECHolocation VISUAL TRANSFORMATION
        ↓
RECOGNIZABLE MONOCHROME SCANNED OBJECT

NOT:

REAL OBJECT
        ↓
GENERIC OUTLINE
        ↓
UNKNOWN SHAPE

============================================================
4. WORLD OBJECTS THAT MUST BE PERCEIVABLE
============================================================

The system should eventually support recognizable echolocation representations for:

- zombies;
- player characters;
- trees;
- buildings;
- walls;
- fences;
- vehicles;
- furniture;
- large environmental objects;
- roads;
- paths;
- terrain structures;
- doors;
- windows;
- other meaningful world geometry.

The implementation does not need to perfectly support every object on day one.

However, the architecture should not be based on a system that can only represent zombies or only represent manually coded object classes.

The objective is to transform the world representation generically wherever possible.

============================================================
5. ROADS AND PATHS
============================================================

Roads must remain recognizable during echolocation.

This is important because roads and paths are part of the player's spatial memory.

The player should be able to understand:

- where a road is;
- where a path is;
- the approximate direction of a road;
- the boundaries of navigable space where possible.

Do not treat roads as generic unknown background.

Roads should have their own echolocation representation if the engine's rendering architecture requires it.

============================================================
6. ECHOLOCATION ACTIVATION
============================================================

The current manual activation mechanism uses the K key.

The manual activation behavior should remain conceptually supported.

However, it must be changed so that pressing the configured echolocation key does NOT simply toggle permanent outlines.

Instead, each activation should trigger an echolocation pulse/scan.

Think of it as:

PLAYER ACTIVATES ECHOLOCATION
        ↓
OUTGOING SOUND / ECHO PULSE
        ↓
WORLD IS SCANNED
        ↓
DETECTED ENVIRONMENT BECOMES TEMPORARILY VISIBLE
        ↓
INFORMATION FADES / DISAPPEARS

The key press represents the character making a sound with their mouth, such as a clicking sound.

The visual scan represents the acoustic pulse propagating through the environment.

============================================================
7. ECHOLOCATION PULSE ANIMATION
============================================================

Every manual echolocation activation should produce a visible pulse originating from the player.

The desired visual concept:


The player emits a pulse.

Several concentric rings/waves propagate outward.

The rings should visually resemble sound waves.

Conceptually:

                 )
             )       (
          )             (
       )                   (
     )          PLAYER       (
       )                   (
          )             (
             )       (
                 )

The rings should be light/white against a dark environment.

The pulse should not simply reveal the entire area instantaneously without visual feedback.

There should be a visible propagation effect.

The effect should be visually polished.

============================================================
8. PULSE DISSIPATION
============================================================

The echolocation pulse should dissipate as it travels.

Do NOT make it look like a solid permanent circle.

The intended visual effect is:

strong near the origin
        ↓
propagates outward
        ↓
loses intensity
        ↓
breaks apart / fades
        ↓
disappears

The visual effect may contain:

- multiple concentric waves;
- opacity decay;
- intensity decay;
- distortion;
- scan-line interaction;
- partial scattering;
- fading;
- object-dependent response.

The exact implementation should be determined experimentally.

The important goal is to make it look like a physical acoustic scan rather than a UI circle.

============================================================
9. EACH MANUAL ECHOLOCATION USE IS A SNAPSHOT
============================================================

This is a major gameplay rule.

When the player activates echolocation, the world should effectively be "captured" at that moment.

The resulting echolocation visualization is a snapshot of the detected world state.

Example:

A zombie is walking toward the player.

At time T0:

Player activates echolocation.

The zombie is at position A.

The echolocation representation shows the zombie at position A.

Then the zombie continues walking normally.

The previously generated visual representation does NOT continuously follow the zombie.

The player has seen a snapshot.

At time T1:

The zombie moves to position B.

The player does not automatically receive a constantly updated silhouette.

The player must emit another echolocation pulse to obtain another snapshot.

This is intentional.

The player is effectively performing repeated acoustic scans of the environment.

============================================================
10. FREEZING THE REPRESENTATION DOES NOT FREEZE THE GAME
============================================================

The visual representation must be frozen.

The actual game world must NOT be frozen.

For example:

Zombie:
- continues walking;
- continues attacking;
- continues moving toward the player;
- continues performing its normal animation/logic.

The echolocation representation:
- captures the zombie's state at the moment of the scan;
- remains visually static for the configured duration;
- then fades/disappears.

Do NOT pause zombie AI.

Do NOT pause world simulation.

Do NOT stop animations globally.

Only the echolocation representation is a snapshot.

============================================================
11. ECHOLOCATION SKILL
============================================================

Total Blindness must grant an additional dedicated skill/perk/XP-based progression mechanic called:

Echolocation

This is separate from the Total Blindness trait.

Conceptually:

Trait:
Total Blindness

Skill:
Echolocation

The trait causes the player to rely on echolocation.

The Echolocation skill improves the effectiveness/range of that perception.

The exact Project Zomboid technical implementation must be verified.

If Project Zomboid has a suitable native skill/perk/progression mechanism, use it.

If a fully custom skill is necessary, implement it in a way that integrates cleanly with the game's character progression.

Do not simply fake it as a random integer hidden in a Lua table if a proper character XP mechanism is available.


============================================================
12. ECHOLOCATION SKILL PURPOSE
============================================================

The primary purpose of the Echolocation skill is to determine the maximum effective scan radius.

At low skill:

The player can only perceive a small area around themselves.

At higher skill:

The echolocation pulse travels farther.

At maximum skill:

The player can perceive a substantially larger area.

The skill should NOT primarily make the visual effect prettier.

Its primary gameplay purpose is:

SKILL LEVEL
    ↓
ECHOLOCATION RANGE

Potential secondary improvements may be added later, but they are not currently required.

============================================================
13. INITIAL ECHOLOCATION RANGE
============================================================

At the beginning, the player should have a relatively small echolocation radius.

The exact number of Project Zomboid tiles/cells must be determined through testing.

Do NOT hard-code an arbitrary huge radius.

The initial range should feel restrictive.

The player should need to improve their skill to perceive farther.

Example conceptual progression:

Level 0:
very short range

Level 1:
short range

Level 2:
slightly larger

...

Maximum:
large effective range

The actual curve should be configurable.

============================================================
14. ECHOLOCATION XP
============================================================

Every manual echolocation activation should award a small amount of Echolocation XP.

The purpose is gradual progression.

The player should NOT reach maximum Echolocation immediately.

Each use should grant a relatively small amount.

The exact XP curve should be configurable.

Potential factors:

- manual use;
- successful scan;
- number of detected objects;
- distance scanned.

However, the first implementation should remain simple.

The basic rule is:

MANUAL ECHOLOCATION USE
        ↓
SMALL AMOUNT OF ECHOLOCATION XP

The player should need repeated use over meaningful gameplay time to reach high skill.

============================================================
15. XP MUST NOT SCALE EXPONENTIALLY WITH OBJECT COUNT
============================================================

Be careful not to create an exploit where a single echolocation pulse through a dense city gives enormous XP because it detected hundreds of objects.

The default progression should primarily reward:

"Using echolocation."

not:

"Scanning as many objects as possible."

The system should therefore avoid giving massive XP simply because many objects are visible in one scan.

============================================================
16. AUTOMATIC ECHOLOCATION MODE
============================================================

Add an optional automatic/continuous echolocation mode.

The player should be able to configure the mod so they do not have to manually press the echolocation key every time.

Conceptually:

AUTO ECHOLOCATION = OFF

or

AUTO ECHOLOCATION = ON

When enabled:

The player periodically emits an echolocation pulse automatically.

Example:

PULSE
wait approximately 0.5 seconds
PULSE
wait approximately 0.5 seconds
PULSE
wait approximately 0.5 seconds
...

The exact interval must be configurable.

The visual result should feel like a repeated beacon:

ping
ping
ping
ping

rather than one continuous permanent scan.

============================================================
17. AUTOMATIC ECHOLOCATION XP PENALTY
============================================================

Automatic echolocation must provide significantly reduced XP compared with manual activation.

This is intentional game balance.

Otherwise a player could enable automatic echolocation and receive unlimited progression while doing nothing.

The XP reward should therefore be dramatically reduced in automatic mode.

The original conceptual idea was an extreme ratio such as:

Manual:
1000 XP units

Automatic:
1 XP unit

for equivalent time/use.

This exact ratio is NOT mandatory.


The agent should implement a configurable multiplier or penalty.

For example:

manual XP multiplier:
1.0

automatic XP multiplier:
0.001

or another appropriately strong reduction.

The exact value should be determined through testing.

The important requirement is:

Automatic mode should be convenient but inefficient for progression.

Manual active use should be meaningfully more rewarding.

============================================================
18. CONFIGURABLE ECHOLOCATION KEY
============================================================

The K key must NOT be permanently hard-coded.

Add a configuration option allowing the player/server to change the echolocation activation key.

The default can remain:

K

But users should be able to assign another key.

The exact Project Zomboid input/configuration mechanism must be researched.

Do not invent a keybinding API.

If the game has a native keybinding system appropriate for mods, use it.

The setting should be documented.

============================================================
19. MOD SETTINGS
============================================================

Add appropriate mod settings for:

- manual echolocation key;
- automatic echolocation enable/disable;
- automatic pulse interval;
- manual XP reward;
- automatic XP multiplier;
- initial echolocation range;
- skill-to-range progression;
- potentially pulse duration;
- potentially visual fade duration;
- potentially pulse intensity.

Do not expose every internal technical variable.

Settings should be useful to actual players/server administrators.

============================================================
20. ZOMBIES HEAR THE ECHOLOCATION CLICK
============================================================

Using echolocation should itself have a gameplay consequence.

The character produces an audible clicking sound with their mouth.

This sound can be heard by nearby zombies.

Therefore:

Using echolocation is not free.

The player reveals their approximate presence to nearby zombies.

The sound should have a limited effective range.

It should NOT be heard by zombies across enormous distances.

There should be a probability or game-appropriate hearing mechanic.

Conceptually:

Player clicks.

Nearby zombie:

approximately 40–50% chance to notice/hear it

depending on distance and the game's normal hearing mechanics.

The exact percentage is not fixed.

The implementation should ideally integrate with the existing Project Zomboid sound/noise/hearing system instead of inventing a parallel zombie detection system.

The key design requirement is:

ECHOLOCATION PROVIDES INFORMATION
but
ECHOLOCATION ALSO CREATES NOISE.

============================================================
21. ECHOLOCATION SHOULD BE RISKY
============================================================

This is an important gameplay principle.

The player should constantly choose between:

"Do I want more information?"

and:

"Do I want to make noise?"

Repeated echolocation should potentially attract nearby zombies.

This creates a natural tradeoff.

Manual scanning:
- gives useful information;
- consumes player attention;
- produces sound;
- may attract zombies;
- grants XP.

Automatic scanning:
- gives constant information;
- produces repeated noise;
- grants very little XP;
- can create significant danger if used carelessly.

============================================================
22. EVENT-DRIVEN ECHOLOCATION VISUALIZATION
============================================================

There are two fundamentally different kinds of visual information.

TYPE A:
Player-initiated environmental scan.

TYPE B:
An external sound/event occurs in the environment.

These should not be represented identically.

------------------------------------------------------------
TYPE A — PLAYER SCAN
------------------------------------------------------------

When the player activates echolocation:

The system scans the environment.

Relevant objects become visible in the echolocation representation.

This is a spatial snapshot.


------------------------------------------------------------
TYPE B — EXTERNAL SOUND
------------------------------------------------------------

When something makes a recognizable sound:

The system should automatically generate a visual response.

However, the response depends on whether the source is recognizable.

============================================================
23. RECOGNIZABLE SOUND SOURCES
============================================================

If the game provides enough information to identify the source, the echolocation visualization should show the recognizable object.

Examples:

Zombie vocalization / recognizable zombie event:
show a zombie-like echolocation representation.

Car horn:
show a vehicle/car-related echolocation representation.

Recognizable mechanical event:
show the relevant object if the source can be reliably identified.

The player should receive meaningful information about recognizable sounds.

This is an important difference from generic sound indicators.

============================================================
24. UNKNOWN SOUND SOURCES
============================================================

If the sound cannot be reliably identified as a specific object/source, do NOT invent a detailed object representation.

Instead, show a generic pulsing sound indicator.

Conceptually:

      ○
    ○   ○
  ○       ○
    ○   ○
      ○

The center represents the approximate sound location.

The rings pulse outward.

The indicator should communicate:

"Something happened here."

but not:

"This is definitely a zombie."

Examples of potentially generic/unknown events:

- rustling in bushes;
- an unclear environmental sound;
- glass breaking if the exact object/source cannot be represented;
- unexplained banging;
- ambiguous impacts;
- unknown environmental noise.

The player receives location and intensity information without false certainty.

============================================================
25. SOUND EVENT CLASSIFICATION
============================================================

The sound system should therefore eventually have at least three conceptual states:

1. Recognized source
2. Partially recognized source
3. Unknown source

For recognized source:

Use a recognizable echolocation representation.

For unknown source:

Use the generic pulsing ring indicator.

For partially recognized source:

Use an intermediate representation if useful.

The exact classification logic must be based on actual Project Zomboid event information.

Do not pretend to know the source type if the engine does not expose it.

============================================================
26. GENERIC SOUND INDICATOR
============================================================

The generic sound indicator should be visually distinct from the environmental scan.

It should:

- appear at the approximate sound location;
- pulse;
- emit expanding rings;
- fade;
- potentially scale according to sound intensity;
- potentially last longer for louder sounds.

Example:

small sound:
small central pulse + 1–2 rings

large sound:
larger central pulse + more/larger rings

The exact visual style can evolve later.

============================================================
27. RECOGNIZABLE OBJECT VISUALIZATION
============================================================

When a recognizable object is detected through sound, the preferred representation is still the same echolocation texture/scan language used for manual world scans.

For example:

Zombie:
black/dark zombie shape with white scan lines.

Vehicle:
black/dark vehicle shape with white scan lines.

The system should avoid switching to a completely unrelated visual style for recognized objects.

The entire perception system should feel like one coherent sensory language.

============================================================
28. MEMORY OF THE ENVIRONMENT
============================================================

Introduce a persistent spatial memory system.


The player's character should gradually learn the environment through repeated echolocation.

This is a major new mechanic.

The player should not have to rescan every familiar large structure forever.

Repeated exposure to the same environment should gradually create a mental/spatial map.

This memory should be persistent over time and save/load correctly if technically possible.

============================================================
29. WHAT THE PLAYER CAN REMEMBER
============================================================

The memory system should primarily remember:

- large structures;
- room layouts;
- building outlines;
- walls;
- corridors;
- major furniture/layout structures;
- roads;
- paths;
- frequently traversed areas;
- important environmental geometry.

The system should NOT permanently remember every small interactable object.

This distinction is extremely important.

============================================================
30. SMALL INTERACTABLE OBJECTS ARE NOT PERMANENTLY MEMORIZED
============================================================

Small objects should generally require active echolocation.

Examples:

- items lying on the floor;
- small objects on shelves;
- lootable objects;
- small interactable world items;
- objects the player may pick up;
- small items that can be used/interacted with.

The player should not permanently "know" every small item simply because they once scanned the room.

Therefore:

LARGE STRUCTURE:
can become part of spatial memory.

SMALL INTERACTABLE ITEM:
requires active echolocation.

This preserves the value of echolocation even in familiar locations.

============================================================
31. EXAMPLE: PLAYER'S HOME
============================================================

Suppose the player lives in a house for a long time.

At first:

The player needs echolocation to understand the house.

After repeated use:

The player gradually learns:

- where the walls are;
- where rooms are;
- where corridors are;
- where major furniture structures are;
- where doors are;
- where the main routes through the house are.

Eventually:

The player can navigate the familiar house without constantly scanning.

However:

If a small item is lying on the floor:

the player still needs echolocation to locate it.

If a small interactable object is somewhere unexpected:

the player cannot simply rely on permanent memory.

This creates a distinction between:

MEMORY OF SPACE

and

CURRENT PERCEPTION OF OBJECTS.

============================================================
32. MEMORY MUST DEVELOP GRADUALLY
============================================================

Do NOT instantly reveal or permanently remember an area after one scan.

Memory should accumulate gradually.

Repeated visits/scans increase familiarity.

Conceptually:

First scan:
very little memory.

Repeated scans:
partial contours.

More visits:
stronger contours.

Long-term familiarity:
stable remembered structure.

The exact mathematical progression is not fixed.

The agent should design a reasonable accumulation system.

Potential factors:

- number of scans;
- time spent in area;
- repeated visits;
- distance from player;
- consistency of observations;
- object size;
- frequency of traversal.

============================================================
33. MEMORY REPRESENTATION
============================================================

The remembered world should be represented as approximate spatial information rather than a screenshot.

Do NOT simply save a giant screenshot of the world.

The memory should ideally contain abstract spatial information such as:

- known tiles;
- known boundaries;
- known structures;
- known routes;
- confidence/familiarity values.

The exact implementation should be determined by technical research.

The goal is:

"Character remembers the structure."

not:

"Character permanently stores a rendered image."

============================================================
34. MEMORY CONFIDENCE


============================================================

Remembered information should have a confidence/familiarity value.

For example:

unknown:
0%

newly observed:
10%

partially familiar:
40%

familiar:
70%

strongly memorized:
100%

The actual values are implementation details.

The important concept is gradual learning.

A location visited once should not become perfectly known.

A location visited hundreds of times should become highly familiar.

============================================================
35. ROUTE MEMORY
============================================================

The system should also remember frequently traveled routes.

For example:

The player repeatedly walks from:

BASE
    ↓
ROAD
    ↓
STORE

Over time, the path itself should become familiar.

The player should gradually perceive a remembered contour/path even without actively scanning every step.

This is analogous to a blind person's spatial memory.

The remembered route can be represented as:

- persistent path contours;
- known navigable corridors;
- familiar road shapes;
- accumulated spatial confidence.

Again, this is memory, not live vision.

============================================================
36. ROAD MEMORY
============================================================

Roads and paths are especially important for memory.

If the player repeatedly travels along a road, the road should gradually become part of their mental map.

The player may eventually know:

"This is the road I normally take."

The exact visual representation can be a subtle persistent contour or other dark-world spatial marker.

It should not look exactly like active echolocation.

Memory should be visually weaker than fresh perception.

============================================================
37. MEMORY VS LIVE ECHOLOCATION
============================================================

The visual system should distinguish:

LIVE ECHOLOCATION
and
REMEMBERED ENVIRONMENT.

Live echolocation:
- brighter;
- clearer;
- current;
- temporary;
- based on current scan.

Remembered environment:
- weaker;
- less detailed;
- persistent;
- approximate;
- based on accumulated experience.

This distinction is essential.

The player should be able to tell:

"I am currently detecting this."

versus:

"I remember this being here."

============================================================
38. BUILDING SCALE AND VERTICAL INFORMATION
============================================================

The memory/perception system must preserve scale and spatial structure.

Do NOT collapse a multi-floor building into a single meaningless contour.

The system should, where possible, preserve:

- building dimensions;
- room dimensions;
- floor level;
- vertical relationships;
- multiple floors;
- stairs;
- major structural differences.

If the player scans a multi-story building, the system should not represent it as one flat blob.

The player should be able to distinguish:

- house;
- warehouse;
- shed;
- fence;
- road;
- multi-story building.

Exact 3D visualization is subject to Project Zomboid's actual engine capabilities.

============================================================
39. MAP MUST BE DISABLED FOR BLIND CHARACTERS
============================================================

A player with Total Blindness should NOT have access to the normal world map.

The map should not provide conventional geographic information.

When a blind character opens the map:

show a black/empty representation instead of the normal map.

The intended behavior is essentially:

BLACK SQUARE / EMPTY MAP

rather than:

normal Project Zomboid map.

This is important because otherwise the map would completely undermine the blindness mechanic.

============================================================
40. MINIMAP MUST ALSO BE DISABLED
============================================================

The minimap must also be disabled/hidden for Total Blindness players.

The player should not receive conventional positional/environmental information through the minimap.


If Project Zomboid has multiple map/minimap systems depending on version/configuration, research all relevant mechanisms.

The rule is:

A blind player must not receive a conventional visual minimap.

============================================================
41. INVENTORY DOES NOT NEED TO BE BLINDED
============================================================

Do NOT redesign the inventory purely because the player is blind.

The player can conceptually understand their own possessions through touch and familiarity.

The inventory may therefore remain normal.

Likewise, item descriptions and UI interaction do not need to be visually replaced during the first implementation.

The blindness mechanic primarily concerns perception of the external world.

============================================================
42. READING FOR BLIND CHARACTERS
============================================================

Add support for alternative reading/learning methods.

Blind characters should not be completely prevented from gaining knowledge.

Two new categories of learning items should be introduced.

============================================================
43. BLIND-FRIENDLY BOOKS
============================================================

Add "books for the blind" / blind-readable versions of relevant existing books.

These should cover the same general educational/skill subjects as normal books.

Conceptually:

Normal book:
Cooking Volume 1

Blind-friendly equivalent:
Cooking Volume 1 — Blind Edition

The exact naming convention can be improved.

The important behavior:

The blind-friendly version provides the same or appropriately equivalent educational function.

These books should be less common than normal books.

They should NOT be virtually impossible to find.

The intended rough distribution is:

Normal books:
common

Blind-friendly books:
noticeably rarer

But not:

Normal books:
100%

Blind books:
0.001%

The original conceptual ratio was approximately that one blind-friendly book might appear for every two normal equivalents.

This is only a starting point.

The actual loot distribution should be configurable/testable.

============================================================
44. AUDIOBOOKS
============================================================

Add audiobooks as another learning method.

Audiobooks should be usable by:

- blind characters;
- normal characters.

Audiobooks should not be restricted exclusively to Total Blindness.

They should function as an alternative way of consuming educational content.

The implementation should use a suitable Project Zomboid media system if possible.

Potential delivery methods include:

- cassette;
- CD;
- television;
- radio;
- portable audio device;
- another existing Project Zomboid media system.

Do not invent a new media infrastructure if the game already has a suitable system.

Research how existing educational media works.

============================================================
45. AUDIOBOOK LEARNING
============================================================

Audiobooks should provide appropriate skill/knowledge progression similarly to reading.

The exact XP mechanics should be based on the existing Project Zomboid learning system where possible.

The goal is:

NORMAL PLAYER:
can read books
or
listen to audiobooks

BLIND PLAYER:
can use blind-friendly books
or
listen to audiobooks

============================================================
46. SHARED LEARNING / LISTENING
============================================================

Introduce a multiplayer/social learning mechanic.

If one player is actively reading or listening to educational content:

another nearby player can sit nearby and listen.

The nearby player should be able to receive some or all of the same educational benefit.

This represents the blind character learning by hearing another person read aloud or by participating in shared listening.

Example:

Player A:
reads a skill book.

Player B:
is nearby and sits/listens.

Player B:
receives appropriate XP/learning progress.


The same concept can apply to:

- audiobooks;
- television educational content;
- other educational audio sources.

The exact XP sharing rules must be designed carefully.

============================================================
47. SHARED LEARNING LIMITATIONS
============================================================

Do not create an exploit where dozens of players can all receive unlimited XP simply by standing in a huge radius.

The system should require meaningful proximity and/or participation.

Potential requirements:

- nearby;
- stationary;
- seated;
- listening;
- same room;
- within a reasonable radius.

The exact implementation should be determined through testing.

The first implementation can be simple.

============================================================
48. MEDICAL CURE — SERUM
============================================================

Add a rare item that can potentially cure Total Blindness.

Conceptually call it:

Blindness Serum

or another suitable in-universe name.

The item should be extremely valuable and difficult to obtain.

There should be approximately two serum doses/items available on the map.

The exact spawning architecture must be researched.

Do NOT simply spawn two items randomly anywhere.

They should be associated with appropriate high-security locations.

============================================================
49. SERUM SPAWN LOCATIONS
============================================================

The preferred locations are:

- military bases;
- pharmaceutical facilities;
- laboratories;
- highly secure research facilities;
- similar locations.

The ideal military-base behavior is:

The serum appears with a very high or effectively guaranteed chance in a deeply protected/secure area.

For example:

- underground laboratory;
- restricted medical facility;
- highly dangerous secured room;
- area surrounded by large zombie populations.

The goal is to make obtaining the serum a major expedition.

============================================================
50. PHARMACEUTICAL / FACTORY SPAWN
============================================================

Pharmaceutical factories, laboratories, warehouses, or similar facilities may have a smaller chance of containing a serum.

This chance should be significantly lower than the primary guaranteed/high-probability military location.

The exact probability must be configurable.

The system should avoid producing more than the intended global number of serum items.

============================================================
51. GLOBAL SERUM COUNT
============================================================

The intended design is approximately:

TWO SERUM ITEMS TOTAL PER WORLD.

Ideally:

one at one major secure location;

one at another major secure location.

The exact spawning logic must account for world initialization and multiplayer/server persistence.

Do not accidentally generate two new serum items every time a player logs in.

Do not respawn them repeatedly unless explicitly configured.

The item should be persistent.

============================================================
52. SERUM USE
============================================================

The serum allows a player with Total Blindness to attempt to change their condition.

Target result:

Total Blindness
        ↓
possible treatment
        ↓
Myopia / Nearsightedness

The player is NOT immediately restored to normal vision.

The serum changes:

TOTAL BLINDNESS

into:

MYOPIA / NEARSIGHTEDNESS

where appropriate.

The exact mechanics of the myopia state should use existing Project Zomboid mechanics if possible.

If the game already has a myopia/poor eyesight trait, integrate with it instead of creating an unnecessary duplicate.

============================================================
53. SERUM SUCCESS CHANCE
============================================================

The serum should NOT guarantee successful treatment.

The chance of successful treatment should be relatively low.

The original desired rough concept is approximately:


10% success chance.

This is only a starting point.

The important design principle is:

NOT GUARANTEED.

The serum should be rare AND treatment should have a meaningful failure chance.

The exact probability should be configurable.

A failed treatment should have a clearly defined behavior.

Potential outcomes include:

- serum consumed, blindness remains;
- serum consumed, partial effect;
- serum consumed, temporary effect.

The exact failure behavior should be chosen during implementation.

Do NOT invent severe side effects unless specifically designed later.

============================================================
54. MEDICAL CURE — MULTIPLAYER SURGERY
============================================================

Add a second potential cure path specifically for multiplayer.

A sufficiently skilled medical player can attempt to perform surgery on a blind player.

The assisting player must have the appropriate medical skill at maximum level.

The original requirement describes this as:

Medicine skill at the highest possible level.

If Project Zomboid calls the relevant skill "First Aid" rather than "Medicine", use the actual native skill and document the mapping.

Do not create a fake "Medicine" skill if the game already has a suitable native skill.

============================================================
55. SURGERY REQUIREMENTS
============================================================

The surgery should require:

- another player;
- sufficiently high/max medical skill;
- appropriate location;
- appropriate medical equipment/tools;
- an explicit procedure;
- a non-guaranteed outcome.

Potential locations:

- hospital;
- laboratory;
- special medical room;
- appropriate medical facility.

The procedure should feel like a major event rather than a normal inventory interaction.

============================================================
56. SURGERY RESULT
============================================================

A successful surgery should restore normal vision.

Target state:

Total Blindness
        ↓
successful surgery
        ↓
normal vision

Unlike the serum, surgery should potentially completely remove the blindness condition.

The exact chance of success should be low enough to make the procedure meaningful.

The exact chance should be configurable.

The procedure should not be trivial.

============================================================
57. SURGERY SHOULD BE MULTIPLAYER-DEPENDENT
============================================================

The surgery should require another player to perform it.

A blind player should not simply be able to click:

"Fix blindness."

The requirement is specifically intended to create cooperation.

Example:

Player A:
has Total Blindness.

Player B:
has maximum medical skill.

They travel to a hospital/laboratory.

They obtain required tools.

They perform the procedure.

The operation has a chance of success.

This creates a cooperative objective.

============================================================
58. INTERACTION BETWEEN SERUM AND SURGERY
============================================================

The system should support both treatment paths.

Path A:

Rare serum
    ↓
low probability
    ↓
Total Blindness -> Myopia

Path B:

High-level medical player
    ↓
special location
    ↓
special tools
    ↓
surgery
    ↓
low probability
    ↓
Total Blindness -> Normal Vision

The exact probabilities and prerequisites are configuration/balance decisions.

============================================================
59. MAP / MEMORY / CURE INTERACTION
============================================================

The player should not be able to bypass the blindness mechanic by opening the normal map.

The map remains disabled.

The player's environmental knowledge comes from:

- active echolocation;
- remembered spatial structures;
- route familiarity;
- auditory information;
- personal knowledge.

This is important for the gameplay identity of the mod.

============================================================
60.


ECHOLOCATION MEMORY SHOULD NOT REVEAL SMALL LOOT
============================================================

If a player has fully memorized their house, that does not mean every item inside it becomes permanently visible.

For example:

The player remembers:

"Kitchen is here."

"Table is here."

"Door is here."

"Cabinet is here."

But:

"A can of food is on the floor."

should still require active perception.

This keeps exploration and interaction meaningful.

============================================================
61. OBJECT RECOGNITION PRIORITY
============================================================

The visual system should prioritize semantic recognition where technically possible.

The player should preferably perceive:

ZOMBIE
rather than
generic polygon

CAR
rather than
generic rectangle

TREE
rather than
generic line

HOUSE
rather than
generic outline

ROAD
rather than
generic empty space

This is especially important because the mod is supposed to simulate a fictional enhanced perception system, not simply hide the game.

============================================================
62. UNKNOWN OBJECTS SHOULD REMAIN UNKNOWN
============================================================

Do not force the system to identify every sound/object.

If the engine cannot reliably classify something:

use the generic pulsing sound indicator.

This is preferable to false information.

The system should communicate uncertainty.

============================================================
63. CURRENT K-KEY IMPLEMENTATION MUST BE REFACTORED
============================================================

Inspect the existing K-key implementation.

Determine:

- how it detects nearby objects;
- how it renders outlines;
- how it determines object geometry;
- how it handles activation;
- how it handles duration;
- how it handles player state.

The old outline-specific code should be replaced or isolated.

Do NOT simply layer the new system on top of the old dashed-outline system if that creates duplicated rendering or conflicting logic.

The target architecture should have a clear concept such as:

EcholocationController
    ↓
EcholocationScan
    ↓
EcholocationSnapshot
    ↓
EcholocationRenderer

and separately:

SoundEventDetector
    ↓
SoundEventClassifier
    ↓
RecognizedObjectRenderer / GenericSoundRenderer

and separately:

EcholocationSkill
    ↓
Range Calculation

and separately:

SpatialMemory
    ↓
RememberedEnvironmentRenderer

Exact class/module names are not mandatory.

The separation of responsibilities IS mandatory.

============================================================
64. SNAPSHOT DATA
============================================================

Each manual scan should ideally generate a snapshot containing relevant detected information.

Conceptually:

Snapshot
    timestamp
    player position
    scan radius
    detected objects
        object type
        position
        orientation if available
        approximate geometry if available
        state if relevant
    terrain/road information
    structural information

The renderer uses this snapshot.

The snapshot should not continuously update from the live object.

This is how the frozen visualization requirement should be enforced.

============================================================
65. LIVE WORLD VS SNAPSHOT WORLD
============================================================

Maintain a strict conceptual distinction.

LIVE WORLD:
normal Project Zomboid simulation.

SNAPSHOT:
what the blind player perceived during one scan.

The snapshot does not control the world.

It is merely a visual memory of what was perceived.

If a zombie moves after a scan:

LIVE WORLD:
zombie moves.

SNAPSHOT:
zombie remains where it was detected.

This distinction must remain intact.

============================================================
66. AUTOMATIC MODE AND SNAPSHOTS
============================================================

Automatic echolocation should simply generate snapshots repeatedly.

For example:

t=0.0:
snapshot

t=0.5:


snapshot

t=1.0:
snapshot

t=1.5:
snapshot

Each snapshot represents the world at that moment.

Do NOT convert automatic mode into a continuously updated real-time x-ray.

It should remain a sequence of scans.

============================================================
67. ECHOLOCATION RANGE AND SKILL
============================================================

The scan radius should be calculated from the Echolocation skill.

Conceptually:

range = baseRange + skillContribution

or:

range = progressionCurve(skillLevel)

The exact formula should be configurable.

The agent should avoid making maximum range absurdly large.

The skill progression should feel meaningful.

============================================================
68. MEMORY ACCUMULATION AND SKILL
============================================================

Do not necessarily tie spatial memory directly to Echolocation skill.

These are conceptually different:

Echolocation skill:
How effectively the character can actively perceive the environment.

Spatial memory:
How well the character remembers previously perceived environments.

A player may be highly skilled at echolocation but have not memorized a new area.

A player may have poor current echolocation range but strongly remember their home.

Keep these systems separate unless there is a strong technical reason to connect them.

============================================================
69. CONFIGURATION REQUIREMENTS
============================================================

Add appropriate mod/server/world configuration options for the new mechanics.

At minimum consider:

- echolocation key;
- automatic echolocation enabled/disabled;
- automatic pulse interval;
- manual XP reward;
- automatic XP multiplier;
- base echolocation range;
- maximum range;
- skill progression curve;
- pulse duration;
- snapshot visibility duration;
- sound emission range;
- zombie hearing probability/modifier;
- spatial memory accumulation speed;
- memory decay if any;
- serum spawn count;
- serum spawn probability;
- serum success probability;
- surgery success probability;
- surgery requirements;
- blind-book rarity;
- audiobook XP;
- shared listening radius;
- shared listening XP multiplier.

Do not expose settings that have no reason to be player/server configurable.

============================================================
70. MEMORY DECAY
============================================================

The original concept does not require memory to disappear quickly.

The preferred behavior is long-term spatial learning.

However, the architecture should leave room for memory decay or environmental changes.

For example, if a building is modified by gameplay or another mod, permanent memory may become inaccurate.

The first implementation does not need perfect dynamic memory correction.

But the system should not be architecturally impossible to update later.

============================================================
71. PERFORMANCE REQUIREMENTS FOR MEMORY
============================================================

Do NOT store a full-resolution representation of the entire world indefinitely.

Spatial memory must be compact.

Use an appropriate abstraction:

- grid;
- tiles;
- regions;
- structures;
- simplified geometry;
- confidence maps;
- another efficient representation.

The exact implementation must be chosen based on Project Zomboid's actual world APIs.

The system must avoid creating enormous memory usage for long-running worlds.

============================================================
72. SAVE / LOAD
============================================================

The following state should eventually persist across save/load:

- Echolocation skill XP/level;
- spatial memory;
- treatment state;
- serum world state;
- other relevant player progression.

Do not store transient visual effects unnecessarily.

Active snapshot visuals can disappear when the game is closed.

Persistent world/player progression must survive where appropriate.


============================================================
73. MULTIPLAYER SYNCHRONIZATION
============================================================

For multiplayer:

Player-specific information must remain player-specific.

Player A's echolocation snapshot should not automatically become visible to Player B unless explicitly intended.

Player A's spatial memory should belong to Player A.

Player B may have completely different knowledge of the same location.

The serum world state must be synchronized.

Surgery must be synchronized.

Trait state must be synchronized.

Echolocation skill XP must be synchronized/persisted appropriately.

The exact client/server architecture must be determined from the actual Project Zomboid API.

============================================================
74. AUDIOBOOK AND SHARED LEARNING MULTIPLAYER
============================================================

Shared learning is specifically intended to create cooperative gameplay.

Example:

Player A:
has a book/audio source.

Player A:
actively reads/listens.

Player B:
is nearby and listening.

Player B:
receives some educational benefit.

This should be implemented in a way that works correctly with multiplayer authority/synchronization.

============================================================
75. BALANCE PRINCIPLES
============================================================

Total Blindness is intended to be a very severe negative trait.

Its benefits come from:

- large trait point compensation;
- specialized echolocation progression;
- potentially strong environmental awareness at high skill.

Its disadvantages include:

- no normal vision;
- no normal map;
- no minimap;
- dependence on sound;
- active scanning creates noise;
- active scanning takes time/attention;
- information is temporary;
- information can be incomplete;
- small objects require active scanning;
- unfamiliar areas are dangerous;
- treatment is rare/difficult.

The mechanic should remain a meaningful challenge even after the player becomes skilled.

============================================================
76. DO NOT TURN ECHOLOCATION INTO ESP
============================================================

This is critical.

The player should NOT receive:

- permanent zombie markers;
- permanent enemy silhouettes;
- live tracking;
- full map reveal;
- exact positions at all times;
- perfect object identification;
- unlimited information.

Every perception system should have a reason why information is temporary or incomplete.

============================================================
77. VISUAL HIERARCHY
============================================================

The final perception hierarchy should be approximately:

NORMAL WORLD:
not visible to a blind player.

REMEMBERED LARGE STRUCTURE:
weak persistent spatial representation.

ACTIVE ECHOLOCATION SNAPSHOT:
strong temporary scanned representation.

RECOGNIZABLE SOUND:
temporary recognizable object representation.

UNKNOWN SOUND:
temporary pulsing generic indicator.

SMALL INTERACTABLE OBJECT:
visible primarily through active echolocation.

This hierarchy should remain consistent.

============================================================
78. DEVELOPMENT PRIORITY
============================================================

Do not implement all of these features simultaneously.

Refactor the existing implementation in stages.

Recommended order:

1. Inspect current K-key outline system.
2. Replace the old dashed-outline concept with the new echolocation rendering architecture.
3. Implement the monochrome scanned-object representation.
4. Implement pulse propagation.
5. Convert each scan into a frozen snapshot.
6. Implement skill/range progression.
7. Implement automatic mode.
8. Implement automatic XP penalty.
9. Implement configurable key/settings.
10. Implement recognizable sound events.
11. Implement generic unknown sound indicators.
12. Implement zombie hearing response to echolocation.
13. Implement spatial memory.
14. Implement route/road memory.
15.


Disable map/minimap for blind characters.
16. Implement blind-friendly books.
17. Implement audiobooks.
18. Implement shared listening/learning.
19. Implement serum generation.
20. Implement serum treatment.
21. Implement multiplayer surgery.
22. Balance and optimize.
23. Test save/load and multiplayer.
24. Update documentation.

The exact ordering may be changed if technical dependencies require it.

============================================================
79. IMPORTANT RESEARCH REQUIREMENTS
============================================================

Before implementing the new rendering system, research whether Project Zomboid allows:

- texture/material replacement;
- shader/post-processing;
- world rendering interception;
- sprite manipulation;
- dynamic textures;
- screen-space overlays;
- object-level rendering effects;
- tile-level rendering;
- preserving object geometry while changing appearance.

The agent must determine the best technical mechanism.

If literal texture replacement is impossible:

do NOT simply return to the old dashed-outline system without explanation.

Instead determine the closest viable technique that preserves the desired object-recognition behavior.

Potential alternatives may include:

- shader-like transformation;
- masked overlays;
- sprite transformations;
- generated monochrome versions;
- post-processing;
- object-specific rendering;
- cached scanned representations.

The visual requirement is more important than the literal implementation terminology.

============================================================
80. IMPORTANT RESEARCH REQUIREMENT FOR SOUND
============================================================

Determine what Project Zomboid actually exposes for:

- sound events;
- sound sources;
- sound positions;
- zombie hearing;
- noise propagation;
- object identity;
- player-generated noise;
- vehicle sounds;
- environmental sounds.

Do not assume every audible game sound is exposed to Lua as a convenient event.

If not:

create an abstraction around the subset that is actually accessible.

Document limitations.

============================================================
81. IMPORTANT RESEARCH REQUIREMENT FOR MAP
============================================================

Determine the correct way to disable:

- world map;
- minimap;
- any alternate map UI.

Do not simply cover the screen with a black rectangle if this breaks other UI functionality.

The preferred result is that the blind player cannot use the normal map information.

============================================================
82. IMPORTANT RESEARCH REQUIREMENT FOR BOOKS
============================================================

Research how Project Zomboid:

- registers books;
- defines book XP;
- distributes loot;
- handles reading;
- handles skill books;
- handles media/audiobooks;
- handles television/radio educational content.

Reuse native systems whenever possible.

============================================================
83. IMPORTANT RESEARCH REQUIREMENT FOR SERUM
============================================================

Research the correct mechanisms for:

- custom items;
- item spawning;
- world containers;
- rare loot;
- scripted world generation;
- one-time global spawning;
- multiplayer synchronization.

The serum must not duplicate unexpectedly.

============================================================
84. IMPORTANT RESEARCH REQUIREMENT FOR SURGERY
============================================================

Research:

- player-to-player interactions;
- medical skill APIs;
- timed actions;
- medical items;
- hospital/laboratory locations;
- multiplayer synchronization.

The surgery should ideally use Project Zomboid's normal timed-action/gameplay interaction conventions rather than a completely separate custom interaction system.

============================================================
85. ACCEPTANCE CRITERIA — NEW ECHOLOCATION
============================================================

The new echolocation implementation should eventually satisfy:


- K or configured key triggers a scan.
- Scan produces an outward pulse.
- Pulse visually propagates from player.
- Pulse dissipates.
- World is represented in a dark monochrome scanned style.
- Object geometry remains recognizable.
- Trees look approximately like trees.
- Zombies look approximately like zombies.
- Vehicles look approximately like vehicles.
- Buildings remain spatially understandable.
- Roads/paths remain identifiable.
- Scan creates a snapshot.
- Snapshot does not follow moving objects.
- Live world continues normally.
- Another scan creates a new snapshot.

============================================================
86. ACCEPTANCE CRITERIA — ECHOLOCATION SKILL
============================================================

- Total Blindness provides/activates Echolocation progression.
- Echolocation has XP.
- Manual scans award XP.
- XP is relatively small per scan.
- Skill progression takes meaningful time.
- Skill level affects range.
- Higher skill produces larger scan radius.
- Automatic mode produces dramatically less XP.
- Exact XP multipliers are configurable.

============================================================
87. ACCEPTANCE CRITERIA — SOUND RECOGNITION
============================================================

- Recognizable sources can produce recognizable visual representations.
- Unknown sounds produce generic pulsing indicators.
- Indicators fade.
- Stronger sounds can produce stronger/larger effects.
- The system does not claim certainty when the source is unknown.

============================================================
88. ACCEPTANCE CRITERIA — SPATIAL MEMORY
============================================================

- Repeated scans increase familiarity.
- Familiar large structures become gradually remembered.
- Roads/routes can become remembered.
- Memory is persistent where appropriate.
- Memory is weaker than live echolocation.
- Small interactable objects are not permanently memorized.
- Familiar buildings remain structurally understandable.
- Multiple floors/scale are preserved as far as technically possible.

============================================================
89. ACCEPTANCE CRITERIA — BLINDNESS UI
============================================================

With Total Blindness:

- normal map is unavailable;
- minimap is unavailable;
- inventory remains usable;
- character remains usable;
- normal environmental vision is suppressed;
- echolocation remains available.

Without Total Blindness:

- normal game behavior remains unchanged as much as possible.

============================================================
90. ACCEPTANCE CRITERIA — LEARNING
============================================================

- Blind-friendly skill books exist.
- They are rarer than normal books.
- They provide useful educational/skill progression.
- Audiobooks exist.
- Audiobooks can be used by blind and non-blind players.
- Nearby players can potentially benefit from another player's reading/listening.
- Shared learning does not create unlimited XP exploits.

============================================================
91. ACCEPTANCE CRITERIA — SERUM
============================================================

- Approximately two serum items exist in the world.
- They are associated with appropriate high-security locations.
- Military/research locations have higher spawn priority.
- Pharmaceutical facilities can have lower-probability spawns if supported.
- Serum does not endlessly respawn.
- Serum use is not guaranteed to work.
- Successful treatment changes Total Blindness into a near-sighted/myopic state.
- The probability is configurable.

============================================================
92. ACCEPTANCE CRITERIA — SURGERY
============================================================

- Another player is required.
- The assisting player must have maximum appropriate medical skill.
- Appropriate location is required.
- Appropriate tools/equipment are required.
- The operation is a meaningful timed interaction.
- Success is not guaranteed.


- Successful surgery restores normal vision.
- Multiplayer state is synchronized correctly.

============================================================
93. FAILURE HANDLING
============================================================

If any requested behavior is technically impossible with the current Project Zomboid API:

DO NOT:

- fake an implementation;
- invent APIs;
- silently omit the feature;
- pretend it works.

Instead:

1. Explain the technical limitation.
2. Identify what the engine actually exposes.
3. Propose the closest viable implementation.
4. Explain how it affects gameplay.
5. Implement the best stable approximation if approved/appropriate.
6. Keep the architecture open for future improvement.

============================================================
94. FINAL ARCHITECTURAL GOAL
============================================================

The mod should ultimately be organized conceptually around independent systems:

Blindness System
    |
    +-- detects Total Blindness
    +-- suppresses normal world vision
    +-- manages map/minimap restrictions

Echolocation Controller
    |
    +-- manual scans
    +-- automatic scans
    +-- pulse timing
    +-- scan range

Echolocation Skill
    |
    +-- XP
    +-- level
    +-- range progression

Echolocation Snapshot
    |
    +-- captures world state at scan time
    +-- does not follow live entities

Echolocation Renderer
    |
    +-- monochrome scanned appearance
    +-- object geometry preservation
    +-- pulse animation

Sound Event System
    |
    +-- detects sound
    +-- classifies sound
    +-- determines recognizable vs unknown

Sound Visualization
    |
    +-- recognizable object representation
    +-- generic pulsing sound indicator

Spatial Memory
    |
    +-- structure memory
    +-- route memory
    +-- road memory
    +-- familiarity
    +-- persistence

Learning System
    |
    +-- blind-friendly books
    +-- audiobooks
    +-- shared learning

Treatment System
    |
    +-- serum
    +-- surgery
    +-- multiplayer medical interaction

Configuration System
    |
    +-- key binding
    +-- automatic mode
    +-- XP multipliers
    +-- range
    +-- probabilities
    +-- progression settings

The exact module names are flexible.

The separation of responsibilities is not.

============================================================
95. FINAL PRODUCT EXPERIENCE
============================================================

The intended experience is:

The player is completely blind.

The normal visual world is gone.

They know their own body and can interact with their inventory.

They cannot use the normal map or minimap.

They make a clicking sound.

A wave travels outward.

The world is temporarily revealed through a dark monochrome echolocation representation.

Trees look like trees.

Buildings look like buildings.

Roads look like roads.

Zombies look like zombies.

The scan is only a snapshot.

A zombie continues moving after the scan.

The player must scan again to learn its new position.

If the player hears an identifiable sound, the relevant object can briefly be perceived.

If the sound is ambiguous, a generic pulsing indicator appears.

The player gradually improves their Echolocation skill.

Their scan range increases.

The player can eventually turn on automatic scanning.

But automatic scanning gives dramatically less XP and continuously creates noise.

The player therefore has a strategic choice:

Manual:
more XP,
more deliberate,
more efficient progression.

Automatic:
more convenient,
less XP,
repeated noise,
potentially more dangerous.

Over time, the player learns their surroundings.

Their home becomes familiar.

Their routes become familiar.

Their roads become familiar.

Large structures become part of their spatial memory.

But small objects remain dependent on active echolocation.

The player can potentially discover a rare blindness-treatment serum.

The serum is extremely difficult to obtain and has a relatively low success chance.


Alternatively, in multiplayer, another highly skilled medical player can attempt a difficult surgical treatment in an appropriate medical location.

If successful, the blind player can regain normal vision.

The overall design should make Total Blindness feel like a completely different way of playing Project Zomboid rather than simply a permanent black-screen handicap.

============================================================
96. IMMEDIATE TASK
============================================================

Do NOT immediately implement every feature in this document.

First inspect the current repository and existing implementation.

Specifically identify:

1. Current K-key logic.
2. Current dashed-outline renderer.
3. Current object detection logic.
4. Current blindness implementation.
5. Current trait implementation.
6. Current rendering architecture.
7. Current configuration architecture.
8. Current skill/XP implementation if any.
9. Existing mod settings.
10. Existing documentation.

Then produce a short technical assessment identifying:

- what can be reused;
- what must be refactored;
- what must be replaced;
- what APIs need research;
- what features are technically uncertain.

After that, begin refactoring toward the new architecture.

Do not destroy useful existing code merely because the visual behavior is changing.

Preserve stable infrastructure whenever possible.

The most important immediate change is:

OLD:
K -> draw crude dashed outlines around nearby objects.

NEW:
K/configured key -> emit an echolocation pulse -> create a world snapshot -> render recognizable objects through a monochrome echolocation/scanning representation -> snapshot remains frozen while the actual world continues moving.

Then progressively add:

- Echolocation skill;
- range progression;
- automatic scans;
- XP balancing;
- sound-based visual events;
- zombie hearing;
- spatial memory;
- map/minimap blindness;
- blind-friendly books;
- audiobooks;
- shared learning;
- serum;
- surgery.

All implementation must be grounded in the actual Project Zomboid API and verified through testing.

Never invent engine capabilities.

The desired gameplay is the source of truth; the exact technical implementation is the agent's responsibility to research and determine.
```
