![Total Blindness: a blind trait for Project Zomboid, Build 42](docs/art/social-preview-1280x640.png)

# Total Blindness

A Project Zomboid mod for **Build 42** that takes your sight away completely. The world goes black. You see only
your own character, in black and white, and the interface. You find your way by sound: click your tongue and a wave
runs along the floor, showing the room for a moment in white lines. Zombies hear the clicks. Seeing costs noise.

**Public beta 0.9.0** · Build 42.15 and later · English and Ukrainian · single player, split-screen and servers

**▶ [Watch the trailer](https://youtu.be/V3sfhQjuX-4)** (54 seconds, best with sound)

![One click: the wave lights up the room for a moment, then it fades](docs/media/g1-click.gif)

## How it plays

- **Take the trait.** Total Blindness is a negative trait worth +12 points. It can't be combined with Deaf. Maps,
  the minimap and printed books are closed to you.
- **Click to see.** Press **K** (or pick it on the gamepad's D-pad right wheel). The wave stops at walls and shows
  walls, door and window frames, furniture by kind, stairs, trees, cars and the floor, for a few seconds.
- **Every click is a snapshot.** Zombies are drawn in black and white with a red outline, where they were when you
  clicked. The real world keeps moving.
- **Your loud actions echo too.** A door you open, a window you smash, a hammer, a shot or a blow light up the place
  around them.
- **Train Echolocation.** A new skill: manual clicks train it and make the wave reach from 4 to 16 tiles. Automatic
  clicking is there for comfort, but teaches almost nothing.
- **Listen.** A familiar sound heard clearly shows its source: a zombie's silhouette, a car, a door. A faint or
  unknown one shows only as rings. A zombie you keep hearing stays where you last heard it.
- **Remember.** Places you come back to stay as faint outlines, with your usual routes and the roads.
- **Learn without print.** Braille editions of every skill book, audiobooks on CDs, and friends reading aloud.
- **A way back, maybe.** Two serums in the whole world, the second always works and leaves you short-sighted. Or eye
  surgery by another player with top First Aid.

```mermaid
flowchart LR
    K[Click: K] --> W[Wave along the floor<br/>stopped by walls]
    W --> P[The room in white lines<br/>a frozen snapshot]
    P --> F[Holds 1.5 s, fades 1.5 s]
    K --> N[Noise: zombies within<br/>4 to 8 tiles hear it]
    A[Your loud actions:<br/>doors, windows, blows, shots] --> W2[A smaller wave<br/>from where they happen]
    H[Sounds around you] --> S[A silhouette if you know it<br/>rings if you don't]
    R[Places you come back to] --> M[Faint remembered outlines]
```

| Every click is a snapshot: the zombies jump to where they are now | A sound you know shows its source |
|---|---|
| ![Two clicks a few seconds apart: the zombies' figures jump closer](docs/media/g2-frozen.gif) | ![Zombies walking up, seen only by the sounds they make](docs/media/g3-hearing.gif) |

| | |
|---|---|
| ![A furnished room drawn in white lines after one click](docs/media/screenshots/s1-room.png)<br/>A room after one click | ![A street with a car, trees and fences in white lines](docs/media/screenshots/s2-street.png)<br/>A street: a car, trees, fences |
| ![Zombies with a red outline caught in the wave](docs/media/screenshots/s3-zombies.png)<br/>Zombies caught in the wave | ![A zombie falling, seen in the echo of a blow](docs/media/screenshots/s7-fight.png)<br/>A fight: every blow is an echo |
| ![Faint outlines of a remembered house](docs/media/screenshots/s6-memory.png)<br/>A house remembered between clicks | ![The inventory with a braille book and its tooltip](docs/media/screenshots/s8-braille-en.png)<br/>A skill book in braille |
| ![The traits screen with Total Blindness chosen](docs/media/screenshots/s9-trait-en.png)<br/>The trait: +12 points | ![The mod's page in the sandbox options](docs/media/screenshots/s10-options-en.png)<br/>The mod's sandbox options |

## Install

- **Steam Workshop**: the link comes with the first release. Subscribe, enable **Total Blindness** in the main menu's
  **Mods**, start a new game.
- **By hand**: download the zip from [Releases](https://github.com/gxddvn/total-blindness-pzmod/releases) and unzip it
  into your `Zomboid/Workshop/` folder.
- **On a server**: see [Multiplayer](docs/guide/multiplayer.md).

## Player guide

Everything the mod does, explained: **[docs/guide](docs/guide/README.md)**.

| | |
|---|---|
| [Getting started](docs/guide/getting-started.md) | Installing, the trait, your first minutes, controls |
| [Echolocation](docs/guide/echolocation.md) | Clicks, the skill, automatic clicks, sounds that echo by themselves |
| [Hearing and memory](docs/guide/hearing-and-memory.md) | Heard sounds, remembered places |
| [Living blind](docs/guide/living-blind.md) | Maps and print, braille, audiobooks, reading aloud |
| [Getting sight back](docs/guide/getting-sight-back.md) | The serum and eye surgery |
| [Multiplayer](docs/guide/multiplayer.md) | Servers and what they keep |
| [Settings](docs/guide/settings.md) | Your options and all 28 sandbox options |
| [Problems and questions](docs/guide/troubleshooting.md) | Compatibility, known limits, bug reports |

## Compatibility

- Build 42 only.
- The black world comes from the mod's own copy of the game's screen shader (`screen.frag`), so it conflicts with
  other mods that replace that shader.
- In multiplayer, other players' name tags show through the darkness; a server can turn names off.

## Found a bug?

Open a [bug report](https://github.com/gxddvn/total-blindness-pzmod/issues/new?template=bug_report.yml) and attach
your `console.txt` from right after the problem, before restarting the game. How to find it:
[Reporting a bug](docs/guide/troubleshooting.md#reporting-a-bug).

## For developers

The game loads the mod straight from this repository placed in (or linked into) `Zomboid/Workshop/`. There is no
build step. On macOS, link the repo:

```bash
ln -s /path/to/total-blindness-pzmod ~/Zomboid/Workshop/TotalBlindness
```

On Windows, clone the repo into the Workshop folder:

```powershell
cd $env:USERPROFILE\Zomboid\Workshop
git clone -b development https://github.com/gxddvn/total-blindness-pzmod.git TotalBlindness
```

Details, including the `-debug` launch option: [docs/development.md](docs/development.md). To hand the mod to
another player, or to test a hosted game, build a clean copy: `python3 tools/package.py --zip` writes
`build/TotalBlindness/` (a Workshop item) and `build/TotalBlindness.zip` ([Packaging](docs/development.md#packaging)).

| Doc | What's in it |
|---|---|
| [design.md](docs/design.md) | The gameplay idea and design decisions |
| [phases.md](docs/phases.md) | Roadmap and status |
| [architecture.md](docs/architecture.md) | Layout, modules, rules, identifiers |
| [game-api.md](docs/game-api.md) | Every game API used, with evidence |
| [technical-research.md](docs/technical-research.md) | Feasibility and chosen approaches |
| [development.md](docs/development.md) | Setup, checks, conventions |
| [testing.md](docs/testing.md) | In-game test procedures |
| [troubleshooting.md](docs/troubleshooting.md) | Logs and common problems, in depth |
| [release.md](docs/release.md) | The release plan and its status |
| [master-spec.md](docs/master-spec.md) | The original brief |

## License

Code and original art: MIT, see [LICENSE](LICENSE). Files generated from Project Zomboid's own models, scripts
and translations are not covered by it; [NOTICE.md](NOTICE.md) lists them. Please don't reupload the mod to the
Steam Workshop: for a server or a modpack, add the original Workshop item or a collection that includes it.
