# Getting started

[Guide](README.md) › Getting started

## What this mod is, and what it is not

- **It is** a way to play Project Zomboid without sight. The world is black. You see your own character, in black and
  white, and the interface. Everything else comes from sound: your clicks, your own loud actions, and what you hear
  around you.
- **It is not** a black screen to suffer through: echolocation shows the shapes of rooms, streets, furniture and
  zombies clearly, for a moment.
- **It is not** a wallhack: the wave stops at walls, shows only your own floor, and zombies are shown where they were
  when you clicked, not where they are now.

## Installing

**Steam Workshop (recommended).** [Subscribe to the mod](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185), then in the main menu open **Mods**, enable
**Total Blindness** and start a new game. Build 42.15 or later.

**By hand (from a GitHub release).** Unzip the release so that the folder `TotalBlindness` lands in your Zomboid
Workshop folder: `C:\Users\<you>\Zomboid\Workshop\` on Windows, `~/Zomboid/Workshop/` on macOS and Linux. The file
`TotalBlindness/Contents/mods/TotalBlindness/42/mod.info` must exist at that path. Then enable it in **Mods**. Don't
keep a Workshop subscription and a hand-installed copy at the same time: they clash silently.

**On a server**, see [Multiplayer](multiplayer.md).

## Taking the trait

- **Total Blindness** is a negative trait on the traits screen when you create a character. It gives you **+12**
  points.
- It can't be combined with **Deaf** (you'd have no way to perceive anything).
- It is chosen at character creation. A character without it can still go blind during the game: see
  [Losing sight](losing-sight.md).

## Your first minutes

1. The game starts black. You see your character, in black and white, wearing what they wear, and the interface.
2. Press **Z**. A click, and a wave runs out from you along the floor. Walls, door and window frames, furniture,
   stairs and the floor appear in white lines, stay for a moment, and fade.
3. Walk, and click again. Each click is a new snapshot. Between clicks the world is dark, and it keeps moving.
4. Zombies hear the click. A click close to them can bring them to you: click with care.
5. Doors you open, windows you smash, a hammer, a shot or a blow make their own echo. You don't have to click for
   those.
6. Your **Echolocation** skill (in the skills panel, under Survival) grows with manual clicks and makes the wave
   reach further.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Echolocation click | **Z** (change it in Options › Mods › Total Blindness) | hold **D-pad right**, pick "Echolocation click" on the wheel |
| Automatic clicks on/off | in Options › Mods › Total Blindness | hold **D-pad right**, pick "Automatic echolocation" |

The keyboard belongs to the first player. In split-screen, the other players use their gamepads.

**Z and cars.** Z is also the game's key for changing seats. In a car it does only that and doesn't click. On foot it
only clicks, next to a car too: to get in, use E as always, or hold V by the car for its menu, which has the seat
window.

**Another key.** Pick any in Options › Mods › Total Blindness. If the game says the key is taken, choose **Keep Both**.
A side button of the mouse works too, and it clicks in a car as well. Up to version 0.9.0 the key was K, which also
turned the game's FPS counter on and off.

Next: [Echolocation](echolocation.md)
