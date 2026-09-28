# Master specification

Original project brief from the owner, preserved verbatim (2026-09-28).
Later decisions live in [design.md](design.md) and `phases.md`; do not edit the text below.

```text
PROJECT: TOTAL BLINDNESS — PROJECT ZOMBOID MOD
DOCUMENT TYPE: MASTER PROJECT SPECIFICATION
PURPOSE: DEVELOPMENT BRIEF FOR AN AI CODING AGENT

============================================================
1. PROJECT OVERVIEW
============================================================

Create a Project Zomboid mod whose central mechanic is a new negative character trait called "Total Blindness".

The mod is intended first and foremost as a technical prototype and learning project for Project Zomboid mod development. The immediate goal is not to create a gigantic finished gameplay overhaul. The goal is to build a clean, extensible, well-documented mod architecture and then incrementally implement an unusual perception mechanic that can later serve as the foundation for a larger and more sophisticated mod.

The core fantasy is:

The player character is completely blind.

The normal visual representation of the surrounding world is unavailable.

The player cannot see buildings, terrain, zombies, vehicles, furniture, items, doors, trees, containers, or other environmental objects through normal vision.

Instead, the player perceives the environment through sound-based "echolocation".

Whenever something in the environment produces a relevant sound or movement event, the mod converts that event into a temporary visual representation on the player's screen. The representation should communicate approximately:

- where the sound came from;
- how far away it is;
- how strong/loud it was;
- potentially what kind of event caused it;
- potentially whether the source is moving;
- potentially the approximate shape or volume of the source.

The desired visual language is inspired by fictional echolocation, sonar, scanning systems, radar-like interfaces, and video game "dark vision"/"detective mode" mechanics.

The intended experience is NOT simply:

"Make the screen black."

The intended experience is:

"Remove conventional sight and replace it with an imperfect, temporary, sound-derived perception system."

The player should therefore be able to navigate and survive using sound information, but should not receive perfect omniscient information about the world.

The mechanic should feel like a completely different way of perceiving Project Zomboid.

============================================================
2. IMPORTANT TERMINOLOGY
============================================================

The game is:

Project Zomboid.

The main mod is:

Total Blindness.

The new negative trait is:

Total Blindness.

Do not confuse this project with Days Gone or any other game.

The initial development target is the current/target Project Zomboid version available to the developer.

The coding agent MUST determine the actual target game version before implementing version-sensitive functionality.

Do not blindly assume APIs from memory.

Do not invent Project Zomboid Lua APIs.

Do not assume that an API exists because it sounds plausible.

Whenever possible, verify Project Zomboid APIs against:

- official documentation;
- game source/decompiled source where legally and technically appropriate;
- established modding documentation;
- real working mods;
- known Project Zomboid modding examples;
- actual runtime behavior and logs.

If there is uncertainty about an API, document the uncertainty and test it instead of silently assuming it works.

============================================================
3. DEVELOPMENT PHILOSOPHY
============================================================

This project should be developed as a real software project rather than as one giant generated script.

The coding agent is expected to act as the primary software engineer.

The human developer is primarily:

- product owner;
- game designer;
- tester;
- source of gameplay feedback;
- final authority on desired behavior.

The AI coding agent should be responsible for most implementation work, including:

- researching the Project Zomboid modding environment;
- designing the code architecture;
- creating directories;
- creating Lua files;
- creating configuration files;
- creating documentation;
- creating build/development scripts where useful;
- implementing the trait;
- implementing blindness;
- implementing sound detection;
- implementing the echolocation data model;
- implementing visual rendering;
- debugging;
- analyzing logs;
- maintaining documentation;
- maintaining phase status;
- refactoring;
- optimizing;
- preparing releases.

The human developer should ideally not need to manually write Lua code.

The intended workflow is:

HUMAN:
"Implement this behavior."

AI:
"Research the relevant API, modify the project, validate the implementation, and explain what changed."

HUMAN:
"Run the game and test."

HUMAN:
"The result is X; here is the log/screenshot/behavior."

AI:
"Analyze the problem, determine the likely cause, modify the implementation, and explain the fix."

This loop continues until the phase is stable.

============================================================
4. CORE GAMEPLAY IDEA
============================================================

Project Zomboid normally provides conventional visual perception.

A character can see the environment around them.

Total Blindness should fundamentally change this.

When the player has the Total Blindness trait:

1. Normal world visibility should be suppressed as completely as technically practical.
2. The player character should remain visually identifiable to the player.
3. The player should not receive conventional visual information about the surrounding world.
4. Sound-related information should be transformed into temporary visual information.
5. The visual information should be incomplete and imperfect.
6. Information should decay over time.
7. Moving entities should not remain permanently highlighted simply because they were detected once.
8. The system should be based on actual game events wherever possible rather than arbitrary scripted guesses.

The result should resemble:

"Seeing through sound."

============================================================
5. PLAYER CHARACTER VISIBILITY
============================================================

There is an intentional design exception concerning the player's own character.

The player should be able to see their own character, or at minimum a representation of their own character, even while completely blind.

This is primarily a usability and gameplay interface decision.

The character can conceptually know what their own body and clothing look like through:

- proprioception;
- touch;
- memory;
- prior knowledge;
- familiarity with their own equipment.

The mod does not need to simulate realistic blindness in the philosophical or neurological sense.

The player character therefore does NOT need to disappear completely.

The preferred initial behavior is:

- environment = invisible/dark;
- player character = visible;
- UI = visible;
- echolocation effects = visible.

The exact implementation must respect Project Zomboid's rendering architecture.

Do not modify the player's normal sprite in destructive ways unless necessary.

============================================================
6. TRAIT SYSTEM
============================================================

Create a new negative character trait:

Name:
Total Blindness

The trait should behave conceptually like an existing negative trait.

It should:

- appear during character creation;
- be selectable as a negative trait;
- provide positive trait points to the player;
- represent a significant disadvantage;
- activate the blindness system when the character has the trait.

The exact point value must NOT be arbitrarily hard-coded without considering Project Zomboid's existing trait balance.

Initially, use a configurable value.

For example:

TOTAL_BLINDNESS_COST = -X

where X should be determined after inspecting existing traits and the desired balance.

The first technical prototype may use a temporary value if necessary.

Balance is secondary to functionality during early phases.

The trait must have a stable internal identifier.

Use a consistent internal naming convention, for example:

TotalBlindness

or another name appropriate to the actual Project Zomboid API conventions.

The internal ID should never be casually changed once other systems depend on it.

The display name and description should be separated from internal identifiers where Project Zomboid's localization system supports this.

============================================================
7. TRAIT DESCRIPTION
============================================================

The trait description should clearly communicate that the character is completely blind and relies on sound.

The exact final wording is not yet important.

A temporary description can communicate:

"Completely blind. The surrounding world cannot be seen. Environmental information must be perceived through sound."

The description should not promise features that are not implemented.

If echolocation is still experimental, the description should not claim perfect spatial perception.

============================================================
8. PHASE-BASED DEVELOPMENT
============================================================

The entire project should be divided into sequential development phases.

The agent should NOT attempt to implement the entire final system at once.

Each phase should:

- have explicit goals;
- have explicit technical requirements;
- have explicit acceptance criteria;
- leave the repository in a coherent state;
- be documented;
- be testable;
- ideally end with a Git commit.

The phases below are the initial project roadmap.

The coding agent may modify the exact technical sequencing if research demonstrates that another sequence is more appropriate, but it must preserve the conceptual progression.

============================================================
PHASE 0 — RESEARCH AND TECHNICAL DISCOVERY
============================================================

Before creating the final architecture, research the actual Project Zomboid modding environment.

Determine:

- target Project Zomboid version;
- supported Lua version/environment;
- mod folder structure;
- mod metadata format;
- trait registration API;
- character creation APIs;
- player trait querying APIs;
- player update/event hooks;
- sound event APIs;
- zombie movement APIs;
- object/world event APIs;
- rendering APIs;
- UI APIs;
- screen/world coordinate conversion APIs;
- texture APIs;
- shader possibilities, if applicable;
- event subscription mechanisms;
- client/server/shared Lua boundaries;
- multiplayer implications;
- save/load implications;
- mod initialization behavior;
- localization mechanisms;
- asset loading mechanisms;
- debugging/logging facilities.

Research should also identify limitations.

In particular:

Can Lua directly observe every sound in the game?

Can Lua determine the exact world position of every sound source?

Can Lua distinguish sound categories?

Can Lua access zombie movement reliably?

Can Lua draw arbitrary shapes over the world?

Can Lua apply a full-screen overlay?

Can Lua hide world rendering without breaking the game?

Can the player sprite remain visible while the environment is hidden?

Can the game provide enough data to create convincing echolocation?

If some desired functionality is impossible or unreliable through normal Lua APIs, document that immediately.

Do NOT build the project around a fictional API.

The output of Phase 0 should include:

docs/game-api.md

and

docs/technical-research.md

or an equivalent documentation structure.

Every important API assumption should be documented.

============================================================
PHASE 1 — REPOSITORY AND PROJECT ARCHITECTURE
============================================================

Create a clean repository architecture suitable for long-term development.

The exact directory layout should be based on actual Project Zomboid requirements discovered during Phase 0.

A conceptual structure may resemble:

project-root/
    README.md
    LICENSE
    .gitignore

    docs/
        architecture.md
        game-api.md
        development.md
        phases.md
        testing.md
        troubleshooting.md
        design.md

    mod/
        TotalBlindness/
            mod.info
            poster.png

            media/
                lua/
                    client/
                    server/
                    shared/

                textures/
                sounds/
                scripts/

    tools/
        build/
        validation/

    build/
    tests/

This is an example, NOT a mandatory literal structure.

The agent must verify the correct Project Zomboid structure.

Important architectural principles:

1. Keep client rendering logic separate from server logic.
2. Keep shared data structures separate from client-only rendering.
3. Avoid putting everything in one Lua file.
4. Separate game integration from gameplay logic.
5. Separate echolocation detection from echolocation rendering.
6. Separate configuration from implementation.
7. Keep experimental code isolated where practical.
8. Avoid unnecessary dependencies.
9. Keep the mod easy to extend.
10. Keep the architecture understandable to another AI agent.

The repository should be designed so that future features do not require rewriting the entire mod.

============================================================
PHASE 2 — MINIMAL VALID MOD
============================================================

Before implementing blindness, ensure the repository contains a minimal valid Project Zomboid mod.

Acceptance criteria:

- Project Zomboid recognizes the mod.
- The mod can be enabled.
- The game does not produce fatal Lua errors because of the mod.
- The mod loads into a game.
- The repository documentation explains how to install and test it.

The agent should create a minimal initialization path.

This phase exists to establish:

"Mod loading works."

Nothing more is required.

============================================================
PHASE 3 — TOTAL BLINDNESS TRAIT
============================================================

Implement the Total Blindness trait.

Acceptance criteria:

- The trait appears in character creation.
- It is categorized as a negative trait.
- It provides positive trait points.
- The player can select it.
- A character can start a game with it.
- The game correctly detects that the player possesses the trait.
- The trait survives save/load as appropriate.
- The mod does not crash if a character does not possess the trait.

The trait detection should be centralized.

Do not scatter checks such as:

if player:HasTrait("TotalBlindness") then ...

through dozens of unrelated files.

Instead, create a central mechanism such as:

BlindnessManager:isActive(player)

or an equivalent architecture appropriate to the actual API.

This creates a clean boundary between:

"Does this player have blindness?"

and:

"What should blindness do?"

============================================================
PHASE 4 — BASIC VISUAL BLINDNESS
============================================================

Implement the simplest possible visual blindness.

The goal is NOT echolocation yet.

The goal is:

A player with Total Blindness cannot normally see the surrounding world.

The first prototype may simply render the world as black or otherwise obscure it.

The player character should remain visible if technically practical.

The UI should remain usable.

The inventory interface should remain usable unless later design explicitly changes it.

Acceptance criteria:

WITHOUT TRAIT:
- normal Project Zomboid visuals.

WITH TOTAL BLINDNESS:
- environment visually obscured;
- player still controllable;
- player character visible if possible;
- UI usable;
- game remains playable;
- no significant performance regression.

This phase is intentionally crude.

A black screen is acceptable at this stage.

The point is to establish the blindness layer.

============================================================
PHASE 5 — ECHOLOCATION DATA MODEL
============================================================

Before creating complex visuals, implement an internal representation of detected sound events.

Define an abstract "Echolocation Event".

A conceptual event might contain:

EcholocationEvent
    source position
        x
        y
        z

    timestamp

    intensity

    radius

    duration

    source type

    source entity

    confidence

    movement state

    optional metadata

The exact fields should be determined by the real game APIs.

The system should be designed so that rendering does not need to know how the event was discovered.

For example:

Sound Detection Layer
        |
        v
Echolocation Event
        |
        v
Echolocation Renderer

This separation is critical.

The renderer should consume standardized events.

It should not directly query every game sound source itself.

============================================================
PHASE 6 — FIRST ECHOLOCATION EFFECT
============================================================

Implement the simplest visible echolocation event.

Example:

A relevant sound occurs.

The player receives a temporary visual marker at or near the sound source.

The marker appears briefly.

Then it fades away.

For example:

Sound:
Zombie makes noise.

Result:

A small pulse appears at the zombie's approximate position.

Then:

fade out.

The exact visual style is deliberately not fixed.

It can initially be:

- circle;
- dot;
- ring;
- simple polygon;
- translucent silhouette;
- radial pulse.

The purpose of this phase is to prove:

Sound -> location -> visual feedback.

Do not spend excessive time on art yet.

============================================================
PHASE 7 — MOVING SOURCES
============================================================

Extend echolocation to moving entities.

The most important first example is a zombie.

Conceptually:

Zombie moves.

Zombie produces detectable sound.

The player receives information about the zombie's approximate location.

The visual representation should not become a permanent wallhack.

If the zombie stops producing detectable sound, its representation should decay.

If it moves and makes another sound, the new information should appear.

This should create an intentionally incomplete information model.

The player should have to mentally track the zombie.

Example:

At time T0:

Zombie emits sound.

Visual:

    [Z]

At time T1:

The visual fades.

At time T2:

Zombie emits another sound.

Visual:

         [Z]

The player infers movement.

This is a core part of the intended gameplay.

============================================================
PHASE 8 — SOUND INTENSITY AND DISTANCE
============================================================

Make the echolocation response depend on sound intensity and distance.

Potential model:

Perceived intensity =
    source intensity
    × distance attenuation
    × player modifiers
    × environmental modifiers

Do not assume that Project Zomboid exposes all of these values.

Use whatever information is actually available.

Possible behavior:

Quiet distant sound:
- small;
- faint;
- short-lived.

Loud nearby sound:
- large;
- bright/strong;
- longer-lived;
- potentially more detailed.

Very loud event:
- large radius;
- strong visual pulse.

Examples:

Footstep:
small pulse.

Zombie attack:
medium pulse.

Door slam:
larger pulse.

Gunshot:
very large pulse.

Vehicle:
large moving source.

These are design concepts, not mandatory hard-coded classifications.

============================================================
PHASE 9 — SOUND CLASSIFICATION
============================================================

If technically possible, distinguish different sound/event categories.

Potential categories:

- footsteps;
- running;
- zombie vocalizations;
- attacks;
- doors;
- windows;
- gunshots;
- explosions;
- dropped objects;
- item interactions;
- vehicles;
- environmental events;
- player actions;
- other entities.

Each category may eventually have:

- different visual shape;
- different radius;
- different intensity;
- different persistence;
- different color;
- different animation.

However, visual differentiation should not become too explicit too early.

The desired gameplay is imperfect perception.

For example, hearing a loud sound should not necessarily tell the player:

"THERE IS A ZOMBIE EXACTLY HERE."

It may instead tell them:

"Something made a loud sound approximately over there."

The amount of information should be configurable.

============================================================
PHASE 10 — ADVANCED ECHOLOCATION VISUALIZATION
============================================================

Once the underlying detection system is reliable, build the more sophisticated visualization originally envisioned.

The target visual concept is similar to:

- sonar;
- echolocation;
- spatial scanning;
- radar-like pulses;
- temporary volumetric outlines;
- spectral silhouettes;
- scanning waves.

The visualization should potentially reveal approximate volume rather than just a point.

For example, instead of:

    X

the system may eventually produce something like:

       ███
     ███████
    █████████
     ███████
       ███

The shape can represent the approximate detected volume.

However, this must be based on actual information available from Project Zomboid.

Do NOT pretend to know the exact 3D shape of a sound source if the engine only provides a position.

If exact geometry cannot be obtained, use an abstract representation.

============================================================
11. VISUAL DESIGN PRINCIPLES
============================================================

The visual system should communicate uncertainty.

The player should not receive perfect information.

Possible visual properties:

- intensity;
- opacity;
- radius;
- blur;
- noise;
- distortion;
- fade time;
- directional expansion;
- pulse frequency;
- source movement;
- confidence.

A detection could appear strongly at first and decay:

100%
75%
50%
25%
0%

The exact numbers should be configurable.

The system should avoid becoming a conventional enemy-highlight system.

The intended fantasy is not:

"Everything is highlighted."

It is:

"I hear something and briefly perceive its location."

============================================================
12. FULL DARKNESS VS WORLD OBSCURATION
============================================================

The mod should investigate the most technically appropriate method for hiding the normal world.

Possible implementations may include:

- fullscreen overlay;
- render manipulation;
- UI layer;
- shader;
- world visibility modification;
- lighting manipulation;
- another Project Zomboid-supported mechanism.

The agent must research what is actually possible.

Do not assume a shader API exists.

Do not assume a fullscreen overlay can perfectly hide every game element.

Do not assume the player sprite and UI can automatically be separated from world rendering.

If the technically ideal approach is impossible, implement the closest stable approximation and document the limitation.

The game must remain stable.

A technically imperfect but reliable blindness effect is preferable to a theoretically perfect system that breaks the game.

============================================================
13. PLAYER SELF-VISIBILITY
============================================================

The player character should ideally remain visible while blind.

The conceptual rationale is that the character knows their own body and clothing.

However, this is not meant to be a literal simulation of human visual perception.

If Project Zomboid's rendering architecture makes selective self-visibility difficult, document the limitation and choose the least disruptive solution.

Possible acceptable states:

Preferred:
- world hidden;
- player sprite visible;
- UI visible.

Fallback:
- world hidden;
- player represented by a simple visual marker;
- UI visible.

Worst acceptable prototype:
- everything except UI is hidden.

The project should progressively improve this if technically possible.

============================================================
14. CONFIGURATION
============================================================

Important gameplay parameters should eventually be configurable.

Potential configuration values include:

- trait point value;
- maximum sound detection radius;
- minimum sound threshold;
- maximum sound threshold;
- event lifetime;
- fade speed;
- visualization scale;
- pulse speed;
- rendering intensity;
- zombie detection behavior;
- environmental sound behavior;
- player sound behavior;
- whether self-generated sounds are detected;
- whether sounds behind the player are treated differently;
- multiplayer behavior.

Do not expose every internal implementation constant immediately.

Configuration should be introduced where it improves development and testing.

A development/debug configuration may be more permissive than final gameplay.

============================================================
15. DEBUG MODE
============================================================

Create a development/debug mode if practical.

This is extremely useful.

A debug mode could display:

- detected sound events;
- coordinates;
- distances;
- intensity;
- source type;
- event age;
- number of active echolocation events;
- performance statistics;
- player position;
- source position.

For example:

DEBUG ECHO
Source: Zombie
X: 10452
Y: 7821
Distance: 13.4
Intensity: 0.72
Age: 0.14s

Debug visualization should be possible to disable completely.

Debug functionality should not become mandatory for normal gameplay.

============================================================
16. LOGGING
============================================================

Logging must be controlled.

Do not print thousands of lines every frame.

Use logging primarily for:

- initialization;
- trait registration;
- major state transitions;
- errors;
- unexpected conditions;
- debug events when explicitly enabled.

If sound events are logged, provide a debug toggle.

The project should avoid flooding Project Zomboid's logs during normal gameplay.

============================================================
17. PERFORMANCE
============================================================

Performance is important.

Project Zomboid can contain many entities and events.

Do NOT:

- scan every zombie every frame unless absolutely necessary;
- allocate unnecessary objects every frame;
- create large numbers of UI elements every frame;
- perform expensive global searches continuously;
- repeatedly calculate expensive geometry without caching;
- process irrelevant events for players who do not have Total Blindness.

The blindness system should ideally be inactive or nearly inactive for players who do not have the trait.

Use event-driven behavior whenever possible.

Potential architecture:

if player does not have Total Blindness:
    return

Then process only relevant systems.

For echolocation:

- maintain an active event list;
- remove expired events;
- reuse objects if appropriate;
- avoid unnecessary allocations;
- update rendering at a sensible rate.

The agent should profile or reason about performance rather than blindly optimize prematurely.

============================================================
18. MULTIPLAYER
============================================================

Multiplayer behavior is NOT necessarily required for the first prototype.

However, the architecture should not make future multiplayer support impossible.

The agent should research:

- whether trait state is synchronized;
- whether sound events are server-side or client-side;
- whether visual effects need synchronization;
- whether each blind player should receive different information;
- whether a sound should be perceived differently by different players.

Important design principle:

Echolocation is player-specific perception.

A sound detected by one blind player does not necessarily mean another blind player should see the same visual information at the same time.

The system should eventually respect each player's:

- position;
- hearing;
- distance;
- possible hearing modifiers;
- environment;
- line of propagation if relevant.

For initial development, single-player is sufficient unless multiplayer is trivial.

============================================================
19. GAMEPLAY BALANCE
============================================================

Balance comes after technical functionality.

Do not attempt to perfectly balance the trait during early phases.

Eventually, Total Blindness should provide a meaningful number of positive trait points because it is an extremely severe disadvantage.

The exact point value should be determined by comparison with existing Project Zomboid negative traits.

Do not assume the trait should automatically be the largest possible point bonus.

Consider:

- how powerful echolocation becomes;
- whether zombies can be located reliably;
- whether the player can navigate buildings;
- whether sound provides too much information;
- whether the player can exploit the system;
- whether the player can effectively "see" through walls via sound;
- whether the trait becomes an advantage rather than a disadvantage.

If the echolocation system becomes extremely powerful, the trait may require different balancing.

Balance should be based on observed gameplay rather than theory.

============================================================
20. IMPORTANT DESIGN QUESTION: WALLS AND OCCLUSION
============================================================

One of the most important future design problems is sound propagation.

If a zombie is behind a wall, should the player see:

A) the exact zombie silhouette through the wall?

B) only a vague sound source?

C) an approximate point on the other side of the wall?

D) a distorted/attenuated detection?

The preferred direction is NOT perfect wall penetration.

The intended fantasy is sound-based perception, not X-ray vision.

Therefore, if technically possible, environmental occlusion should eventually affect the result.

A sound behind multiple walls could be:

- quieter;
- less precise;
- more distorted;
- less persistent.

However, this should only be implemented after the basic system works.

============================================================
21. INFORMATION IMPERFECTION
============================================================

This is a critical gameplay principle.

The system should provide information, not omniscience.

Potential sources of uncertainty:

- sound attenuation;
- distance;
- direction;
- environmental obstruction;
- multiple simultaneous sounds;
- echoes;
- moving sources;
- delayed detection;
- incomplete API information;
- randomized visual uncertainty.

The player should sometimes have to interpret what they perceive.

For example:

A loud noise happens behind a building.

The player sees:

    ~~~
       █
    ~~~

rather than a perfect zombie outline.

The player knows:

"Something happened over there."

But not necessarily:

"There is one zombie standing exactly at X=1234 Y=5678."

This distinction is central to the design.

============================================================
22. SOURCE TRACKING
============================================================

If a sound source can be identified as a moving entity, the system may optionally track it.

Example:

Zombie A:
position 100,100

then:

position 101,100

then:

position 102,101

The player could perceive a sequence of fading detections.

However, tracking must not become a permanent ESP overlay.

A possible implementation:

Each new sound creates a temporary "echo".

The player mentally reconstructs movement.

This produces a gameplay loop:

HEAR -> SEE ECHO -> INTERPRET -> MOVE -> HEAR AGAIN -> UPDATE MENTAL MODEL.

============================================================
23. SELF-GENERATED SOUND
============================================================

Eventually determine whether the player can perceive their own sounds.

For example:

- player footsteps;
- running;
- opening doors;
- breaking windows;
- firing weapons;
- dropping objects.

There are several possible design options.

Option A:
The player perceives all relevant sounds, including their own.

Option B:
The player does not need visual feedback for their own actions.

Option C:
Self-generated sounds produce weaker or differently represented echoes.

Do not make this decision permanently during the earliest phase.

Make the system extensible enough to support it later.

============================================================
24. SOUND PRIORITY
============================================================

If many sounds happen simultaneously, the system needs prioritization.

Potential priority factors:

- volume;
- distance;
- relevance;
- source type;
- threat level;
- player hearing ability.

Do not let hundreds of minor environmental sounds create an unreadable screen.

The renderer may need:

- event aggregation;
- throttling;
- prioritization;
- merging nearby events;
- limiting active visual effects.

For example:

Rain could potentially generate enormous numbers of events.

The system must avoid rendering every raindrop as an individual echo.

Environmental ambience may need special treatment.

============================================================
25. WEATHER AND AMBIENT NOISE
============================================================

Weather is a future design consideration.

Rain, storms, wind, and other environmental sounds can dramatically affect a blind character.

This could eventually become a gameplay mechanic.

For example:

Rain might create:

- visual noise;
- reduced clarity;
- more frequent weak echoes;
- shorter effective detection range.

But this should NOT be implemented until the core system works.

The architecture should merely avoid preventing future support.

============================================================
26. USER INTERFACE
============================================================

The standard UI should remain functional.

The player should still be able to:

- access inventory;
- interact with menus;
- manage equipment;
- see relevant UI elements;
- understand basic game state.

Do not intentionally make the UI inaccessible simply because the character is blind.

This is a game mechanic, not a literal accessibility simulation.

The blindness effect primarily concerns environmental visual perception.

============================================================
27. DEVELOPMENT DOCUMENTATION
============================================================

The repository should contain documentation that allows another AI agent or human developer to understand the project without reading the entire codebase.

At minimum:

README.md

Should explain:

- what the mod does;
- current status;
- installation;
- development setup;
- basic testing;
- current limitations.

docs/architecture.md

Should explain:

- major modules;
- responsibilities;
- data flow;
- event flow;
- rendering flow;
- dependencies.

docs/game-api.md

Should contain verified Project Zomboid API information relevant to the mod.

docs/phases.md

Should contain:

- all phases;
- status;
- acceptance criteria;
- implementation notes.

docs/testing.md

Should contain:

- how to launch the mod;
- how to create a test character;
- how to activate Total Blindness;
- how to test sound detection;
- expected results;
- known failure cases.

docs/troubleshooting.md

Should contain:

- common errors;
- log locations;
- known incompatibilities;
- debugging instructions.

docs/design.md

Should describe the intended gameplay fantasy and design principles.

============================================================
28. PHASE TRACKING
============================================================

Maintain a machine-readable or human-readable phase tracker.

Example:

PHASE 0 — Research
STATUS: COMPLETE

PHASE 1 — Repository Architecture
STATUS: COMPLETE

PHASE 2 — Minimal Mod
STATUS: COMPLETE

PHASE 3 — Total Blindness Trait
STATUS: COMPLETE

PHASE 4 — Basic Visual Blindness
STATUS: IN PROGRESS

PHASE 5 — Echolocation Data Model
STATUS: TODO

etc.

Each completed phase should include:

- implementation summary;
- files changed;
- tests performed;
- known limitations;
- next steps.

============================================================
29. GIT WORKFLOW
============================================================

Use Git throughout development.

Prefer small, meaningful commits.

Examples:

"Initialize Project Zomboid mod structure"

"Add Total Blindness trait"

"Implement blindness overlay"

"Add echolocation event model"

"Add basic sound detection"

"Add temporary echo renderer"

Avoid giant commits containing unrelated changes.

Before starting a major phase:

commit stable state.

After successfully completing a phase:

commit stable state.

If a new experimental feature breaks the project:

revert or isolate it rather than corrupting the stable branch.

A sensible future workflow may include:

main
development
feature/*

However, do not introduce unnecessary Git complexity if a simple main/development workflow is sufficient.

============================================================
30. AI AGENT WORKING RULES
============================================================

The AI coding agent should follow these rules.

RULE 1:
Never invent Project Zomboid APIs.

RULE 2:
When uncertain, research first.

RULE 3:
Prefer verified working examples over memory.

RULE 4:
Keep changes modular.

RULE 5:
Do not rewrite working systems unnecessarily.

RULE 6:
Before changing architecture, explain why.

RULE 7:
Do not introduce dependencies without justification.

RULE 8:
Do not optimize prematurely.

RULE 9:
Do not add features outside the current phase unless necessary.

RULE 10:
Keep documentation synchronized with implementation.

RULE 11:
Keep debug functionality separable from release functionality.

RULE 12:
When a feature is impossible with the available API, explicitly document the limitation and propose alternatives.

RULE 13:
Do not silently replace an impossible implementation with an unrelated mechanic.

RULE 14:
After implementation, tell the human exactly how to test it.

RULE 15:
When a test fails, use the provided logs and observed behavior to diagnose the problem.

============================================================
31. HUMAN/AI DEVELOPMENT LOOP
============================================================

The expected development cycle is:

STEP 1:
Human selects the next phase.

STEP 2:
AI inspects current repository state.

STEP 3:
AI reads relevant documentation.

STEP 4:
AI researches any missing Project Zomboid APIs.

STEP 5:
AI creates an implementation plan.

STEP 6:
AI implements the change.

STEP 7:
AI performs static validation or available automated checks.

STEP 8:
AI updates documentation.

STEP 9:
AI summarizes changes.

STEP 10:
Human launches Project Zomboid.

STEP 11:
Human performs the requested gameplay test.

STEP 12:
Human reports observed behavior.

STEP 13:
AI diagnoses the result.

STEP 14:
AI fixes issues.

STEP 15:
Repeat until acceptance criteria are satisfied.

STEP 16:
Commit the completed phase.

This workflow is more important than trying to automate every aspect of Project Zomboid itself.

============================================================
32. AUTOMATED TESTING
============================================================

Automated testing may be limited because Project Zomboid is a game and much of the behavior must be verified inside the actual game.

Nevertheless, automate whatever is practical.

Potential automated checks:

- required files exist;
- mod metadata exists;
- Lua files are syntactically valid;
- no accidental empty files;
- directory structure is valid;
- configuration is valid;
- assets referenced by code exist;
- internal identifiers are consistent;
- documentation phase state is consistent.

Do not claim that a feature works in-game merely because Lua syntax validation succeeds.

Actual gameplay testing remains necessary.

============================================================
33. BUILD SYSTEM
============================================================

The project should eventually have a simple way to package the mod.

Potential workflow:

source/
    -> validation
    -> packaging
    -> build/
    -> install/test location

The exact build process must be based on the actual Project Zomboid mod requirements.

Avoid building an unnecessarily complicated CI/CD system.

A simple local packaging script is sufficient initially.

If GitHub Actions can provide useful automated validation, it may be added later.

Potential CI checks:

- repository structure;
- Lua syntax;
- required metadata;
- packaging;
- documentation consistency.

Do not make GitHub Actions a prerequisite for local development.

============================================================
34. RELEASE STRUCTURE
============================================================

The development repository should be separate conceptually from the final Workshop release packaging if necessary.

The goal is:

SOURCE REPOSITORY
    |
    +-- development files
    +-- documentation
    +-- tools
    +-- tests
    |
    +-- build
            |
            +-- Project Zomboid-ready mod

The final Workshop package should contain only what Project Zomboid actually needs.

Do not ship unnecessary development documentation or tools inside the actual mod package unless desired.

============================================================
35. FUTURE FEATURES
============================================================

The architecture should leave room for future features such as:

- advanced sonar;
- directional sound;
- environmental occlusion;
- sound propagation;
- echo delay;
- different surfaces;
- different materials;
- weather effects;
- indoor/outdoor differences;
- sound reflections;
- multiple simultaneous sources;
- source classification;
- movement prediction;
- temporary silhouettes;
- approximate 3D shapes;
- improved rendering;
- controller support;
- multiplayer support;
- configuration options;
- accessibility settings;
- difficulty modes;
- compatibility with other mods.

These are NOT required for the first working version.

Do not implement them prematurely.

============================================================
36. DESIGN PHILOSOPHY
============================================================

The fundamental gameplay loop should eventually be:

1. The player cannot see.
2. Something makes a sound.
3. The player receives a temporary visual representation.
4. The player interprets the information.
5. The player moves or reacts.
6. The information fades.
7. The player listens again.

The player's mental model of the environment should be reconstructed from sound.

The player should feel vulnerable because information is incomplete.

The player should gradually become better at interpreting the visual echoes.

This should feel fundamentally different from normal Project Zomboid gameplay.

============================================================
37. WHAT THE MOD IS NOT
============================================================

The mod is NOT intended to be:

- a simple black-screen challenge;
- permanent enemy ESP;
- a normal night-vision mode;
- a conventional radar;
- a zombie tracker;
- a cheat;
- an omniscient map;
- an automatic enemy highlighting system.

The black-screen effect is only the foundation.

The ultimate goal is an alternative perception system.

============================================================
38. INITIAL TECHNICAL PRIORITIES
============================================================

Priority order should be:

1. Verify Project Zomboid version and API.
2. Create repository architecture.
3. Create valid minimal mod.
4. Register Total Blindness trait.
5. Detect trait reliably.
6. Implement basic environmental blindness.
7. Create echolocation event abstraction.
8. Detect at least one reliable sound/event type.
9. Render one temporary visual echo.
10. Connect moving zombie detection.
11. Add intensity/distance.
12. Expand event categories.
13. Improve visualization.
14. Improve environmental realism.
15. Balance gameplay.
16. Optimize.
17. Prepare release.

Do not reverse this order without a technical reason.

============================================================
39. MINIMUM SUCCESSFUL PROTOTYPE
============================================================

A successful early prototype is NOT required to have beautiful graphics.

The minimum successful technical prototype is:

- Project Zomboid recognizes the mod.
- Total Blindness appears as a negative trait.
- The trait gives positive character creation points.
- A player can start with it.
- The environment becomes visually obscured.
- The player remains controllable.
- The player can still see themselves or a representation of themselves.
- At least one relevant sound event can be detected.
- That event creates a temporary visual marker.
- The marker appears approximately where the sound occurred.
- The marker fades.
- The system does not crash.
- The implementation is documented.

Once this works, the project has proven its fundamental concept.

============================================================
40. FINAL PRODUCT VISION
============================================================

The eventual experience should look and feel approximately like this:

The game begins normally.

The player creates a character.

They select:

TOTAL BLINDNESS

They receive a large amount of positive trait points.

The game begins.

The environment is visually absent.

The player's own character remains visible.

The player moves.

They hear something.

A subtle visual disturbance appears in the darkness.

The player turns toward it.

Another sound occurs.

A stronger echo appears.

A zombie moves.

The player sees a temporary approximate silhouette.

It fades.

The player hears another sound from a slightly different location.

The player understands the zombie is moving.

A door slams somewhere nearby.

A much stronger echo appears.

A gunshot occurs in the distance.

A large pulse appears and fades.

The player is not given a permanent map of the environment.

They must listen.

They must interpret.

They must remember.

They must react.

That is the core fantasy.

============================================================
41. IMPORTANT IMPLEMENTATION CAVEAT
============================================================

The specification describes the desired behavior, not guaranteed Project Zomboid engine capabilities.

The coding agent must distinguish between:

DESIRED GAMEPLAY

and

ACTUALLY POSSIBLE ENGINE BEHAVIOR.

If Project Zomboid does not expose a particular sound event, rendering capability, spatial query, or API:

1. Do not invent an API.
2. Document the limitation.
3. Determine whether another supported API can provide equivalent information.
4. Determine whether an approximation is possible.
5. Present the approximation clearly.
6. Keep the architecture extensible so the system can improve later.

The agent should prioritize a stable, working approximation over fragile engine manipulation.

============================================================
42. DEFINITION OF DONE FOR THE WHOLE PROJECT
============================================================

The project is considered complete when:

- The mod has a clean repository.
- The architecture is documented.
- The current Project Zomboid version is documented.
- APIs used by the project are documented.
- Total Blindness is a functional negative trait.
- The trait can be selected during character creation.
- Blindness hides conventional environmental vision.
- The player can still interact with the game.
- Sound events can be detected to the extent permitted by the engine.
- Relevant sound events become temporary visual information.
- Sound intensity and distance influence the visualization where technically possible.
- Moving sources can be perceived through repeated sound events.
- The visualization communicates uncertainty.
- The system does not behave like permanent ESP.
- Performance is acceptable.
- Debug mode exists or has a documented reason for not existing.
- Logs are manageable.
- The mod is documented.
- The mod can be packaged.
- The code is maintainable by another developer or AI agent.
- The project can continue to evolve without rewriting its foundation.

============================================================
43. FINAL INSTRUCTION TO THE AI CODING AGENT
============================================================

Treat this document as the master specification for the project.

Do not attempt to implement every feature immediately.

Start with research.

Before modifying the repository, inspect the existing state.

Determine the actual Project Zomboid version.

Determine the real modding APIs.

Determine the real constraints.

Then create the project architecture.

After that, proceed through the phases sequentially.

At the end of every phase:

- verify the implementation;
- update documentation;
- update phase status;
- identify limitations;
- identify what the human must test;
- keep the repository in a working state.

Do not fabricate engine functionality.

Do not hide uncertainty.

Do not make unnecessary architectural changes.

Do not over-engineer the first prototype.

Build the foundation first.

Then build the blindness.

Then build the sound-event system.

Then build the first echo.

Then build movement perception.

Then build the advanced visualization.

Then improve the gameplay.

The ultimate objective is a Project Zomboid character who is genuinely unable to visually perceive the normal world and instead experiences the world through a temporary, imperfect, sound-driven visual perception system.

The project should remain modular, documented, testable, extensible, and suitable for continued development by an AI coding agent operating directly on the repository.
```
