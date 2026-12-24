# Settings

[Guide](README.md) › Settings

## Your own options

Main menu or pause menu › **Options** › **Mods** › **Total Blindness**. They are yours alone, also on a server.

| Option | Default | Range |
|---|---|---|
| Language / Мова | the game's language (English if it is neither) | game language / English / Українська |
| Echolocation click (key) | Z | any key, or a middle or side mouse button |
| Automatic echolocation | off | on / off |
| Automatic interval | 4 s | 0.5 – 15 s |

The language changes the mod's messages, menus, options and the trait's and skill's names at once. Book, serum and
disc names change the next time a save loads. Audiobooks are always read in the game's language, and so are the
sandbox options.

## Sandbox options

When you start a world (**Custom sandbox**) or set up a server, the **Total Blindness** page holds 42 options. The
defaults are the intended experience. In a server's `_SandboxVars.lua` they sit under `TotalBlindness = { ... }`
with the names in the second column.

### Echolocation

| Option | Name in files | Default | Range | What it does |
|---|---|---|---|---|
| Echolocation range at skill 0 | `EchoRangeBase` | 4 | 1 – 30 | Tiles a click reaches untrained |
| Echolocation range at skill 10 | `EchoRangeMax` | 16 | 1 – 40 | Tiles at the top skill level |
| Echolocation range curve | `EchoRangeCurve` | 1 | 0.2 – 3 | 1: even growth; above 1: slow, then fast; below 1: the opposite |
| Echolocation XP per manual pulse | `EchoXPManual` | 1 | 0 – 100 | XP for each deliberate click |
| Automatic pulse XP multiplier | `EchoXPAutoMultiplier` | 0.001 | 0 – 1 | The share of a manual click's XP that an automatic click gives |
| Pause between clicks (s) | `EchoClickCooldown` | 0.8 | 0.3 – 10 | Counts from any click, automatic ones too |
| Automatic echolocation: shortest interval (s) | `EchoAutoMinInterval` | 0.5 | 0.5 – 30 | The fastest automatic clicking the server allows; 0.5 = no limit |
| Click noise radius | `EchoNoiseRadius` | 8 | 0 – 40 | Tiles within which zombies hear a click; 0 = silent |
| Click noise randomness | `EchoNoiseSpread` | 0.5 | 0 – 1 | How much quieter a click can randomly be; 0.5 = half to full |
| In a running car: tiles around it | `EchoEngineRadius` | 4 | 0 – 40 | How far past the car the engine's echo reaches; caps all your pulses while it runs |
| Freeze moving things in scans | `FreezeMovingEntities` | on | on / off | Zombies, animals and people shown where they were at the click |
| Wave speed (tiles per second) | `EchoWaveSpeed` | 18 | 4 – 60 | How fast the wave travels |
| Picture: hold (s) | `EchoHoldSeconds` | 1.5 | 0 – 10 | How long the picture stays fully visible |
| Picture: fade (s) | `EchoFadeSeconds` | 1.5 | 0.2 – 10 | How long it takes to fade to black |

### Memory

| Option | Name in files | Default | Range | What it does |
|---|---|---|---|---|
| Spatial memory: learning speed | `MemoryLearningRate` | 1 | 0 – 5 | 1: normal; 0: no memory at all |
| Spatial memory: forgetting per day | `MemoryDecayPerDay` | 0 | 0 – 0.5 | The share that fades each in-game day; 0: never forget |

### Learning

| Option | Name in files | Default | Range | What it does |
|---|---|---|---|---|
| Braille books per printed book | `BrailleBookRatio` | 0.5 | 0 – 5 | A share of a printed book's loot chance; 0: no braille books |
| Reading aloud | `ReadAloud` | on | on / off | Nearby players learn from someone reading a skill book |
| Reading aloud: distance (tiles) | `ReadAloudRadius` | 3 | 1 – 10 | How close a listener has to be |
| Reading aloud: listeners | `ReadAloudMaxListeners` | 4 | 1 – 16 | How many of the nearest players can follow one reader |
| Reading aloud: share for listeners | `ReadAloudPageShare` | 1 | 0 – 1 | The share of the pages read aloud that counts for a listener |

### Losing sight

What each of these does in the game: [Losing sight](losing-sight.md).

![The eye options on the Total Blindness page](../media/screenshots/s14-options-eyes-en.png)

| Option | Name in files | Default | Range | What it does |
|---|---|---|---|---|
| Eyes can be hurt | `EyeInjuries` | on | on / off | Off: only the trait blinds, and eye drops don't spawn |
| Eyes: other players can hurt them | `EyeInjuryPvP` | on | on / off | Off: another player's weapon or car never costs an eye |
| Eyes: chance from a zombie's head wound | `EyeChanceZombie` | 0.1 | 0 – 1 | A scratch blinds the eye, a laceration or a bite destroys it |
| Eyes: chance from a blade's head wound | `EyeChanceBlade` | 0.25 | 0 – 1 | A knife, a sword, an axe or a spear; the eye is lost |
| Eyes: chance from a fall on glass or stones | `EyeChanceFall` | 0.1 | 0 – 1 | When you trip while running; glass destroys the eye, stones blind it |
| Eyes: chance from being hit by a car | `EyeChanceCar` | 0.1 | 0 – 1 | The eye goes blind; a nudge below about 20 km/h doesn't count |
| Eyes: chance from a deadly poison | `EyeChancePoison` | 0.2 | 0 – 1 | Per drink; always both eyes, blind |
| Eyes: chance of both at once | `EyeChanceBoth` | 0.1 | 0 – 1 | When one eye is hurt, the chance that the other goes too |
| Eyes: chance of infection from a head wound | `EyeInfectionChance` | 0.5 | 0 – 1 | Per day that a head wound stays infected; 0: never |
| Eyes: days until an infection blinds | `EyeInfectionDays` | 3 | 0.5 – 60 | How long an infected eye lasts without treatment |
| Eyes: protection of closed helmets and masks | `EyeProtectionClosed` | 0.8 | 0 – 1 | The share of the chance they take away; 1: the eyes are safe |
| Eyes: protection of ordinary glasses | `EyeProtectionGlasses` | 0.25 | 0 – 1 | The same for glasses; goggles are halfway between the two |

### Getting sight back

| Option | Name in files | Default | Range | What it does |
|---|---|---|---|---|
| Serum success chance | `SerumSuccessChance` | 0.25 | 0 – 1 | Chance an injection works, until the guaranteed one |
| Serum: always works from injection | `SerumGuaranteedAfter` | 2 | 0 – 10 | From this injection on, per character, it always works; 0: never guaranteed |
| Serums per world | `SerumCount` | 2 | 0 – 10 | How many can ever appear; never replaced |
| Serum chance: labs and military storage | `SerumChanceSecure` | 0.3 | 0 – 1 | Per container, when it is first looted |
| Serum chance: pharmacy storerooms | `SerumChancePharmacy` | 0.02 | 0 – 1 | The same for medical and pharmacy storerooms |
| Eye surgery success chance | `SurgerySuccessChance` | 0.25 | 0 – 1 | Chance that surgery restores sight fully |
| Eye surgery: First Aid level | `SurgeryMinLevel` | 10 | 0 – 10 | The surgeon's First Aid level needed, for a transplant too |
| Eye transplants | `EyeTransplants` | on | on / off | Off: a lost eye is gone for good, and the tools for it don't spawn |
| Eye transplant: chance to see | `TransplantSuccessChance` | 0.25 | 0 – 1 | Otherwise the new eye stays in but is blind |

Next: [Problems and questions](troubleshooting.md)
