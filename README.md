# Total Blindness: a Project Zomboid mod

A Build 42 mod that adds **Total Blindness**, a negative trait. The world goes dark, and the character
perceives it only through echolocation. At the press of a key the character clicks, and a wave reveals
nearby walls and obstacles as dashed outlines that fade. The click is a real noise, so zombies hear it.

> **Status: prototype, awaiting its first full playtest.** All planned phases (trait, darkness, click
> echolocation, passive hearing) are implemented and statically verified. See the [roadmap](docs/phases.md).

## How it plays

- Take **Total Blindness** (negative, +12 points; incompatible with Deaf). The world is black and only your
  own character is visible.
- Press **K** (rebindable in mod options) to click your tongue. White dashed outlines of walls, doors,
  windows, furniture, trees, cars and zombies spread out from you and fade. Walls block the echo, and
  zombies hear the click.
- Between clicks, sounds around you appear as faint rings: doors, shots, glass, and zombies moving,
  approaching or attacking.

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
- Singleplayer only for now.
