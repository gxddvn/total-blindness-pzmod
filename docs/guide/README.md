# Total Blindness: player guide

Total Blindness is a negative trait for Project Zomboid, Build 42. Your character is completely blind: the world is
black, and you find your way by sound. This guide explains everything the mod does, page by page.

| Page | What's in it |
|---|---|
| [Getting started](getting-started.md) | Installing, taking the trait, your first minutes, controls |
| [Echolocation](echolocation.md) | Clicking, what the wave shows, the skill, automatic clicks, sounds that echo by themselves |
| [Hearing and memory](hearing-and-memory.md) | How heard sounds show up, how places you know stay with you |
| [Living blind](living-blind.md) | Maps and print, braille books, audiobooks, learning from someone reading aloud |
| [Losing sight](losing-sight.md) | How any character can lose an eye or both, protection, an infected eye |
| [Getting sight back](getting-sight-back.md) | The Optic Nerve Serum, eye surgery and eye transplants |
| [Multiplayer](multiplayer.md) | Servers, what's shared, what to know |
| [Settings](settings.md) | Your own options and all 42 sandbox options with their defaults |
| [Problems and questions](troubleshooting.md) | Compatibility, known limits, common problems, reporting a bug |

## In one minute

1. Subscribe on the [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185), enable **Total Blindness** in the main menu's **Mods**, start a new game.
2. Take the **Total Blindness** trait (it gives you +12 points).
3. Press **Z** to click your tongue: a wave runs along the floor and the room appears in white lines for a few
   seconds, then fades.
4. Zombies hear your clicks. Seeing costs noise.
5. Read braille books, listen to audiobooks on CDs, or have a friend read to you. A very rare serum may give
   some sight back.
6. Playing without the trait? Mind your eyes: a head wound, a fall on glass or a car can cost you one.

```mermaid
flowchart LR
    Z[Click: Z] --> W[Wave along the floor<br/>stopped by walls]
    W --> P[The room in white lines<br/>a frozen snapshot]
    P --> F[Holds 1.5 s, fades 1.5 s]
    Z --> N[Noise: zombies within<br/>4 to 8 tiles hear it]
    A[Your loud actions:<br/>doors, windows, blows, shots] --> W2[A smaller wave<br/>from where they happen]
    H[Sounds around you] --> S[A silhouette if you know it<br/>rings if you don't]
    R[Places you come back to] --> M[Faint remembered outlines]
```
