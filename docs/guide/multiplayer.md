# Multiplayer

[Guide](README.md) › Multiplayer

## Adding the mod to a server

1. Easiest: **Host › Manage Settings › Mods**, add Total Blindness; the game writes the server's `Mods=` and
   `WorkshopItems=` lines for you. By hand, in `Zomboid/Server/<server name>.ini`: the mod ID `TotalBlindness` goes
   into `Mods=`, and its Workshop ID `3860949185` into `WorkshopItems=`.
2. The sandbox options of the mod are on the **Total Blindness** page of the server's sandbox settings, or under
   `TotalBlindness = { ... }` in `Zomboid/Server/<server name>_SandboxVars.lua`. See [Settings](settings.md).
3. Every player gets the mod from the Workshop when they join.

## What the server keeps

- **Echolocation XP** is granted by the server, for blind characters only, at most once per click.
- **Memory of places** is saved on the server, sent from the player every 10 in-game minutes when it changed.
- **The serums**: how many have appeared in the world, and how many injections each character has had.
- **Everyone's eyes**: the server decides when an eye is hurt, infected or cured, and tells every player. So a surgeon
  sees in the health panel what is wrong with a patient's eyes.
- **Serum, surgery and transplant results**, counted on the server.
- **Reading aloud** works between players: listeners learn from someone reading next to them.

## Good to know

- **Clicks are world noise**: zombies hear them, wherever they come from.
- **Other players' name tags and chat bubbles show through the darkness.** The mod can't hide them. If that spoils
  it for you, the server can turn the display of names off.
- **Eye surgery and transplants** need another player: see [Getting sight back](getting-sight-back.md).
- **Players can cost each other an eye**: a blade to the head or a car. The server can switch that off
  (`EyeInjuryPvP`) and leave the zombies, falls and poison, or switch all of it off (`EyeInjuries`).
- **Messages come in each player's own language**, whatever the server's is.
- **The shortest automatic click interval** can be set by the server (`EchoAutoMinInterval`); players are told when
  it applies.
- Multiplayer has had less testing than single player. If something misbehaves on a server, please
  [report it](troubleshooting.md#reporting-a-bug).

Next: [Settings](settings.md)
