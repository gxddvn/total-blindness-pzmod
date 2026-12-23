# Echolocation

[Guide](README.md) › Echolocation

## A click

Press **Z** and your character clicks their tongue. A wave spreads from you along the floor (18 tiles a second by
default) and stops at walls. What it reaches is drawn for a moment in the echo's own look: black solids with level
white lines, never the game's own picture. Then the picture holds for 1.5 seconds and fades for 1.5 seconds.

**What the wave shows**

- Walls, door and window frames, fences, stairs.
- Furniture, each kind as its own simple shape.
- Trees, poles, bushes, stones, trash heaps, gravestones; roads; cars.
- The floor, in dimmer lines.
- Zombies, people and animals as black-and-white figures. Zombies have a **red outline**.

**What it never shows**

- Anything behind a wall or a closed door: the wave stops there.
- Other floors: only the floor you stand on.
- Small loot: items on the ground or in containers.
- The game's real picture.

A new click sweeps through the old picture, so clicking often doesn't blank the screen.

## Each click is a snapshot

Zombies, people and animals are drawn **where they were, as they were, when you clicked**. The real world keeps
moving: a zombie you saw three steps away may be next to you by now. Click again to know.

## Seeing costs noise

A click is a real sound in the world. Zombies within about **4 to 8 tiles** (by default) hear it and may come. How
loud a click is can be set in the sandbox options (`Click noise radius`, 0 makes clicks silent).

There is a short pause between clicks (0.8 s by default).

## The Echolocation skill

Echolocation is a new skill, under **Survival** in the skills panel. Only a blind character gains it.

- Every **manual** click gives 1 XP. Level 1 takes about 50 clicks; later levels take much longer, like other skills.
- The skill makes the wave reach further: **4 tiles** at level 0, **16 tiles** at level 10, about 1.2 tiles more per
  level by default.
- **Keen Hearing** makes the wave reach 25% further, **Hard of Hearing** 30% shorter.

## Automatic clicking

For comfort you can let your character click by themselves: Options › Mods › Total Blindness › **Automatic
echolocation**, with the interval you like (0.5 to 15 seconds, 4 by default). On a gamepad, toggle it from the
D-pad right wheel.

- Automatic clicks make noise like manual ones.
- They teach almost nothing: a thousandth of a manual click's XP. You learn by clicking deliberately.
- A server can set a shortest interval. If yours is shorter, the server's wins and you're told once.

## Sounds that echo by themselves

Your own loud actions send a smaller wave from where they happen. You don't have to click for them, and they
don't cost a click's noise.

| What you do | How far its echo reaches |
|---|---|
| Open or close a door or a window | 3 tiles |
| Smash a window | 6 tiles |
| Hammer, saw, break furniture | 3 to 8 tiles, by how loud it is |
| A shot, or a blow with a weapon | 3 to 8 tiles, by the weapon's sound |
| A zombie you hear reels back or is knocked down | 2 tiles |
| A zombie you hear lands on the ground | 3 tiles |
| The engine of the car you sit in, while it runs | every half second (more often from 40 km/h), 4 tiles past the car |

Your steps and your voice make no echo.

**In a car** the engine keeps the road around you lit. Every pulse of yours, clicks included, reaches only as far as
the engine's echo while the engine runs. Engine pulses make no noise and give no XP.

**Z in a car** stays the game's key: it opens and closes the seat window and doesn't click. To click in a car too, for
example with the engine off, give the click another key ([Controls](getting-started.md#controls)).

Next: [Hearing and memory](hearing-and-memory.md)
