# Total Blindness: a Project Zomboid mod

A Build 42 mod that adds **Total Blindness**, a negative trait. The world goes dark, and the character
perceives it only through echolocation. At the press of a key the character clicks, and a wave reveals
nearby walls and obstacles as dashed outlines that fade. The click is a real noise, so zombies hear it.

> **Status: prototype, awaiting its first full playtest.** Spec v2 is in progress: the scanned-world echolocation,
> the Echolocation skill, automatic mode, settings and map blocking are built. Memory, sounds, books, the serum
> and surgery come next. See the [roadmap](docs/phases.md).

## How it plays

- Take **Total Blindness** (negative, +12 points, incompatible with Deaf). The world is black; only your own
  character and the UI are visible. Maps and the minimap are unavailable.
- Press **K** (rebindable in the mod options) to click your tongue. A ring spreads from you, and inside it the
  world appears as a dark scanned picture for a few seconds. It is a **snapshot**: zombies are shown frozen
  where they were at the click, not where they are now. Zombies can hear the clicks.
- The range depends on your new **Echolocation** skill. Each manual click trains it. **Automatic
  echolocation** (mod option) clicks for you, but teaches almost nothing and keeps making noise.
- Between clicks, sounds around you appear as faint rings.
- Server owners tune ranges, XP and noise on the **Total Blindness** sandbox page.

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
- Singleplayer only for now.
