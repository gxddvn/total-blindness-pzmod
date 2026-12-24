# Problems and questions

[Guide](README.md) › Problems and questions

## Compatibility

- **Build 42 only**, from 42.15. Build 41 is not supported.
- **Languages**: English and Ukrainian, the game's by default; pick one in the mod's options ([Settings](settings.md)).
- **Shader mods**: the black world comes from the mod's own copy of the game's screen shader (`screen.frag`). Any
  other mod that replaces that shader conflicts with it (ShadowZ, for example). Only one of them can work.
- **Memory**: drawing your own character in their own look takes about 165–200 MB of video memory. The first time a
  new piece of clothing or a weapon appears, the game may stall for a moment while it loads.

## Known limits

- In multiplayer, other players' name tags and chat bubbles show through the darkness.
- In split-screen, one blind player closes the maps for everyone on that screen.
- The trait can only be taken when a character is created. A character without it can still [lose their
  sight](losing-sight.md) in the game.
- With one eye out, the game itself still counts your character as seeing both sides.
- Don't switch the mod off in a world whose character has its trait or a hurt eye: see
  [below](#before-you-switch-the-mod-off).
- Your character's echoes, hearing and memory show only the floor you stand on.

## Questions

**I see the normal game, just darker, instead of a black world.**
Another mod replaces the screen shader. Turn the other shader mod off.

**The trait isn't on the list.**
Check that **Total Blindness** is enabled in **Mods** and that you started a new character. If you installed it by
hand, check the folder: `Zomboid/Workshop/TotalBlindness/Contents/mods/TotalBlindness/42/mod.info` must exist, and
there must be only one copy of the mod (not a subscription and a manual copy at once).

**I can still open the map.**
Your character isn't blind (the trait isn't on them, or a serum or surgery cured them), or something failed:
send a bug report.

**My Echolocation skill doesn't grow.**
Only manual clicks teach; automatic ones give a thousandth of the XP. A server can also change the XP per click.

**The click does nothing in a car.**
In a car Z is the game's own key for changing seats. Give the click another key: see
[Controls](getting-started.md#controls).

**Zombies keep finding me.**
Clicks are noise. Click less often near them, let your own actions (opening a door, a blow) light the place, and
listen: heard zombies show up without a click.

**One side of the screen went black.**
Your character lost the sight of one eye: the health panel (the heart icon) says which. See
[Losing sight](losing-sight.md).

**I don't want to lose eyes at all.**
Turn off "Eyes can be hurt" in the world's sandbox options: see [Settings](settings.md#losing-sight).

**Can I get my sight back?**
Yes, rarely: see [Getting sight back](getting-sight-back.md).

**Can I play it with friends?**
Yes: see [Multiplayer](multiplayer.md).

## Before you switch the mod off

While a character has the Total Blindness trait or a hurt eye, don't load their world with the mod switched off or
unsubscribed. The game doesn't know the trait then and loads the character only in part: some of their things may be
missing. This is true of every version of the mod.

- **Make a copy of the save first**: the world's folder in `Zomboid/Saves/`.
- **Already loaded it without the mod?** Leave at once, switch the mod back on and load again. After a short time without
  the mod the character came back whole in our tests; the longer you play that way, the less sure it is.

## Reporting a bug

1. Right after the problem, **before restarting the game**, find `console.txt`: `C:\Users\<you>\Zomboid\console.txt`
   on Windows, `~/Zomboid/console.txt` on macOS and Linux. A restart overwrites it; older ones are in
   `Zomboid/Logs/`.
2. Open a [bug report on GitHub](https://github.com/gxddvn/total-blindness-pzmod/issues/new?template=bug_report.yml)
   and attach the file. Say what you did, what you expected, your game version and your other mods.
3. No GitHub account? Post in the mod's Steam Workshop discussions with the same details.

The mod's lines in the log start with `[TotalBlindness]`.
