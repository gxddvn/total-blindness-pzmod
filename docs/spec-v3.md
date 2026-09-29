# Spec v3: echolocation as a separate representation of detected objects

Verbatim from the owner (2026-09-29), after first seeing spec v2's shader picture in the game. It supersedes the
circular reveal of the real world (spec v2 as implemented, docs/design.md D5–D6) wherever they conflict.

---

I think the current implementation is approaching the idea from the wrong direction.

The main concept I want is NOT:

"Dark screen + a circular hole around the player where the normal game world becomes visible."

And it is also NOT:

"Take the normal rendered view of the world and apply a black-and-white / CRT / scanline effect to it."

That is not how I want echolocation to work.

The player is supposed to be completely blind. Echolocation should create a completely separate visual representation of the environment based on detected objects and surfaces.

Think of it more like a sonar/echolocation visualization.

When the player activates echolocation:

1. The normal world should remain invisible.
2. We should NOT simply reveal a circular portion of the normal game rendering.
3. We should NOT render the actual game world inside a circle and apply a visual filter to it.
4. Instead, echolocation should detect nearby objects/surfaces and draw a simplified representation of those objects using outlines, stripes, silhouettes, or other abstract geometry.
5. The result should look like the player is "seeing" objects through sound rather than seeing the actual world.

For example:

- A wall should appear as an outlined/striped wall surface.
- A house should be represented by its detected walls and relevant surfaces, rather than simply showing the house texture normally.
- A fence should appear as a sequence of detected vertical elements / lines.
- Trees should appear as simplified trunks/canopies or other abstract detected shapes.
- Zombies should appear as recognizable simplified silhouettes or skeletal/striped shapes, not as normal zombie models.
- Furniture should be represented as simplified detected geometry.
- Small random ground items do not necessarily need to be detected.
- We don't need perfect visual fidelity. The important thing is that the player can understand the structure of the environment.

The visual language should be something like:

BLACKNESS
    ↓
ECHolocation pulse
    ↓
Detect nearby geometry / objects
    ↓
Generate simplified representations of detected objects
    ↓
Render those representations as outlines / stripes / monochrome shapes
    ↓
Return to darkness

The important part is that the echolocation result should be based on OBJECTS / GEOMETRY, not on the normal camera image.

---

The other extremely important requirement is MEMORY.

The echolocation result should not disappear completely after the pulse.

The character is blind, but after repeatedly using echolocation in an area, they should gradually build a mental map of that area.

For example:

I enter a house.

I use echolocation.

I detect:
- walls
- doors
- furniture
- stairs
- major objects
- zombies

Those detected objects should become part of the character's "memory".

If I use echolocation again in the same area, the character should reinforce/update that memory.

Then I walk away from the area.

The player should still have a remembered representation of the environment.

So we need to separate:

1. REAL WORLD
2. CURRENT ECHO DETECTION
3. PLAYER'S REMEMBERED MAP

The remembered map should NOT simply be the normal game world rendered with a shader.

It should be our own simplified representation of previously detected geometry/objects.

For example, if the player has explored a house several times, their memory could contain something like:

- wall at X/Y
- wall at X/Y
- doorway at X/Y
- table at X/Y
- chair at X/Y
- stairs at X/Y
- etc.

Then when the player is blind and no echolocation is currently active, we can potentially render those remembered objects as very faint / simplified representations, depending on the intended gameplay.

The important thing is that the information persists independently of the normal world rendering.

---

This is why I think we should NOT implement this primarily as a screen-space visual effect.

Instead, I want to investigate whether we can identify the actual game objects / tiles / world geometry that are inside the echolocation radius and temporarily give those objects a special visual representation for THIS PLAYER ONLY.

For example:

Normal object:

    [normal game texture/model]

Echolocation representation:

    [same object geometry]
    but rendered with a special monochrome striped/outlined material/texture

Conceptually:

    normal object
         ↓
    detected by echolocation
         ↓
    assign temporary echolocation appearance
         ↓
    render only from the blind player's perspective
         ↓
    store the detected object's simplified information in memory

The special material/texture could be something very simple:

- black/white
- high contrast
- stripes
- contour lines
- simplified shading
- maybe different line density depending on distance/material

The important thing is that we are modifying the REPRESENTATION OF THE OBJECT, not revealing the normal rendered image of the object.

---

Also, the representation does NOT have to be extremely detailed.

Actually, I prefer it to be intentionally abstract.

The player should not suddenly get perfect vision.

For example:

A wall doesn't need to show its exact brick texture.

A table doesn't need to show its exact wood texture.

A zombie doesn't need to show its face.

Instead:

Wall → detected surface / striped plane

Table → simplified outlined volume

Zombie → simplified humanoid silhouette

Tree → simplified vertical organic shape

Door → recognizable rectangular opening/plane

Fence → repeated vertical detected elements

This would make the echolocation feel like an actual sensory system rather than "night vision with a filter".

---

Another important distinction:

The echolocation effect should be PLAYER-SPECIFIC.

We cannot simply change the texture/material of a world object globally, because other players/entities should continue seeing the normal world.

Ideally the echolocation representation should be rendered only for the blind player's view.

So please investigate the rendering architecture and determine the best way to achieve a per-player visual representation.

If directly changing the object's texture is not possible on a per-player basis, we should consider another approach that still preserves the same concept, such as:

- temporary client-side proxy geometry
- duplicated simplified geometry
- overlay meshes
- special render layers
- client-side sprites
- custom render objects
- or another Project Zomboid-compatible rendering mechanism

But the important architectural requirement remains:

DO NOT reveal the normal world inside a circular mask.

DO NOT simply apply a shader/filter to the normal camera view.

DO NOT make the entire world permanently black-and-white.

The echolocation representation must be a separate representation of detected objects.

---

There is also a performance consideration.

I understand that scanning and rendering every object in the world could be expensive.

So the system should only operate on objects inside the echolocation radius.

Something conceptually like:

Echolocation pulse
        ↓
Find relevant objects within radius
        ↓
Filter out irrelevant/small objects
        ↓
Generate/update their echolocation representation
        ↓
Render them for the player
        ↓
Save their simplified information into the player's memory

We should avoid processing the entire map.

Potentially we could also cache detected objects/geometry so that repeated echolocation pulses do not have to rebuild everything from scratch.

---

Most importantly, I want the system to support persistent memory.

Imagine the player enters a room and uses echolocation 10 times.

Eventually they should have a fairly good mental representation of that room.

Then they walk through it later without using echolocation.

They should still remember:

- where the walls are
- where the doors are
- where major furniture is
- where stairs are
- where important objects were detected

However, things that were never detected should remain unknown.

And small dynamic objects don't necessarily need to become permanent memory.

So the system should distinguish between:

STATIC / STRUCTURAL MEMORY
- walls
- doors
- buildings
- large furniture
- stairs
- major obstacles

and

DYNAMIC / TEMPORARY INFORMATION
- zombies
- moving characters
- small dropped items
- temporary objects

Dynamic information can expire or update, while structural information can remain in memory.

---

In short:

I want the player to experience:

"Echo → sound hits objects → objects become visible as abstract detected geometry → the detected geometry is remembered by the character."

NOT:

"Echo → reveal a circular portion of the normal game camera."

The second approach is basically just filtered vision.

The first approach is the actual gameplay mechanic I am trying to build.

Please refactor the current implementation around this concept rather than continuing to improve the current circular-reveal + post-processing approach.
