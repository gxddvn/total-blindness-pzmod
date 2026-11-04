# Total Blindness: a Project Zomboid mod

A Build 42 mod that adds **Total Blindness**, a negative trait. The world goes dark, and the character
perceives it only through sound. At the press of a key the character clicks, a wave spreads out along the floor,
and what it reaches appears for a moment as simple solids drawn in level white lines: walls, door and window frames,
furniture, trees, and zombies as red silhouettes. It is a frozen snapshot of what the wave detected, never the game's
own picture, while the real world goes on. The click is a real noise, so zombies hear it.

> **Status: prototype.** All of spec v2 and the spec v3 picture in its look G are built and statically checked (unit
> tests, the game's own files and bytecode, code reviews). Look G was chosen from a concept and seen in the game once;
> the floor, the echoes of your own sounds, characters you keep hearing (design D9), people and zombies as the
> game's own models in black and white (design D10), your own look with crouching (design D11, seen once) and
> sharper figures up close (design D12) are built from concepts; D12 is not yet seen in the game.
> See the [roadmap](docs/phases.md) and the [final test](docs/testing.md#tf-full-test-spec-v2).

## How it plays

- Take **Total Blindness** (negative, +12 points, incompatible with Deaf). The world is black; only your own
  character and the UI are visible: you as the game shows you (your body, hair, beard, hat, bag and clothes) in black
  and white, walking, running, sneaking and crouching with you. Maps and the minimap are unavailable.
- Press **K** (rebindable in the mod options), or with a gamepad pick "Echolocation click" on the D-pad right
  wheel, to click your tongue. A ring spreads from you along the floor, stopped by walls, and what it passes appears
  for a few seconds as simple black solids covered in level white lines, with thin outlines: walls, doorways,
  windows, fences, furniture of its kind (a table on legs, a chair with its back, a stove with burners), stairs,
  trees, cars, and the floor in dimmer lines. It is a **snapshot**: zombies, the game's own zombies in black and white
  with a red outline, stand frozen where and as they were at the click, not where they are now. Zombies can hear the
  clicks.
- Your own loud sounds echo too: a door or a window you open, close or smash, hammering, a shot or a blow send a
  smaller wave from where they were made. Steps and your voice do not.
- The range depends on your new **Echolocation** skill. Each manual click trains it. **Automatic
  echolocation** (mod option) clicks for you, but teaches almost nothing and keeps making noise.
- Between clicks you hear the world: a familiar sound heard clearly shows its source in the same style (a
  zombie's silhouette, a car, a door in its frame); a faint or unknown one shows only as pulsing rings. A zombie you
  keep hearing stays where you last heard it until it goes quiet.
- Places you pulse and walk through again and again stay as faint remembered shapes in the same look: walls,
  doorways, furniture by kind, your usual routes and the roads. Small loot is never remembered.
- Printed books are closed to you. Braille editions of every skill book, audiobooks on CDs, and a friend reading
  aloud still teach you.
- Two ways back: a very rare serum (two per world; the second always works) that leaves you short-sighted, and
  eye surgery by another player with top First Aid, in a hospital, with the right tools.
- Server owners tune ranges, the pause between clicks, XP, noise, the echo in a running car, memory, loot and cure
  chances on the **Total Blindness** sandbox page (28 options).
- Languages: English and Ukrainian.

## Install (development build)

The game loads the mod straight from this repository placed in (or linked into) `Zomboid/Workshop/`. There is
no build step. On macOS, link the repo:

```bash
ln -s /path/to/total-blindness-pzmod ~/Zomboid/Workshop/TotalBlindness
```

On Windows, clone the repo into the Workshop folder:

```powershell
cd $env:USERPROFILE\Zomboid\Workshop
git clone -b development https://github.com/gxddvn/total-blindness-pzmod.git TotalBlindness
```

Details, including the `-debug` launch option: [docs/development.md](docs/development.md).

To hand the mod to another player, or to test a hosted game, build a clean copy instead:
`python3 tools/package.py --zip` writes `build/TotalBlindness/` (a Workshop item) and `build/TotalBlindness.zip`
([Packaging](docs/development.md#packaging)).

## Documentation

| Doc | What's in it |
|---|---|
| [design.md](docs/design.md) | The gameplay idea and design decisions |
| [phases.md](docs/phases.md) | Roadmap and status |
| [architecture.md](docs/architecture.md) | Layout, modules, rules, identifiers |
| [game-api.md](docs/game-api.md) | Every game API used, with evidence |
| [technical-research.md](docs/technical-research.md) | Feasibility and chosen approaches |
| [development.md](docs/development.md) | Setup, checks, conventions |
| [testing.md](docs/testing.md) | In-game test procedures |
| [troubleshooting.md](docs/troubleshooting.md) | Logs and common problems |
| [master-spec.md](docs/master-spec.md) | The original brief |

## Limitations

- Build 42 only.
- Multiplayer support is built (XP and memory go through the server) but not yet tested.
- The black world comes from the mod's copy of the game's `screen.frag` shader, so it conflicts with other mods
  that replace that shader.
- In multiplayer, other players' name tags show through the darkness; a server can turn name display off.
  Details in [phases.md](docs/phases.md) (V10).

## License

Code and original art: MIT, see [LICENSE](LICENSE). Files generated from Project Zomboid's own models, scripts
and translations are not covered by it; [NOTICE.md](NOTICE.md) lists them. Please don't reupload the mod to the
Steam Workshop: for a server or a modpack, add the original Workshop item or a collection that includes it.
